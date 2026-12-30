import { afterAll, expect, test } from "bun:test";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const [SHA, OLD, MERGE] = ["a", "b", "c"].map((letter) => letter.repeat(40));
const MR = "https://gitlab.example.com/group/project/-/merge_requests/7";
const PIPELINE = "https://gitlab.example.com/p/100";

const bin = mkdtempSync(join(tmpdir(), "ci-wait-"));
afterAll(() => rmSync(bin, { recursive: true }));
// The stub answers the n-th call for a key from $CASE/<key>.<n>, or else from $CASE/<key>.
writeFileSync(
  join(bin, "glab"),
  `#!/bin/sh
case $4 in
  */merge_requests/7) key=mr ;;
  */repository/commits/*/statuses*) key=statuses ;;
  */repository/commits/*) key=commit-\${4##*/} ;;
  */jobs*) key=jobs ;;
  */bridges*) key=bridges ;;
esac
echo >>"$CASE/$key.calls"
count=$(($(wc -l <"$CASE/$key.calls")))
if [ -e "$CASE/$key.$count" ]; then cat "$CASE/$key.$count"; else cat "$CASE/$key"; fi
`,
  { mode: 0o755 },
);

const mr = (status: string, sha = SHA, ref = "refs/merge-requests/7/head") => ({
  sha: SHA,
  head_pipeline: { id: 100, project_id: 10, sha, ref, status, web_url: PIPELINE },
});
const job = (id: number, status: string, allow_failure = false) => ({
  id,
  name: `job ${id}`,
  status,
  allow_failure,
  web_url: `https://gitlab.example.com/j/${id}`,
});
const check = (status: string, description = "", target_url = PIPELINE) => ({
  id: 9,
  name: "visual review",
  status,
  target_url,
  description,
});
const review = check("running", "Waiting for visual changes to be accepted", "https://review.example.com/9");

const wait = (status: string, answers: Record<string, object | object[]> = {}, args = [MR, "--timeout", "10s"]) => {
  const dir = mkdtempSync(join(bin, "case-"));
  for (const [key, value] of Object.entries({
    mr: mr(status),
    jobs: job(1, "success"),
    bridges: [],
    statuses: [],
    ...answers,
  })) {
    writeFileSync(
      join(dir, key),
      [value]
        .flat()
        .map((item) => `${JSON.stringify(item)}\n`)
        .join(""),
    );
  }
  const { exitCode, stdout, stderr } = Bun.spawnSync(["zsh", join(import.meta.dir, "executable_ci-wait"), ...args], {
    // An agent sandbox can make zsh's default for temporary files unwritable.
    env: {
      ...process.env,
      PATH: `${bin}:${process.env.PATH}`,
      CASE: dir,
      CI_WAIT_INTERVAL: "0.1",
      TMPPREFIX: "/nonexistent/zsh",
    },
  });
  return `${exitCode} ${stdout}${stderr}`;
};

test("reports the pipeline's result", () => {
  expect(wait("failed", { jobs: job(1, "failed") })).toMatch(/^1 [^]*\/j\/1/);
  expect(wait("skipped", { jobs: [] })).toMatch(/^1 .*skipped/);
  expect(wait("canceled", { statuses: review })).toMatch(/^1 .*canceled/);
  expect(wait("running", { jobs: job(1, "running") }, [MR, "--timeout", "1s"])).toStartWith("124 ");
});

test("does not take a job that starts between reads for an external review", () => {
  expect(
    wait(
      "success",
      {
        "mr.1": mr("running"),
        "jobs.1": job(1, "created"),
        "statuses.1": job(1, "running"),
        jobs: [job(1, "success"), job(2, "manual", true), job(3, "failed", true)],
      },
      [MR, "--timeout", "90"],
    ),
  ).toStartWith(`0 ci-wait: passed: ${PIPELINE}`);
});

test("waits for an external check, then hands an open one over", () => {
  expect(
    wait("success", { "mr.1": mr("running"), "statuses.1": check("pending"), statuses: check("success") }),
  ).toStartWith("0 ");
  expect(wait("running", { "statuses.1": review })).toMatch(
    /^2 [^]*review\.example\.com\/9: Waiting for visual changes/,
  );
  expect(wait("running", { statuses: [job(1, "success"), check("pending", "Waiting for approval")] })).toMatch(
    /^2 [^]*Waiting for approval/,
  );
  // A retried job restarts the time a pending check gets to publish its review.
  expect(wait("running", { "jobs.2": job(2, "running"), statuses: check("pending"), "statuses.6": review })).toMatch(
    /^2 [^]*review\.example\.com\/9/,
  );
});

test("hands over blocking manual jobs and bridges", () => {
  expect(wait("manual", { jobs: [job(1, "manual"), job(3, "created")], bridges: job(2, "manual") })).toMatch(
    /^2 [^]*\/j\/1[^]*\/j\/2/,
  );
});

test("waits for the pipeline of the current head", () => {
  const merged = mr("success", MERGE, "refs/merge-requests/7/merge");
  expect(wait("success", { mr: merged, [`commit-${MERGE}`]: { parent_ids: [OLD, SHA] } })).toStartWith("0 ");
  expect(wait("success", { "mr.1": mr("failed", OLD) }, ["--timeout", "9m", MR])).toStartWith("0 ");
  // After a rollback the dropped commit has the current head as its parent.
  expect(wait("failed", { "mr.1": mr("success", OLD), [`commit-${OLD}`]: { parent_ids: [SHA] } }, [MR])).toStartWith(
    "1 ",
  );
});
