import { afterAll, expect, test } from "bun:test";
import { mkdirSync, mkdtempSync, rmSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";

const home = mkdtempSync(tmpdir() + "/agy-");
afterAll(() => rmSync(home, { recursive: true, force: true }));
const cli = home + "/.gemini/antigravity-cli";
const hooks = home + "/.claude/hooks";
const transcriptPath = cli + "/brain/test/transcript_full.jsonl";
const templates = import.meta.dir + "/../../.chezmoitemplates";
const registry = await Bun.file(templates + "/antigravity/hooks.json").json();
const fragment = async (name: string) => (await Bun.file(templates + "/agents/reminders/" + name + ".md").text()).trim();
const evidence = await fragment("evidence");
const compaction = await fragment("compaction");
const source = await Bun.file(import.meta.dir + "/private_hooks.ts").text();
mkdirSync(home + "/.proto/bin", { recursive: true });
symlinkSync(process.execPath, home + "/.proto/bin/bun");
mkdirSync(hooks, { recursive: true });
mkdirSync(cli + "/brain/test", { recursive: true });
writeFileSync(cli + "/hooks.ts", source
  .replace("/opt/homebrew/opt/agent-guard/bin/agent-guard", home + "/guard")
  .replace("/opt/homebrew/opt/gitleaks/bin/gitleaks", home + "/gitleaks"));

function invoke(hookEventName: string, fields: object, name?: string) {
  const [entry] = registry[hookEventName];
  if (name) expect(name).toMatch(new RegExp(entry.matcher));
  const payload = hookEventName === "PreToolUse" ? { toolCall: { name, args: fields } } : fields;
  const event = { hookEventName, cwd: home, transcriptPath, ...payload };
  const result = Bun.spawnSync(["/bin/sh", "-c", name ? entry.hooks[0].command : entry.command], {
    stdin: Buffer.from(JSON.stringify(event)), env: { HOME: home, PATH: "/usr/bin:/bin" },
  });
  return JSON.parse(result.stdout.toString());
}

function executable(path: string, script: string) {
  writeFileSync(path, "#!/bin/sh\n" + script, { mode: 0o700 });
}

test("checks the command or path before consulting chezmoi and blocks a missing guard", () => {
  const guard = home + "/guard";
  executable(guard, "cat >&2\nexit 2");
  const command = { CommandLine: "pwd", Cwd: home + "/project" };
  const checked = invoke("PreToolUse", command, "run_command");
  expect(JSON.parse(checked.reason).toolCall).toEqual({ name: "run_command", args: command });
  const reply = invoke("PreToolUse", { Path: "a b", Content: "x".repeat(300000) }, "write_file");
  expect(reply.decision).toBe("deny");
  expect(JSON.parse(reply.reason)).toEqual({ cwd: home, toolCall: { name: "write_file", args: { Path: "a b" } } });
  executable(guard, "exit 0");
  expect(invoke("PreToolUse", { Path: "notes" }, "read_file")).toEqual({});
  executable(hooks + "/pre-edit-warn-chezmoi.sh", `case "$(cat)" in
    *'"${home}/a b"'*) echo '{"hookSpecificOutput":{"permissionDecision":"ask","permissionDecisionReason":"managed"}}';;
  esac`);
  expect(invoke("PreToolUse", { Path: "a b" }, "edit_file")).toEqual({ decision: "ask", reason: "managed" });
  unlinkSync(guard);
  expect(invoke("PreToolUse", { CommandLine: "pwd" }, "run_command").decision).toBe("deny");
});

test("withholds command and task output unless Gitleaks reports it clean", () => {
  const scanner = home + "/gitleaks";
  executable(scanner, `
  for flag in "--config $HOME/.config/gitleaks/agent-output.toml" "--ignore-gitleaks-allow" "--gitleaks-ignore-path /dev/null"; do
    case " $* " in *" $flag "*) ;; *) exit 1;; esac
  done
  case "$(cat)" in
    *flagged*) echo '[{"RuleID":"sample","Match":"private"}]';;
    *broken*) echo "[]"; exit 1;;
    *malformed*) echo '[{"Match":"private"}]';;
    *) echo '[]';;
  esac`);
  expect(invoke("PostToolUse", { result: "ordinary" }, "run_command")).toEqual({});
  for (const reply of [
    invoke("PostToolUse", { result: "flagged" }, "run_command"),
    invoke("PostToolUse", { error: "flagged" }, "manage_task"),
  ]) {
    expect(reply.overwriteResult).toContain("sample");
    expect(reply.overwriteResult).not.toContain("private");
  }
  expect(invoke("PostToolUse", { result: "broken" }, "run_command").overwriteResult).toBeTruthy();
  const { overwriteResult } = invoke("PostToolUse", { result: "malformed" }, "run_command");
  expect(overwriteResult).toBeTruthy();
  expect(overwriteResult).not.toContain("private");
  unlinkSync(scanner);
  expect(invoke("PostToolUse", { result: "ordinary" }, "run_command").overwriteResult).toBeTruthy();
});

test("reminds once per checkpoint and suggests handoff only at the start of a turn after four", async () => {
  const handoff = await fragment("handoff");
  const template = await Bun.file(import.meta.dir + "/private_reminders.ts.tmpl").text();
  writeFileSync(cli + "/reminders.ts", template
    .replace('{{ includeTemplate "agents/reminders/handoff.md" . | trim | toJson }}', JSON.stringify(handoff))
    .replace('{{ includeTemplate "agents/reminders/compaction.md" . | trim | toJson }}', JSON.stringify(compaction))
    .replace('{{ includeTemplate "agents/reminders/evidence.md" . | trim | toJson }}', JSON.stringify(evidence)));
  function message(invocationNum: number, ...steps: (string | object)[]) {
    writeFileSync(transcriptPath, steps.map(step => JSON.stringify(typeof step === "string" ? { type: step } : step)).join("\n") + "\n");
    return invoke("PreInvocation", { invocationNum }).injectSteps?.[0].systemMessage.systemMessage;
  }
  const both = compaction + "\n\n" + evidence;
  const sent = { type: "SYSTEM_MESSAGE", content: both };
  const automatic = ["CHECKPOINT", "PLANNER_RESPONSE", "GENERIC"];
  expect(message(0, "USER_INPUT")).toBe(evidence);
  expect(message(1, "USER_INPUT", "PLANNER_RESPONSE")).toBeUndefined();
  const three = ["CHECKPOINT", "CHECKPOINT", "CHECKPOINT"];
  expect(message(0, ...three, "PLANNER_RESPONSE", "USER_INPUT")).toBe(both);
  expect(message(0, ...three, sent, "CHECKPOINT", "USER_INPUT")).toBe(both + "\n\n" + handoff.replace("{n}", "4"));
  expect(message(0, ...three, ...automatic, "CHECKPOINT", sent, "USER_INPUT")).toBe(evidence + "\n\n" + handoff.replace("{n}", "5"));
  expect(message(3, ...automatic, sent, "PLANNER_RESPONSE")).toBeUndefined();
  expect(message(4, ...three, sent, ...automatic, { type: "SYSTEM_MESSAGE", content: "other hook" })).toBe(both);
  writeFileSync(transcriptPath, '{"type":"CHECKPOINT"\n' + '{"type":"CHECKPOINT"}\n'.repeat(4));
  expect(invoke("PreInvocation", { invocationNum: 0 }).injectSteps[0].systemMessage.systemMessage).toBe(both);
});
