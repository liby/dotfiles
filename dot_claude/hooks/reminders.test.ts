import { afterAll, expect, test } from "bun:test";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { compaction, evidence, handoff, render } from "../../.github/tests/reminders";

const dir = mkdtempSync(join(tmpdir(), "reminders-"));
afterAll(() => rmSync(dir, { recursive: true }));
const script = render(join(import.meta.dir, "executable_reminders.sh.tmpl"));
const run = (input: object) =>
  Bun.spawnSync(["sh", "-c", script], { stdin: Buffer.from(JSON.stringify(input)) }).stdout.toString();

test("each event gets its own reminders in the form it reads", () => {
  expect(run({ hook_event_name: "SessionStart", source: "compact" })).toBe(`${compaction}\n\n${evidence}\n`);
  expect(run({ hook_event_name: "UserPromptSubmit", prompt: "hi" })).toBe(`${evidence}\n`);
  expect(JSON.parse(run({ hook_event_name: "SubagentStart", agent_type: "Explore" }))).toEqual({
    hookSpecificOutput: { hookEventName: "SubagentStart", additionalContext: evidence },
  });
});

test("suggests a handoff from the fourth compaction on", () => {
  const transcript_path = join(dir, "session.jsonl");
  // A record that quotes a compaction, as a tool result does, must not count as one.
  const quoted = JSON.stringify({
    type: "user",
    message: { content: '{"type":"system","subtype":"compact_boundary"}' },
  });
  const compacted = '{"isSidechain":false,"type":"system","subtype":"compact_boundary"}';
  for (const count of [3, 4, 5]) {
    writeFileSync(transcript_path, [quoted, ...Array(count).fill(compacted)].join("\n"));
    expect(run({ hook_event_name: "UserPromptSubmit", prompt: "hi", transcript_path })).toBe(
      `${evidence}\n${count < 4 ? "" : `\n${handoff(count)}\n`}`,
    );
  }
});
