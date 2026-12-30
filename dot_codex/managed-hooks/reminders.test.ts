import { expect, test } from "bun:test";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { compaction, evidence, handoff, render } from "../../.github/tests/reminders";

const script = render(join(import.meta.dir, "executable_reminders.tmpl"));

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

  expect(run({ hook_event_name: "UserPromptSubmit", prompt: "Draft a concise note." })).toBe(`${evidence}\n`);
});

test("counts only compaction records in the active rollout", () => {
  const dir = mkdtempSync(join(tmpdir(), "rollout-"));
  try {
    const transcript_path = join(dir, "session.jsonl");
    const prompt = { hook_event_name: "UserPromptSubmit" };
    const base = run(prompt);
    for (const count of [0, 3, 4, 5]) {
      const records = Array.from({ length: count }, (_, ordinal) => ({ ordinal, type: "compacted" }));
      writeFileSync(
        transcript_path,
        [...records, { type: "event_msg", payload: { type: "compacted" } }]
          .map((record) => JSON.stringify(record))
          .join("\n"),
      );
      const extra = count < 4 ? "" : `\n${handoff(count)}\n`;
      expect(run({ ...prompt, transcript_path })).toBe(base + extra);
    }
  } finally {
    rmSync(dir, { recursive: true });
  }
});
