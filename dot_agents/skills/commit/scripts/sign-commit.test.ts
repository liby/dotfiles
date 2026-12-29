import { afterAll, expect, test } from "bun:test";
import { execFileSync } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";

const dir = mkdtempSync(tmpdir() + "/sign-commit-");
afterAll(() => rmSync(dir, { recursive: true, force: true }));
const primary = "A".repeat(40);
const card = "B".repeat(40);
const env: NodeJS.ProcessEnv = {
  PATH: dir + ":/opt/homebrew/bin:/usr/bin:/bin",
  HOME: dir, TMPDIR: dir, GIT_CONFIG_NOSYSTEM: "1",
  SIGN_HOST: "Peer", SIGN_SERVER: "server", SIGN_SESSION: "session",
  SIGN_MAC: "Desk", SIGN_CLIENT: "old", SIGN_PRIMARY: primary,
};

function script(name: string, body: string) {
  writeFileSync(dir + "/" + name, body, { mode: 0o755 });
}

const source = readFileSync(import.meta.dir + "/executable_sign-commit", "utf8");
script("sign", source.replaceAll("/opt/homebrew/bin/gpg", "./gpg"));
script("rex", `#!${process.execPath}
if (process.argv.includes("client")) {
  const info = { kind: "app", platform: "macos", label: "Desk" };
  console.log(JSON.stringify({ clients: [{ client_id: await Bun.file("client").text(), connection_state: "connected", info }] }));
} else {
  const result = Bun.spawnSync((await Bun.stdin.json()).argv);
  console.log(JSON.stringify({ ok: result.exitCode === 0, output: result.stderr.toString() + result.stdout }));
}`);
script("gpg", `#!/bin/sh -e
if [ "$1" = "--status-fd=2" ]; then
  echo "$*" >> calls
  cat > payload
  echo "[GNUPG:] SIG_CREATED D 1 8 00 0 ${card}" >&2
  printf '%s\\n' '-----BEGIN PGP SIGNATURE-----' '' fixture '-----END PGP SIGNATURE-----'
else
  while [ "$1" != --verify ]; do shift; done
  grep -Fxq fixture "$2"
  cmp - payload
  echo "[GNUPG:] GOODSIG ${card.slice(-16)} Test"
  echo "[GNUPG:] VALIDSIG ${card} 2001-01-01 0 0 4 0 1 8 00 ${primary}"
fi`);

function git(...args: string[]) {
  return execFileSync("git", ["-c", "user.name=Test", "-c", "user.email=test@example.org", ...args],
    { cwd: dir, env, encoding: "utf8", stdio: "pipe" });
}

test("a signature-only amend preserves the empty commit and rechecks the client after hooks", () => {
  git("init", "-q");
  git("commit", "--no-gpg-sign", "--allow-empty", "-m", "before • 一");
  const original = git("cat-file", "commit", "HEAD");
  env.SIGN_OID = git("rev-parse", "HEAD").trim();
  env.GIT_COMMITTER_DATE = git("show", "-s", "--format=%cd", "--date=raw").trim();
  writeFileSync(dir + "/client", "old");
  git("add", "client");
  const amend = () => git("-c", "gpg.openpgp.program=./sign", "commit", "-S" + card + "!",
    "--amend", "--only", "--allow-empty", "--no-edit", "--cleanup=verbatim");

  script(".git/hooks/commit-msg", '#!/bin/sh\necho changed >> "$1"\n');
  expect(amend).toThrow();
  expect(existsSync(dir + "/calls")).toBe(false);

  script(".git/hooks/commit-msg", "#!/bin/sh\nprintf new >client\n");
  env.SIGN_PRIMARY = "C".repeat(40);
  expect(amend).toThrow();
  expect(readFileSync(dir + "/payload", "utf8")).toBe(original);
  expect(git("rev-parse", "HEAD").trim()).toBe(env.SIGN_OID);

  env.SIGN_PRIMARY = primary;
  env.SIGN_CLIENT = "new";
  amend();
  const calls = readFileSync(dir + "/calls", "utf8").trim().split("\n");
  expect(calls).toEqual([
    expect.stringContaining("--pinentry-mode error"),
    expect.not.stringContaining("--pinentry-mode"),
  ]);
  expect(git("diff", "--cached", "--name-only")).toBe("client\n");
});
