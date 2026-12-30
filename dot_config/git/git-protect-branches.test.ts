import { afterAll, expect, test } from "bun:test";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const dir = mkdtempSync(join(tmpdir(), "protect-branches-"));
afterAll(() => rmSync(dir, { recursive: true }));
const env = { PATH: process.env.PATH!, GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1" };
const setup = Bun.spawnSync(
  [
    "sh",
    "-ec",
    `
  git init -q -b stable seed
  git -C seed -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m init
  git clone -q --bare seed remote.git
  git clone -q remote.git clone
  git init -q unlinked
  git -C unlinked remote add origin "$PWD/remote.git"`,
  ],
  { cwd: dir, env },
);
if (setup.exitCode) throw new Error(setup.stderr.toString());

const push = (ref: string, { repo = "clone", agent = { CODEX_THREAD_ID: "t" } as Record<string, string> } = {}) => {
  const zero = "0".repeat(40);
  const { exitCode, stderr } = Bun.spawnSync(
    ["sh", join(import.meta.dir, "executable_git-protect-branches"), "origin", join(dir, "remote.git")],
    {
      cwd: join(dir, repo),
      env: { ...env, ...agent },
      stdin: Buffer.from(`refs/heads/x ${zero} ${ref} ${zero}\n`),
    },
  );
  return exitCode === 0 ? "passed" : `${exitCode} ${stderr}`;
};
const refused = (branch: string) => expect.stringContaining(`1 git-protect-branches: refused the push to ${branch};`);

test("refuses an agent's push to a shared branch", () => {
  expect(push("refs/heads/main")).toEqual(refused("main"));
  expect(push("refs/heads/release/1.2")).toEqual(refused("release/1.2"));
  expect(push("refs/heads/stable")).toEqual(refused("stable"));
  // Without a remote HEAD ref the hook asks the remote for its default branch.
  expect(push("refs/heads/stable", { repo: "unlinked" })).toEqual(refused("stable"));
});

test("lets a task branch, a tag and the user's own push through", () => {
  expect(push("refs/heads/feature/x")).toBe("passed");
  expect(push("refs/tags/v1.0.0")).toBe("passed");
  expect(push("refs/heads/main", { agent: {} })).toBe("passed");
});

test.each(["ANTIGRAVITY_CONVERSATION_ID", "CLAUDE_CODE_CHILD_SESSION", "PI_CODING_AGENT"])(
  "recognizes an agent by %s",
  (name) => {
    expect(push("refs/heads/main", { agent: { [name]: "1" } })).toEqual(refused("main"));
  },
);
