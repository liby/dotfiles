import { expect, test } from "bun:test";
import { existsSync } from "node:fs";
import { join, resolve } from "node:path";

const ROOT = resolve(import.meta.dir, "../..");

test("retired targets do not remain as removal instructions on other machines", () => {
  const markers = [...new Bun.Glob("**/remove_*").scanSync({ cwd: ROOT, onlyFiles: false })];
  // chezmoi copies children of external_ directories without interpreting attributes.
  const removals = markers.filter(
    (path) =>
      !path
        .split("/")
        .slice(0, -1)
        .some((dir) => dir.startsWith("external_")),
  );
  for (const path of [".chezmoiremove", ".chezmoiremove.tmpl"]) {
    if (existsSync(join(ROOT, path))) removals.push(path);
  }
  expect(removals).toEqual([]);
});
