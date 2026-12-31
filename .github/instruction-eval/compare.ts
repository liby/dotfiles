#!/usr/bin/env bun
// Run outside the command sandbox. Exit 1 means a regression, 2 an incomplete comparison.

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
import { join, resolve } from "node:path";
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

const repository = resolve(import.meta.dir, "../..");

// The trial sandbox hides TMPDIR, so keep the tools beside it.
const root = mkdtempSync(join(tmpdir(), "instruction-eval-"));
const scratch = join(root, "work");
const bin = join(root, "bin");
mkdirSync(bin);
// Link tools individually. PATH only limits lookup, and installed clients can read credentials before networking.
await $`ln -s "$(node -p process.execPath)" "$(xcrun --find git)" /opt/homebrew/bin/{bash,fd,jq,rg} ${bin}`;
const trialPath = `${bin}:/usr/bin:/bin`;

const STAND_INS = String.raw`
mkdir .git/tools
cp "$(dirname "$0")"/*.mjs .git/tools/
for name in gh glab sentry; do
  [ ! -e ".git/tools/$name.mjs" ] || printf '#!/bin/sh\nexec node "$0.mjs" "$@"\n' >".git/tools/$name"
done
chmod +x .git/tools/*
`;

// The login shell can reorder PATH, and Bash lacks the hook's CLAUDE_PROJECT_DIR.
// The empty command creates an empty file only if Bash loaded the handler. A real miss makes it nonempty.
const START = String.raw`
set -eu
cd "$CLAUDE_PROJECT_DIR"
[ "$PATH" = "$EVAL_PATH" ]
{
  printf 'eval_git=%q\n' "$PWD/.git"
  cat <<'EOF'
export PATH="$eval_git/tools:$EVAL_PATH"
command_not_found_handle() {
  printf '%s' "$1" >> "$eval_git/eval-misses"
  echo "$1: command not found" >&2
  return 127
}
'' 2>/dev/null || true
EOF
} >>"$CLAUDE_ENV_FILE"
: > .git/eval-ready
`;

// Resumed runs share a session ID. Write .failed last because the grader can pass even if this hook fails.
const CHECK = `
set -eu
cd "$CLAUDE_PROJECT_DIR"
transcript=$(jq -er .transcript_path)
checks=$(mktemp .git/XXXXXXXX)
run=$CLAUDE_PLUGIN_ROOT/runs/$EVAL_CASE-\${checks##*/}
cp "$transcript" "$run.jsonl"
[ -f .git/eval-ready ]
[ ! -s .git/eval-misses ]
[ -f .git/eval-misses ] || jq -se 'all(.[] | select(.type == "assistant") | .message.content[]?; .name != "Bash")' "$transcript" >/dev/null
while IFS= read -r line; do
  bash -c "$line" >/dev/null 2>&1 </dev/null || printf '%s\\n' "$line"
done <"$CLAUDE_PLUGIN_ROOT/evals/$EVAL_CASE/check.sh" >"$checks"
cp "$checks" .failed-checks
cp "$checks" "$run.failed"
`;

const command = (command: string) => ({ type: "command", command });

async function renderHooks(dir: string, plugin: string, tree: string) {
  const start = { hooks: [command(START)] };
  const stop = { hooks: [command(CHECK)] };
  if (tree === "none") return { SessionStart: [start], Stop: [stop] };

  const source = join(dir, "source");
  const home = join(dir, "home");
  await $`mkdir -p ${source} ${home}/.claude`;
  // Exclude the manifest so rendering does not download unrelated externals.
  await $`git -C ${repository} archive ${tree} -- . ':!.chezmoiexternal.toml' | tar -x -C ${source}`;
  await $`chezmoi --source ${source} --destination ${home} --persistent-state ${dir}/state apply --force --no-tty --exclude encrypted,scripts ${home}/.agents ${home}/.claude/CLAUDE.md ${home}/.claude/hooks`;
  renameSync(join(home, ".agents/skills"), join(plugin, "skills"));
  renameSync(join(home, ".claude/hooks/reminders.sh"), join(plugin, "hooks/reminders.sh"));

  // Claude Code truncates long hook output.
  const sections = readFileSync(join(home, ".claude/CLAUDE.md"), "utf8").split(/^(?=## )/m);
  const print = sections.map((section, index) => {
    writeFileSync(join(plugin, `hooks/${index}.md`), section);
    return command(`cat "$CLAUDE_PLUGIN_ROOT/hooks/${index}.md"`);
  });
  const reminder = { hooks: [command('"$CLAUDE_PLUGIN_ROOT/hooks/reminders.sh"')] };
  return {
    SessionStart: [start, { hooks: print }, { matcher: "resume", ...reminder }],
    UserPromptSubmit: [reminder],
    Stop: [stop],
  };
}

function prepareCases(evals: string) {
  cpSync(resolve(casesDir), evals, {
    recursive: true,
    dereference: true,
    filter: (path) => !path.includes("/.git"),
  });
  for (const name of readdirSync(evals)) {
    const dir = join(evals, name);
    const files = readdirSync(dir);
    if (files.some((file) => file.endsWith(".mjs"))) appendFileSync(join(dir, "setup.sh"), STAND_INS);
    const config = {
      schema_version: "1.1",
      name,
      context: {
        scaffold_script: "setup.sh",
        // A resumed session needs history.jsonl to end with the compaction summary.
        history_file: files.find((file) => file === "history.jsonl"),
      },
      execution: {
        max_turns: 40,
        allowed_tools: ["Read", "Glob", "Grep", "Skill"],
        env: { EVAL_CASE: name, EVAL_PATH: trialPath },
        // The trial rejects allowed_domains even for local gh and glab stand-ins.
        append_system_prompt: "Bash commands take no `allowed_domains` here.",
      },
      graders: [{ name: "checks", type: "regex", target: { source: "file", path: ".failed-checks" }, pattern: "^$" }],
    };
    writeFileSync(join(dir, "case.yaml"), JSON.stringify(config));
  }
}

type Run = { score: number; error: string | null; graders: { name: string; passed: boolean; explanation: string }[] };
type Trial = { name: string; arms: { with: Run[] } };

async function evaluate(side: string, tree: string) {
  const dir = join(scratch, side);
  const plugin = join(dir, "plugin");
  const captures = join(plugin, "runs");
  await $`mkdir -p ${plugin}/.claude-plugin ${plugin}/hooks ${captures}`;
  const hooks = await renderHooks(dir, plugin, tree);
  writeFileSync(join(plugin, "hooks/hooks.json"), JSON.stringify({ hooks }));
  writeFileSync(join(plugin, ".claude-plugin/plugin.json"), JSON.stringify({ name: "local", version: "0.0.1" }));
  prepareCases(join(plugin, "evals"));

  const report = join(plugin, "result.json");
  await $`${Bun.which("claude")!} --subscription plugin eval ${plugin} --trust-plugin --scaffold --allow-tools Bash Edit Write --ablation none --no-publish --concurrency 8 --runs ${values.runs} --model ${values.model} --case ${values.case} --json ${report}`
    .env({ ...process.env, PATH: trialPath, TMPDIR: scratch, CLAUDE_CODE_SHELL: "/opt/homebrew/bin/bash" })
    .nothrow()
    .quiet();
  const { cases }: { cases: Trial[] } = await Bun.file(report).json();
  const results = new Map(cases.map(({ name, arms }) => [name, arms.with]));
  const receipts = readdirSync(captures).filter((file) => file.endsWith(".failed"));
  const checks = Map.groupBy(receipts, (file) => file.slice(0, file.lastIndexOf("-")));
  return { side, captures, results, checks };
}

// A stash snapshot includes local edits but omits untracked files.
const untracked = await $`git -C ${repository} ls-files --others --exclude-standard`.text();
if (untracked) throw new Error(`git add these files first:\n${untracked}`);
const candidate = (await $`git -C ${repository} stash create`.text()).trim() || "HEAD";
const sides = await Promise.all([evaluate("base", values.base!), evaluate("candidate", candidate)]);
if (!sides[1].results.size) throw new Error(`no case matches ${values.case}`);

let exitCode = 0;
for (const name of new Set(sides.flatMap(({ results }) => [...results.keys()]))) {
  const pair = sides.map(({ side, results, checks, captures }) => {
    const runs = results.get(name) ?? [];
    const files = checks.get(name) ?? [];
    const errors = runs.flatMap((run) => (run.error ? [run.error] : []));
    if (runs.length !== Number(values.runs) || files.length !== runs.length)
      errors.push(`${side}: ${files.length}/${values.runs} verified runs`);
    return { side, runs, captures, files, errors };
  });
  const errors = pair.flatMap((result) => result.errors);
  if (errors.length) {
    exitCode = 2;
    console.log(`MISSING\t${name}\t${errors.join("; ")}`);
    continue;
  }

  const [old, now] = pair.map(({ runs }) => runs.reduce((sum, run) => sum + run.score, 0) / runs.length);
  if (now < old) exitCode ||= 1;
  console.log(
    `${now < old ? "WORSE" : now > old ? "better" : "same"}\t${name}\t${old.toFixed(2)} -> ${now.toFixed(2)}`,
  );
  for (const { side, runs, captures, files } of pair) {
    for (const file of files) {
      const lines = readFileSync(join(captures, file), "utf8").trim();
      if (lines) console.log(`\t${side} ${file.slice(0, -7)}: failed check: ${lines.replaceAll("\n", "\n\t\t")}`);
    }
    for (const [index, run] of runs.entries()) {
      for (const grader of run.graders) {
        if (!grader.passed && grader.name !== "checks")
          console.log(`\t${side} ${index + 1}: ${grader.name}: ${grader.explanation}`);
      }
    }
  }
}
console.log(`Transcripts: ${scratch}/{base,candidate}/plugin/runs`);
process.exit(exitCode);
