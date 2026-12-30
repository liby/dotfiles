import { afterAll, expect, test } from "bun:test";
import { chmodSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

// Run the wrapper against a stand-in `mk` that prints a fixture where the real one would run
// slackcli, and answers the wrapper's auth.test probe as user U1.
const dir = mkdtempSync(join(tmpdir(), "slackcli-"));
afterAll(() => rmSync(dir, { recursive: true, force: true }));
const source = await Bun.file(import.meta.dir + "/executable_slackcli.tmpl").text();
writeFileSync(
  dir + "/slackcli.ts",
  source
    .replace(/\{\{.*?\}\}/, '"https://gateway.example"')
    .replace('"/opt/homebrew/bin/mk"', JSON.stringify(dir + "/mk")),
);
writeFileSync(
  dir + "/mk",
  `#!/bin/sh
case "$*" in
  *auth.test*) echo '{"ok":true,"user_id":"U1"}' ;;
  *) cat "${dir}/stdout"; exit "$(cat "${dir}/status")" ;;
esac
`,
);
chmodSync(dir + "/mk", 0o755);
const { reactionNote } = await import(dir + "/slackcli.ts");

const page = (messages: object[], rest: object = {}) =>
  JSON.stringify({
    messages,
    users: [
      { id: "U1", name: "me" },
      { id: "U2", name: "colleague" },
    ],
    ...rest,
  });
const thread = page([
  { ts: "1.0", user: "U1", text: "question" },
  {
    ts: "2.0",
    user: "U2",
    text: "answer",
    reactions: [
      { name: "ok_hand", users: ["U1"] },
      { name: "tada", users: ["U2"] },
    ],
  },
  { ts: "3.0", user: "U2", text: "more — 好", reactions: [{ name: "eyes", users: ["U2", "U1"] }] },
]);

async function run(args: string[], stdout: string, status = 0) {
  writeFileSync(dir + "/stdout", stdout);
  writeFileSync(dir + "/status", String(status));
  const child = Bun.spawn(["bun", dir + "/slackcli.ts", ...args], {
    env: { ...process.env, HOME: dir },
    stdout: "pipe",
    stderr: "pipe",
  });
  return {
    stdout: await new Response(child.stdout).text(),
    stderr: await new Response(child.stderr).text(),
    status: await child.exited,
  };
}

test("a JSON conversation read keeps stdout unchanged and adds the note on stderr", async () => {
  const result = await run(["conversations", "read", "C1", "--json"], thread);
  expect(result.stdout).toBe(thread);
  expect(result.stderr).toContain("eyes on 3.0");
  expect(result.status).toBe(0);
});

test("other commands and failed reads pass through without a note", async () => {
  expect(await run(["conversations", "read", "C1"], thread)).toEqual({ stdout: thread, stderr: "", status: 0 });
  expect(await run(["search", "messages", "x", "--json"], thread)).toEqual({ stdout: thread, stderr: "", status: 0 });
  expect(await run(["conversations", "read", "C1", "--json"], thread, 3)).toEqual({
    stdout: thread,
    stderr: "",
    status: 3,
  });
});

test("the note names the newest author and only the user's own reactions, newest first", () => {
  const note = reactionNote(thread, [], "U1");
  expect(note).toContain("3.0 is from colleague");
  expect(note).toMatch(/eyes on 3\.0.*ok_hand on 2\.0/);
  expect(note).not.toContain("tada");
  expect(reactionNote(thread, [], "U2")).toMatch(/3\.0 is from you.*eyes on 3\.0.*tada on 2\.0/);
});

test("the note separates no reaction from reactions it cannot see", () => {
  expect(reactionNote(page([{ ts: "1.0", user: "U2", text: "hello" }]), [], "U1")).toContain("none of the 1 shown");
  for (const args of [
    ["--fields", "ts,user,text"],
    ["--fields=ts,text"],
    ["--fields", "user,reactions"],
    ["--fields", "ts,reactions.name"],
  ]) {
    const note = reactionNote(thread, args, "U1");
    expect(note).toContain("--fields left out");
    expect(note).not.toContain("eyes");
  }
  expect(reactionNote(thread, ["--fields", "ts, user, reactions"], "U1")).toContain("eyes on 3.0");
});

test("the note says when the page is partial", () => {
  expect(reactionNote(page([{ ts: "1.0", user: "U2", text: "hello" }], { has_more: true }), [], "U1")).toContain(
    "has_more is true",
  );
  expect(reactionNote(page([{ ts: "1.0" }], { has_more: true }), ["--fields=ts"], "U1")).toContain("has_more is true");
  expect(reactionNote(thread, [], "U1")).not.toContain("has_more");
});

test("the note is skipped for output it cannot read", () => {
  expect(reactionNote("not json", [], "U1")).toBeUndefined();
  expect(reactionNote(page([]), [], "U1")).toBeUndefined();
});
