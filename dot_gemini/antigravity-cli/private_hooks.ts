const home = process.env.HOME!;
const gemini = home + "/.gemini/";
const event = await Bun.stdin.json();
process.env.PATH = "/opt/homebrew/bin:/usr/bin:/bin";

function checkTool() {
  const {
    cwd,
    toolCall: { name, args },
  } = event;
  // Passing edit bodies can exceed the guard's 256 KiB input limit.
  const { CommandLine, Cwd, Path } = args;
  const toolCall = { name, args: { CommandLine, Cwd, Path } };
  const guard = Bun.spawnSync(["/opt/homebrew/opt/agent-guard/bin/agent-guard", "--runtime", "agy"], {
    stdin: Buffer.from(JSON.stringify({ cwd, toolCall })),
    timeout: 4000,
  });
  if (!guard.success) {
    const reason = guard.stderr.toString().trim();
    if (!reason) process.exit(1);
    return { decision: "deny", reason };
  }
  if (name === "edit_file" || name === "write_file") {
    const file_path = args.Path.startsWith("/") ? args.Path : cwd + "/" + args.Path;
    const check = Bun.spawnSync([home + "/.claude/hooks/pre-edit-warn-chezmoi.sh"], {
      stdin: Buffer.from(JSON.stringify({ tool_input: { file_path } })),
      timeout: 4000,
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

function checkpoints(path: string, evidence: string, first: boolean) {
  if (!path.startsWith(gemini + "antigravity-cli/brain/")) return {};
  let pending: boolean | undefined;
  try {
    // One invocation can append a checkpoint, a reply and several tool results.
    const log = Buffer.from(Bun.mmap(path, { shared: false }).buffer);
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
    // An older broken record invalidates the count but not a newer checkpoint.
    return { pending };
  }
}

async function handle() {
  const path = (event.transcriptPath ?? "").replace(/^~\//, home + "/");
  if (path.startsWith(gemini + "antigravity/") || path.startsWith(gemini + "antigravity-ide/")) return {};
  if (event.hookEventName === "PreToolUse") return checkTool();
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
