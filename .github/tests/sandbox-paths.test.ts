import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";

const ROOT = resolve(import.meta.dir, "../..");
const read = (path: string) => readFileSync(join(ROOT, path), "utf8");

// A writable ~/.config entry that bypasses the credential-directory registry
// leaves a CLI session readable to agents without declaring it to the guard.
// The write-list templates are not plain JSON, so their text is searched.
const WRITE_LIST_SOURCES = [
  ".chezmoitemplates/sandbox/allowed-write-paths.json",
  ".chezmoitemplates/claude/settings.json",
  ".chezmoitemplates/codex/config.toml",
  "private_dot_pi/private_agent/extensions/sandbox.json.tmpl",
];
test("only chezmoi's state file is writable under ~/.config outside the credential registry", () => {
  for (const path of WRITE_LIST_SOURCES) {
    const entries = read(path).match(/"(?:~|\{\{ \.chezmoi\.homeDir \}\})\/\.config(?:\/[^"]*)?"/g) ?? [];
    expect(entries, path).toEqual(
      path.endsWith("/allowed-write-paths.json") ? ['"~/.config/chezmoi/chezmoistate.boltdb"'] : [],
    );
  }
  expect(read(".chezmoitemplates/antigravity/settings.json")).not.toMatch(/write_file\([^)]*\/\.config\b/);
});

// The write list is derived by template lookup of `allowWrite`, so a misspelt
// key silently leaves a CLI unable to save its refreshed session, and a string
// value such as "false" still grants the write.
test("credential-directory registry entries have only a path and a boolean allowWrite", () => {
  const entries: Record<string, unknown>[] = JSON.parse(read(".chezmoitemplates/sandbox/credential-directories.json"));
  for (const entry of entries) {
    expect(Object.keys(entry).filter((key) => key !== "path" && key !== "allowWrite")).toEqual([]);
    expect(typeof entry.path).toBe("string");
    if ("allowWrite" in entry) expect(typeof entry.allowWrite).toBe("boolean");
  }
});
