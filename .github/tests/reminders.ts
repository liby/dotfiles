import { readFileSync } from "node:fs";
import { join } from "node:path";

const fragment = (name: string) =>
  readFileSync(join(import.meta.dir, "../../.chezmoitemplates/agents/reminders", `${name}.md`), "utf8").trim();

export const compaction = fragment("compaction");
export const evidence = fragment("evidence");
export const handoff = (count: number) => fragment("handoff").replace("{n}", String(count));

/** Renders a template whose only directives include reminder fragments. */
export const render = (path: string) =>
  readFileSync(path, "utf8").replace(
    /\{\{ includeTemplate "agents\/reminders\/(\w+)\.md" \. \| trim( \| toJson)? \}\}/g,
    (_, name, json) => (json ? JSON.stringify(fragment(name)) : fragment(name)),
  );
