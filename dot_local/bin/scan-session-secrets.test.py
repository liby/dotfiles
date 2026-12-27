import base64
from compression import zstd
from contextlib import closing
import json
from pathlib import Path
import secrets
import sqlite3
import string
import subprocess
import tempfile
import unittest

SCAN = Path(__file__).resolve().with_name("executable_scan-session-secrets")
CONFIG = SCAN.parents[2] / "dot_config/gitleaks/agent-output.toml"


class SessionScan(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.claude = self.home / ".claude/projects/project/session"
        self.codex = self.home / ".codex/sessions"
        self.pi = self.home / ".pi/agent/sessions/project"
        self.agy = self.home / ".gemini/antigravity-cli"
        for path in (self.claude / "subagents", self.claude / "tool-results", self.codex,
                     self.pi, self.agy / "brain", self.agy / "conversations"):
            path.mkdir(parents=True)
        self.db = self.agy / "conversations/session.db"

    def scan(self, status, *args, config=CONFIG, **env):
        result = subprocess.run(
            [SCAN, "--config", config, *args], cwd=self.home,
            env={"HOME": str(self.home), **env}, text=True, capture_output=True, timeout=30,
        )
        self.assertEqual(result.returncode, status)
        return result.stdout.splitlines(), result.stderr

    def test_locations_without_values(self):
        # Gitleaks skips low-entropy examples but flags realistic literals in the repository.
        token = "ghp_" + "".join(secrets.choice(string.ascii_letters + string.digits) for _ in range(36))
        bearer = secrets.token_hex(22)
        basic = base64.b64encode(secrets.token_bytes(9)).decode()
        key = base64.b64encode(secrets.token_bytes(32)).decode()
        sub = self.claude / "subagents/agent.jsonl"
        sub.write_text(json.dumps({"text": f"token: {token} # gitleaks:allow"}))
        request = self.claude / "tool-results/request.txt"
        request.write_text(json.dumps({"request": json.dumps({"Authorization": "Bearer " + bearer})})
                           + f"\n> Authorization: Basic {basic}\n> Authorization: ApiKey {key}\n")
        pi = self.pi / "session.jsonl"
        pi.write_text(json.dumps({"text": f"postgres://user:sample:{bearer}@db.invalid/app"}))
        log = self.agy / "brain/transcript_full.jsonl"
        log.write_text(json.dumps({"result": token}))
        with closing(sqlite3.connect(self.db)) as db:
            db.execute("CREATE TABLE steps(content TEXT, step_payload BLOB)")
            payload = b"\x44Authorization: Bearer " + bearer.encode() + b"\r\n"
            db.execute("INSERT INTO steps VALUES (?, ?)", (token, b"\x18\x82\x01\x22" + payload))
            db.execute("INSERT INTO steps VALUES (NULL, ?)", (b"\x22" + payload,))
            db.execute("INSERT INTO steps VALUES (NULL, ?)", (b"\x0a" + payload,))
            db.commit()
        archive = self.home / ".codex/archived_sessions/rollout.jsonl.zst"
        archive.parent.mkdir()
        archive.write_bytes(zstd.compress(json.dumps({"text": "x" * 100000}).encode() + b"\n")
                            + zstd.compress(json.dumps({"output": token}).encode()))
        out, err = self.scan(1)
        for value in (token, bearer, basic, key):
            if value in "\n".join(out) + err:
                self.fail("scanner printed a fixture value")
        self.assertCountEqual(out, [
            f"claude\tgithub-pat\t{sub}:1",
            *(f"claude\tauthorization-header\t{request}:{n}" for n in (1, 2, 3)),
            f"codex\tgithub-pat\t{archive}:2",
            f"pi\turi-credential\t{pi}:1",
            f"agy\tgithub-pat\t{log}:1",
            f"agy\tgithub-pat\t{self.db}:1",
            *(f"agy\tauthorization-header\t{self.db}:{n}" for n in (2, 3, 5)),
        ])
        self.assertEqual(self.scan(0, "--root", f"codex={self.codex}", "codex")[0], [])

    def test_placeholders(self):
        (self.claude / "tool-results/examples.txt").write_text("""Authorization: Bearer undefined
curl -H "Authorization: Bearer $GITHUB_PERSONAL_ACCESS_TOKEN"
postgres://app:<password>@db.internal/app
postgres://app:${DB_PASSWORD_1}@db.internal/app
https://user:password@db.internal/
""")
        self.assertEqual(self.scan(0)[0], [])

    def test_gaps_do_not_hide_later_findings(self):
        record = self.codex / "unfinished.jsonl"
        # Random values can match the generic-api-key allowlists even at high entropy.
        value = base64.urlsafe_b64encode(bytes(range(24))).decode()
        text = f'line one\nconst API_TOKEN = "{value}";\n'
        record.write_text('{"message":\n' + json.dumps({"payload": {"output": text}}))
        saved = self.claude / "tool-results/output.json"
        saved.write_text(json.dumps({"text": text}, indent=2))
        damaged = self.codex / "damaged.jsonl.zst"
        damaged.write_bytes(zstd.compress(b'{}\n')[:-1])
        out, err = self.scan(2, "codex", "claude")
        self.assertIn(str(record), err)
        self.assertIn(str(damaged), err)
        self.assertCountEqual(out, [f"codex\tgeneric-api-key\t{record}:2", f"claude\tgeneric-api-key\t{saved}:2"])

    def test_links_and_missing_roots(self):
        (self.pi / "session.jsonl").write_text("invalid")
        (self.claude / "link.jsonl").symlink_to(self.pi / "session.jsonl")
        (self.claude / "dir").symlink_to(self.pi)
        out, err = self.scan(2, "claude", "codex", "--root", f"codex={self.home}/missing")
        self.assertEqual(out, [])
        for name in ("link.jsonl", "dir", "missing"):
            self.assertIn(f"/{name}\t", err)
        self.assertIn("usage:", self.scan(2, "--root", "codex=")[1])

    def test_database_gaps(self):
        self.db.write_bytes(b"broken")
        self.assertIn(str(self.db), self.scan(2, "agy")[1])
        self.db.with_suffix(".db-wal").write_bytes(b"pending")
        self.assertIn("active journal", self.scan(2, "agy")[1])
        self.assertFalse(self.db.with_suffix(".db-shm").exists())
        self.db.rename(self.db.with_suffix(".sqlite"))
        self.assertIn("no .db files", self.scan(2, "agy")[1])

    def test_scanner_failure(self):
        self.assertEqual(self.scan(2, config=self.home / "absent")[0], [])
        stub = self.home / "gitleaks"
        stub.write_text('#!/bin/sh\nif read -r line; then echo scanner-diagnostic >&2; else echo "[]"; fi\n')
        stub.chmod(0o700)
        (self.pi / "session.jsonl").write_text("{}")
        out, err = self.scan(2, "pi", GITLEAKS=str(stub))
        self.assertEqual(out, [])
        self.assertIn("session.jsonl", err)
        self.assertNotIn("scanner-diagnostic", err)


if __name__ == "__main__":
    unittest.main()
