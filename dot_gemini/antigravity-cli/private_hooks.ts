const home = process.env.HOME!;
const gemini = home + "/.gemini/";
const event = await Bun.stdin.json();
process.env.PATH = "/opt/homebrew/bin:/usr/bin:/bin";

function checkTool() {
  const { cwd, toolCall: { name, args } } = event;
  // Passing edit bodies can exceed the guard's 256 KiB input limit.
  const { CommandLine, Cwd, Path } = args;
  const toolCall = { name, args: { CommandLine, Cwd, Path } };
  const guard = Bun.spawnSync(["/opt/homebrew/opt/agent-guard/bin/agent-guard", "--runtime", "agy"], {
    stdin: Buffer.from(JSON.stringify({ cwd, toolCall })), timeout: 4000,
  });
  if (!guard.success) {
    const reason = guard.stderr.toString().trim();
    if (!reason) process.exit(1);
    return { decision: "deny", reason };
  }
  if (name === "edit_file" || name === "write_file") {
    const file_path = args.Path.startsWith("/") ? args.Path : cwd + "/" + args.Path;
    const check = Bun.spawnSync([home + "/.claude/hooks/pre-edit-warn-chezmoi.sh"], {
      stdin: Buffer.from(JSON.stringify({ tool_input: { file_path } })), timeout: 4000,
    });
    if (!check.success) process.exit(1);
    const output = check.stdout.toString();
    if (output) {
      const { permissionDecision, permissionDecisionReason } = JSON.parse(output).hookSpecificOutput;
      return { decision: permissionDecision, reason: permissionDecisionReason };
    }
  }
  return {};
}

function checkOutput() {
  const result = event.result ?? "";
  const error = event.error ?? "";
  if (typeof result !== "string" || typeof error !== "string") process.exit(1);
  const scan = Bun.spawnSync([
    "/opt/homebrew/opt/gitleaks/bin/gitleaks", "stdin", "--config", home + "/.config/gitleaks/agent-output.toml",
    "--ignore-gitleaks-allow", "--gitleaks-ignore-path", "/dev/null", "--no-banner", "--redact",
    "--log-level", "error", "--exit-code", "0", "--report-format", "json", "--report-path", "-",
  ], { stdin: Buffer.from(result + "\n" + error + "\n"), timeout: 8000, stderr: "ignore" });
  if (!scan.success) process.exit(1);
  let report;
  try {
    report = JSON.parse(scan.stdout.toString());
  } catch {
    process.exit(1);
  }
  if (!Array.isArray(report)) process.exit(1);
  const rules = new Set<string>();
  for (const hit of report) {
    if (typeof hit?.RuleID !== "string" || !/^[A-Za-z0-9_.-]+$/.test(hit.RuleID)) process.exit(1);
    rules.add(hit.RuleID);
  }
  if (!rules.size) return {};
  return { overwriteResult: "Output withheld because it may contain secrets (" + [...rules].sort().join(", ") + ")." };
}

function checkpoints(path: string, evidence: string, first: boolean) {
  if (!path.startsWith(gemini + "antigravity-cli/brain/")) return {};
  try {
    // One invocation can append a checkpoint, a reply and several tool results.
    const log = Buffer.from(Bun.mmap(path, { shared: false }).buffer);
    let pending: boolean | undefined;
    let count = 0;
    let end = log.length;
    while (end > 1 && (first || pending === undefined)) {
      const start = log.lastIndexOf(10, end - 2) + 1;
      const line = log.subarray(start, end);
      end = start;
      if (!line.includes("CHECKPOINT") && (pending !== undefined || !line.includes("SYSTEM_MESSAGE"))) continue;
      const step = JSON.parse(line.toString());
      if (step.type === "CHECKPOINT") {
        pending ??= true;
        count++;
      } else if (step.type === "SYSTEM_MESSAGE" && step.content?.includes(evidence)) {
        pending ??= false;
      }
    }
    return { pending, count };
  } catch {
    // A missing or incomplete transcript must not suppress the turn's evidence reminder.
    return {};
  }
}

async function handle() {
  const path = (event.transcriptPath ?? "").replace(/^~\//, home + "/");
  if (path.startsWith(gemini + "antigravity/") || path.startsWith(gemini + "antigravity-ide/")) return {};
  if (event.hookEventName === "PreToolUse") return checkTool();
  if (event.hookEventName === "PostToolUse") return checkOutput();
  if (event.hookEventName === "PreInvocation") {
    const { evidence, compaction, handoff } = await import(import.meta.dir + "/reminders.ts");
    const first = (event.invocationNum ?? 0) === 0;
    const { pending, count = 0 } = checkpoints(path, evidence, first);
    if (!first && !pending) return {};
    let message = pending ? compaction + "\n\n" + evidence : evidence;
    if (first && count >= 4) message += "\n\n" + handoff.replace("{n}", String(count));
    return { injectSteps: [{ systemMessage: { systemMessage: message } }] };
  }
  return {};
}

console.log(JSON.stringify(await handle()));
