import { afterAll, expect, test } from "bun:test";
import { mkdtempSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const bin = mkdtempSync(join(tmpdir(), "pre-edit-"));
afterAll(() => rmSync(bin, { recursive: true }));
// A stub chezmoi that manages /home/<source name> from /source/<source name>.
writeFileSync(
  join(bin, "chezmoi"),
  '#!/bin/sh\n[ "$1" = source-path ] || exit 2\ncase $2 in */unmanaged) exit 1 ;; *) echo "/source/${2##*/}" ;; esac\n',
  { mode: 0o755 },
);
symlinkSync(Bun.which("jq")!, join(bin, "jq"));

const run = (name: string, PATH = `${bin}:/usr/bin:/bin`) => {
  const { exitCode, stdout } = Bun.spawnSync(
    ["/bin/bash", join(import.meta.dir, "executable_pre-edit-warn-chezmoi.sh")],
    {
      env: { PATH },
      stdin: Buffer.from(JSON.stringify({ tool_input: { file_path: `/home/${name}` } })),
    },
  );
  expect(exitCode).toBe(0);
  return stdout.length ? JSON.parse(stdout.toString()).hookSpecificOutput : undefined;
};

test("denies an edit of a managed target and names its source", () => {
  for (const name of ["dot_managed.txt", "modify_private_config.yml"]) {
    expect(run(name)).toMatchObject({
      permissionDecision: "deny",
      permissionDecisionReason: expect.stringContaining(`/source/${name}`),
    });
  }
});

test("denies an edit of an encrypted target without naming the ciphertext", () => {
  for (const name of ["encrypted_dot_a.asc", "create_encrypted_dot_a.asc", "modify_encrypted_dot_a.asc"]) {
    const { permissionDecision, permissionDecisionReason } = run(name);
    expect(permissionDecision).toBe("deny");
    expect(permissionDecisionReason).toContain("encrypted");
    expect(permissionDecisionReason).not.toContain(name);
  }
});

test("adds a note without a decision for a partly managed target", () => {
  const output = run("modify_partial.json");
  expect(output.additionalContext).toContain("/source/modify_partial.json");
  expect(output).not.toHaveProperty("permissionDecision");
});

test("stays silent for an unmanaged path or without its tools", () => {
  expect(run("unmanaged")).toBeUndefined();
  for (const tool of ["chezmoi", "jq"]) {
    const only = mkdtempSync(join(bin, "only-"));
    symlinkSync(join(bin, tool), join(only, tool));
    expect(run("dot_managed.txt", only)).toBeUndefined();
  }
});
