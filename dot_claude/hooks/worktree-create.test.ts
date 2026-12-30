import { afterAll, expect, test } from "bun:test";
import { mkdirSync, mkdtempSync, realpathSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const home = realpathSync(mkdtempSync(join(tmpdir(), "worktree-create-")));
afterAll(() => rmSync(home, { recursive: true }));
const repository = join(home, "app");
mkdirSync(repository);
const env = { ...process.env, HOME: home, GIT_CONFIG_GLOBAL: "/dev/null" };
const git = (...args: string[]) =>
  Bun.spawnSync(["git", "-c", "user.name=t", "-c", "user.email=t@example.com", ...args], { cwd: repository, env });
git("init", "--initial-branch", "main");
git("commit", "--allow-empty", "--message", "first");
const create = (name: string) => {
  const run = Bun.spawnSync(["bash", join(import.meta.dir, "executable_worktree-create.sh")], {
    stdin: Buffer.from(JSON.stringify({ name, cwd: repository })),
    env,
  });
  return { ok: run.success, path: run.stdout.toString().trim() };
};

test("creates a worktree on a new branch and returns it again", () => {
  const path = join(home, "Code/worktrees/app-feature-x");
  expect(create("feature/x")).toEqual({ ok: true, path });
  expect(git("-C", path, "branch", "--show-current").stdout.toString()).toBe("feature/x\n");
  expect(create("feature/x")).toEqual({ ok: true, path });
});

test("finds a worktree by its branch wherever it is", () => {
  const path = join(home, "elsewhere");
  git("worktree", "add", "-b", "fix/y", path);
  expect(create("fix/y")).toEqual({ ok: true, path });
});

test("refuses the branch of the main checkout and a name that is an option", () => {
  expect(create("main")).toEqual({ ok: false, path: "" });
  expect(create("-m")).toEqual({ ok: false, path: "" });
  expect(git("branch", "--show-current").stdout.toString()).toBe("main\n");
});
