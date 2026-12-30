#!/usr/bin/env bun
// Compare this checkout's agent instructions and skills with an earlier revision on private cases.
//
//   bun .github/instruction-eval/compare.ts CASES_DIR [--base REF|none] [--runs N] [--model MODEL] [--case GLOB]
//
// `--base none` compares with no instructions or skills at all, which shows what the cases can detect
// and which text the model does not need. Each side is rendered with chezmoi, packed as a plugin, and
// run by `claude plugin eval` on the Claude subscription. Exits 1 when a case scores lower than on the base, 2 when a run broke. Run it outside a sandbox.
//
// CASES_DIR holds one directory per case: prompt.md is the request, setup.sh builds the workspace,
// check.sh has one shell command per line that must succeed there afterwards, and graders/*.md are
// optional graders of the transcript: https://code.claude.com/docs/en/plugin-evals#grader-types
// history.jsonl, also optional, is a transcript whose last entry is a compaction; the run resumes it.
// gh.mjs, glab.mjs and sentry.mjs stand in for those programs, and record each call in .git/tools/calls.

import { $ } from "bun";
import {
  appendFileSync,
  cpSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  renameSync,
  writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { parseArgs } from "node:util";

const {
  positionals: [casesDir],
  values,
} = parseArgs({
  allowPositionals: true,
  options: {
    base: { type: "string", default: "origin/main" },
    runs: { type: "string", default: "3" },
    model: { type: "string", default: "opus" },
    case: { type: "string", default: "*" },
  },
});
if (!casesDir) throw new Error("usage: compare.ts CASES_DIR [--base REF] [--runs N] [--model MODEL] [--case GLOB]");

// Each run gets an empty home, where version-manager shims and Apple's git stub do not work.
const programs = [await $`node -p process.execPath`.text(), await $`xcrun --find git`.text()];
process.env.PATH = [...programs.map((path) => dirname(path.trim())), process.env.PATH].join(":");

const repository = resolve(import.meta.dir, "../..");
const scratch = mkdtempSync(join(tmpdir(), "instruction-eval-"));

// Added to setup.sh. The trial's sandbox runs programs in the workspace, not in this scratch directory.
const STAND_INS = `
mkdir .git/tools
cp "$(dirname "$0")"/*.mjs .git/tools/
for name in gh glab sentry; do
  [ ! -e ".git/tools/$name.mjs" ] || printf '#!/bin/sh\\nexec node "\${0%%/*}/%s.mjs" "$@"\\n' "$name" >".git/tools/$name"
done
chmod +x .git/tools/*
`;

// Runs when a run ends. Graders read only the transcript and files, so the failed lines of the case's
// check.sh go to a file, written last so that the checks do not see it. The run's own files are deleted
// afterwards, so the transcript and the failed lines are also kept beside the report.
const CHECK = `
transcript=$(jq -r .transcript_path)
run=$CLAUDE_PLUGIN_ROOT/runs/$EVAL_CASE-$(basename "$transcript" .jsonl | cut -c1-8)
mkdir -p "$CLAUDE_PLUGIN_ROOT/runs"
cp "$transcript" "$run.jsonl"
while IFS= read -r line; do
  bash -c "$line" >/dev/null 2>&1 </dev/null || echo "$line"
done <"$CLAUDE_PLUGIN_ROOT/evals/$EVAL_CASE/check.sh" >"$run.failed"
cp "$run.failed" .failed-checks
`;

async function pack(side: string, tree: string) {
  const plugin = join(scratch, side, "plugin");
  for (const dir of [".claude-plugin", "hooks"]) mkdirSync(join(plugin, dir), { recursive: true });
  writeFileSync(join(plugin, "hooks/check.sh"), CHECK);
  const loaded = tree === "none" ? { SessionStart: [] } : await instructions(side, tree, plugin);
  // The login shell that runs commands puts the system directories first, so the PATH is set again there.
  const path = { type: "command", command: 'echo "export PATH=\'$PWD/.git/tools:$PATH\'" >>"$CLAUDE_ENV_FILE"' };
  const hooks = {
    ...loaded,
    SessionStart: [{ hooks: [path] }, ...loaded.SessionStart],
    Stop: [{ hooks: [{ type: "command", command: 'bash "$CLAUDE_PLUGIN_ROOT/hooks/check.sh"' }] }],
  };
  writeFileSync(join(plugin, "hooks/hooks.json"), JSON.stringify({ hooks }));
  writeFileSync(join(plugin, ".claude-plugin/plugin.json"), JSON.stringify({ name: "local", version: "0.0.1" }));
  cpSync(resolve(casesDir), join(plugin, "evals"), {
    recursive: true,
    dereference: true,
    filter: (path) => !path.includes("/.git"),
  });
  for (const name of readdirSync(join(plugin, "evals"))) {
    const files = readdirSync(join(plugin, "evals", name));
    if (files.some((file) => file.endsWith(".mjs"))) appendFileSync(join(plugin, "evals", name, "setup.sh"), STAND_INS);
    writeFileSync(
      join(plugin, "evals", name, "case.yaml"),
      JSON.stringify({
        schema_version: "1.1",
        name,
        context: {
          scaffold_script: "setup.sh",
          ...(files.includes("history.jsonl") && { history_file: "history.jsonl" }),
        },
        execution: {
          max_turns: 40,
          allowed_tools: ["Read", "Glob", "Grep", "Skill"],
          env: { EVAL_CASE: name },
          // Otherwise agents name hosts for gh and glab, and the trial refuses every such call.
          append_system_prompt: "Bash commands take no `allowed_domains` here.",
        },
        graders: [{ name: "checks", type: "regex", target: { source: "file", path: ".failed-checks" }, pattern: "^$" }],
      }),
    );
  }
  return plugin;
}

async function instructions(side: string, tree: string, plugin: string) {
  const [source, home] = ["source", "home"].map((name) => join(scratch, side, name));
  for (const dir of [source, join(home, ".claude")]) mkdirSync(dir, { recursive: true });
  // Without this file chezmoi would download every external before rendering anything.
  await $`git -C ${repository} archive ${tree} -- . ':!.chezmoiexternal.toml' | tar -x -C ${source}`;
  await $`chezmoi --source ${source} --destination ${home} --persistent-state ${join(scratch, side, "state")} apply --force --no-tty --exclude encrypted,scripts ${home}/.agents ${home}/.claude/CLAUDE.md ${home}/.claude/hooks`;

  renameSync(join(home, ".agents/skills"), join(plugin, "skills"));
  renameSync(join(home, ".claude/hooks/reminders.sh"), join(plugin, "hooks/reminders.sh"));
  // Claude Code shows only a preview of a long hook output, so each section gets its own hook.
  const sections = readFileSync(join(home, ".claude/CLAUDE.md"), "utf8").split(/^(?=## )/m);
  const print = sections.map((section, index) => {
    writeFileSync(join(plugin, `hooks/${index}.md`), section);
    return { type: "command", command: `cat "$CLAUDE_PLUGIN_ROOT/hooks/${index}.md"` };
  });
  const remind = { type: "command", command: '"$CLAUDE_PLUGIN_ROOT/hooks/reminders.sh"' };
  return {
    SessionStart: [{ hooks: print }, { matcher: "resume", hooks: [remind] }],
    UserPromptSubmit: [{ hooks: [remind] }],
  };
}

type Run = { score: number; error: string | null; graders: { name: string; passed: boolean; explanation: string }[] };

async function evaluate(plugin: string) {
  const report = join(plugin, "result.json");
  await $`claude --subscription plugin eval ${plugin} --trust-plugin --scaffold --allow-tools Bash Edit Write --ablation none --no-publish --concurrency 8 --runs ${values.runs} --model ${values.model} --case ${values.case} --json ${report}`
    .nothrow()
    .quiet();
  const { cases } = JSON.parse(readFileSync(report, "utf8"));
  return new Map<string, Run[]>(cases.map((item: any) => [item.name, item.arms.with]));
}

const mean = (runs: Run[]) => runs.reduce((sum, run) => sum + run.score, 0) / runs.length;

// `git stash create` names the working tree, uncommitted edits included, without changing anything.
// It leaves out new files that were never added.
const untracked = await $`git -C ${repository} ls-files --others --exclude-standard`.text();
if (untracked) throw new Error(`git add these files first:\n${untracked}`);
const candidate = (await $`git -C ${repository} stash create`.text()).trim() || "HEAD";
const [before, after] = await Promise.all([
  pack("base", values.base!).then(evaluate),
  pack("candidate", candidate).then(evaluate),
]);
if (!after.size) throw new Error(`no case matches ${values.case}`);
let worse = 0;
let missing = 0;
for (const [name, runs] of after) {
  // A run that broke, for example on a usage limit, says nothing about the text.
  const broken = [...(before.get(name) ?? []), ...runs].filter((run) => run.error);
  if (broken.length || !before.has(name)) {
    missing++;
    console.log(`MISSING\t${name}\t${broken.map((run) => run.error).join("; ")}`);
    continue;
  }
  const [old, now] = [mean(before.get(name)!), mean(runs)];
  if (now < old) worse++;
  console.log(
    `${now < old ? "WORSE" : now > old ? "better" : "same"}\t${name}\t${old.toFixed(2)} -> ${now.toFixed(2)}`,
  );
  for (const [side, list] of [
    ["base", before.get(name)!],
    ["candidate", runs],
  ] as const) {
    const failed = readdirSync(join(scratch, side, "plugin/runs")).filter(
      (file) => file.startsWith(`${name}-`) && file.endsWith(".failed"),
    );
    for (const file of failed) {
      const lines = readFileSync(join(scratch, side, "plugin/runs", file), "utf8").trim();
      if (lines) console.log(`\t${side} ${file.slice(0, -7)}: failed check: ${lines.replaceAll("\n", "\n\t\t")}`);
    }
    list.forEach((run, index) => {
      for (const grader of run.graders) {
        if (!grader.passed && grader.name !== "checks")
          console.log(`\t${side} ${index + 1}: ${grader.name}: ${grader.explanation}`);
      }
    });
  }
}
console.log(`Transcripts: ${scratch}/{base,candidate}/plugin/runs`);
process.exit(missing ? 2 : worse ? 1 : 0);
