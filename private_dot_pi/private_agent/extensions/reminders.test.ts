import { expect, test } from "bun:test";

type Message = { role: string; timestamp: number; content?: string };
const branch = (count: number) => ({ sessionManager: { getBranch: () => Array(count).fill({ type: "compaction" }) } });
type Context = (event: { messages: Message[] }, ctx?: ReturnType<typeof branch>) => { messages: Message[] } | undefined;

const fragment = async (name: string) =>
  (await Bun.file(new URL(`../../../.chezmoitemplates/agents/reminders/${name}.md`, import.meta.url)).text()).trim();
const compaction = await fragment("compaction");
const evidence = await fragment("evidence");
const handoff = await fragment("handoff");
const template = await Bun.file(new URL("./reminders.ts.tmpl", import.meta.url)).text();
const source = template
  .replace('{{ includeTemplate "agents/reminders/handoff.md" . | trim | toJson }}', JSON.stringify(handoff))
  .replace('{{ includeTemplate "agents/reminders/compaction.md" . | trim | toJson }}', JSON.stringify(compaction))
  .replace('{{ includeTemplate "agents/reminders/evidence.md" . | trim | toJson }}', JSON.stringify(evidence));
const script = new Bun.Transpiler({ loader: "ts" }).transformSync(source);
const { default: register } = await import(`data:text/javascript;base64,${Buffer.from(script).toString("base64")}`);
let context: Context;
register({ on: (event: string, handler: Context) => {
  expect(event).toBe("context");
  context = (event, ctx = branch(1)) => handler(event, ctx);
} });

const reminder = (content: string) => expect.objectContaining({ role: "custom", content, display: false });

test("leaves a context without a prompt or compaction unchanged", () => {
  expect(context({ messages: [{ role: "assistant", timestamp: 1 }] })).toBeUndefined();
});

test("places an evidence reminder after every prompt, so earlier requests stay a prefix of later ones", () => {
  const first = { role: "user", timestamp: 1 };
  const reply = { role: "assistant", timestamp: 2 };
  const latest = { role: "user", timestamp: 3 };
  const tool = { role: "toolResult", timestamp: 4 };
  const earlier = context({ messages: [first, reply] })?.messages;
  const messages = [first, reply, latest, tool];
  const later = context({ messages })?.messages;
  expect(later).toEqual([first, reminder(evidence), reply, latest, reminder(evidence), tool]);
  expect(later?.slice(0, earlier?.length)).toEqual(earlier);
  expect(messages).toEqual([first, reply, latest, tool]);
});

test("places both reminders after retained history and the evidence reminder after each prompt", () => {
  const summary = { role: "compactionSummary", timestamp: 10 };
  const kept = { role: "user", timestamp: 2 };
  const current = { role: "user", timestamp: 11 };
  const messages = [summary, kept, current];
  const expected = [summary, kept, reminder(evidence), reminder(compaction), reminder(evidence), current, reminder(evidence)];
  expect(context({ messages })?.messages).toEqual(expected);
  expect(messages).toEqual([summary, kept, current]);
});

test("keeps the evidence reminder after in-turn compaction leaves no prompt", () => {
  const summary = { role: "compactionSummary", timestamp: 10 };
  const kept = { role: "toolResult", timestamp: 2 };
  expect(context({ messages: [summary, kept] })?.messages).toEqual([summary, kept, reminder(compaction), reminder(evidence)]);
});

test("limits handoff to prompts after the fourth compaction on this branch", () => {
  const messages = [
    { role: "compactionSummary", timestamp: 10 },
    { role: "user", timestamp: 2 },
    { role: "user", timestamp: 11 },
  ];
  const before = context({ messages }, branch(3))!.messages;
  expect(context({ messages }, branch(4))?.messages).toEqual([...before, reminder(handoff.replace("{n}", "4"))]);
});
