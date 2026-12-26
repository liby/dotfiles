import { expect, test } from "bun:test";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";

const fragment = async (name: string) =>
  (await Bun.file(new URL(`../../.chezmoitemplates/agents/reminders/${name}.md`, import.meta.url)).text()).trim();
const compaction = await fragment("compaction");
const evidence = await fragment("evidence");
const handoff = await fragment("handoff");
const template = await Bun.file(new URL("./executable_reminders.tmpl", import.meta.url)).text();
const script = template
  .replace('{{ includeTemplate "agents/reminders/handoff.md" . | trim }}', handoff)
  .replace('{{ includeTemplate "agents/reminders/compaction.md" . | trim }}', compaction)
  .replaceAll('{{ includeTemplate "agents/reminders/evidence.md" . | trim }}', evidence);

const run = (input: object) => {
  const result = Bun.spawnSync(["/bin/zsh", "-f", "-c", script], {
    env: { PATH: "/usr/bin:/bin" },
    stdin: new Blob([JSON.stringify(input)]),
    stdout: "pipe",
    stderr: "pipe",
  });
  expect({ exitCode: result.exitCode, stderr: result.stderr.toString() }).toEqual({ exitCode: 0, stderr: "" });
  return result.stdout.toString();
};

test("prints only the reminders for the event that runs it", () => {
  expect(script).not.toContain("{{");
  expect(run({ hook_event_name: "SessionStart", source: "compact" })).toBe(`${compaction}\n\n${evidence}\n`);

  const context = run({ hook_event_name: "UserPromptSubmit", prompt: "Draft a concise note." });
  expect(context.startsWith(`${evidence}\n\n`)).toBe(true);
  // The Codex-only link rule follows the shared reminder.
  expect(context.slice(evidence.length).trim()).not.toBe("");
  expect(context).not.toContain(compaction);
});

test("counts only compaction records in the active rollout", () => {
  const dir = mkdtempSync(tmpdir() + "/rollout-");
  try {
    const transcript_path = dir + "/session.jsonl";
    const prompt = { hook_event_name: "UserPromptSubmit" };
    const base = run(prompt);
    for (const count of [0, 3, 4, 5]) {
      const records = Array.from({ length: count }, (_, ordinal) => ({ ordinal, type: "compacted" }));
      writeFileSync(transcript_path, [...records, { type: "event_msg", payload: { type: "compacted" } }]
        .map(record => JSON.stringify(record)).join("\n"));
      const extra = count < 4 ? "" : "\n" + handoff.replace("{n}", String(count)) + "\n";
      expect(run({ ...prompt, transcript_path })).toBe(base + extra);
    }
  } finally {
    rmSync(dir, { recursive: true });
  }
});
