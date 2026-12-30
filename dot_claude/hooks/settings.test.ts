import { expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

type Hook = { type: string; command: string; timeout?: number; onFailure?: string };

// Drop lines that hold only a directive and replace directives inside a line with null.
const template = readFileSync(join(import.meta.dir, "../../.chezmoitemplates/claude/settings.json"), "utf8");
const events: Record<string, { matcher?: string; hooks: Hook[] }[]> = JSON.parse(
  template.replace(/^\s*\{\{.*\}\}\s*\n/gm, "").replace(/\{\{.*?\}\}/g, "null"),
).hooks;

const GUARD = "/opt/homebrew/opt/agent-guard/bin/agent-guard --runtime claude --claude-sandbox-git";
// `rexume install` recognizes its hook by this command.
const REXUME = "rexume report claude";
const script = (name: string) => `~/.claude/hooks/${name}.sh`;

const entries = (event: string, command: string) =>
  events[event].filter(({ hooks }) => hooks.some((hook) => hook.type === "command" && hook.command === command));
// Claude Code reads a matcher as a tool-name pattern, and an empty or "*" matcher as every tool.
const matches = (matcher: string | undefined, tool: string) =>
  !matcher || matcher === "*" || new RegExp(`^(${matcher})$`).test(tool);

test.each([
  ...["Bash", "Read", "Edit", "Write", "Grep"].map((tool) => ["PreToolUse", tool, GUARD]),
  ...["Edit", "Write"].map((tool) => ["PreToolUse", tool, script("pre-edit-warn-chezmoi")]),
])("%s of %s runs %s", (event, tool, command) => {
  expect(entries(event, command).some(({ matcher }) => matches(matcher, tool))).toBe(true);
});

test("lifecycle events run their hooks", () => {
  expect(entries("PreCompact", script("pre-compact-instructions"))).not.toBeEmpty();
  for (const event of ["SessionStart", "UserPromptSubmit", "Stop", "StopFailure"])
    expect(entries(event, REXUME), event).not.toBeEmpty();
  expect(entries("UserPromptSubmit", script("reminders"))).not.toBeEmpty();
  // The script prints the compaction reminder for every SessionStart, and every subagent type needs its reminder.
  expect(entries("SessionStart", script("reminders")).map(({ matcher }) => matcher)).toEqual(["compact"]);
  expect(entries("SubagentStart", script("reminders")).some(({ matcher }) => !matcher || matcher === "*")).toBe(true);
});

test("a guard that fails or hangs blocks the call", () => {
  for (const hook of events.PreToolUse.flatMap(({ hooks }) => hooks).filter(({ command }) => command === GUARD)) {
    expect(hook).toMatchObject({ type: "command", onFailure: "block", timeout: expect.any(Number) });
    expect(hook.timeout).toBeGreaterThan(0);
  }
});

test("every hook is registered once and every script here is registered", () => {
  const registered = Object.entries(events).flatMap(([event, list]) =>
    list.flatMap(({ matcher, hooks }) => hooks.map(({ command }) => ({ event, matcher, command }))),
  );
  expect(new Set(registered.map((hook) => JSON.stringify(hook))).size).toBe(registered.length);
  const commands = new Set(
    registered.map(({ command }) => command).filter((command) => command !== GUARD && command !== REXUME),
  );
  // Only an `executable_` source deploys as an executable.
  const sources = readdirSync(import.meta.dir).flatMap(
    (name) => name.match(/^executable_(.+?)(?:\.tmpl)?$/)?.[1] ?? [],
  );
  expect([...commands].sort()).toEqual(sources.map((name) => `~/.claude/hooks/${name}`).sort());
});
