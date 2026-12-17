#!/usr/bin/env python3
"""Test the parts of tools/make-limit-fixtures.py that need no agent.

Run: python3 -I tools/test-make-limit-fixtures.py

The tests cover the class Scrub, the record filter of rollout(), publish()
and the refusal of an unknown case in main(). They start no agent, no tmux
and no other process. Each test deletes its temporary folder.
"""

import importlib.util
import json
import os
import pathlib
import re
import signal
import tempfile
import types
import unittest
from unittest import mock

SCRIPT = pathlib.Path(__file__).resolve().parent / "make-limit-fixtures.py"
spec = importlib.util.spec_from_file_location("make_limit_fixtures", SCRIPT)
mlf = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mlf)

HOST = "box7"
ACCOUNT = "user"


class TempCase(unittest.TestCase):
    def setUp(self):
        t = tempfile.TemporaryDirectory(prefix="test-limit-")
        self.addCleanup(t.cleanup)
        # The real path, so that the expected values are simple.
        self.tmp = pathlib.Path(os.path.realpath(t.name))


class ScrubTest(TempCase):
    def setUp(self):
        super().setUp()
        # The root of the run is a symbolic link, so that the real path and
        # the given path of each folder differ.
        self.real = self.tmp / "real"
        for d in ("home", "work"):
            (self.real / d).mkdir(parents=True)
        self.link = self.tmp / "link"
        self.link.symlink_to(self.real, target_is_directory=True)
        self.run = types.SimpleNamespace(root=self.link, home=self.link / "home", work=self.link / "work")
        p = mock.patch.object(mlf.socket, "gethostname", return_value=HOST)
        p.start()
        self.addCleanup(p.stop)
        p = mock.patch.object(mlf.pwd, "getpwuid", return_value=types.SimpleNamespace(pw_name=ACCOUNT))
        p.start()
        self.addCleanup(p.stop)
        self.sc = mlf.Scrub(self.run)

    def test_paths_given_and_real(self):
        for base in (self.link, self.real):
            with self.subTest(base=str(base)):
                s = f"{base}/work/a.txt {base}/home/.claude {base}/fake.log"
                self.assertEqual(self.sc.text(s), "/work/example/a.txt ~/.claude /tmp/run/fake.log")

    def test_bare_folders(self):
        s = f"{self.run.work}\n{self.run.home}\n{self.run.root}\n"
        self.assertEqual(self.sc.text(s), "/work/example\n~\n/tmp/run\n")

    def test_claude_project_folder(self):
        for base in (self.link, self.real):
            with self.subTest(base=str(base)):
                # Claude Code replaces each character that is not a letter
                # or a digit with "-". A temp folder name can hold "_".
                form = re.sub(r"[^A-Za-z0-9]", "-", str(base / "work"))
                s = f"~/.claude/projects/{form}/x.jsonl"
                self.assertEqual(self.sc.text(s), "~/.claude/projects/-work-example/x.jsonl")

    def test_ports(self):
        s = "http://127.0.0.1:43123/v1 http://localhost:8080 http://[::1]:9 http://10.0.0.1:80"
        self.assertEqual(self.sc.text(s),
                         "http://127.0.0.1:<port>/v1 http://localhost:<port> http://[::1]:<port> "
                         "http://10.0.0.1:80")

    def test_account_and_host_in_paths_and_addresses(self):
        cases = {
            "/home/user/x": "/home/dev/x",
            '"cwd": "/home/user"': '"cwd": "/home/dev"',
            "/srv/box7/": "/srv/host/",
            "user@box7": "dev@host",
            "mail to user@example.org": "mail to dev@example.org",
            "at box7": "at box7",
            "/users/x": "/users/x",
            "/userland": "/userland",
            # A path at the end of a line in a screen of many lines.
            "cwd /home/user\nnext line\n": "cwd /home/dev\nnext line\n",
            "cwd /home/user (main)": "cwd /home/dev (main)",
        }
        for s, want in cases.items():
            with self.subTest(s=s):
                self.assertEqual(self.sc.text(s), want)

    def test_role_user_stays(self):
        s = json.dumps({"role": "user", "content": "user said user"})
        self.assertEqual(self.sc.text(s), s)

    def test_uuids_in_order_of_first_use(self):
        a = "0f8fad5b-d9cb-469f-a165-70867728950e"
        b = "7c9e6679-7425-40de-944b-e07fc1f90ae7"
        s = f"{b} {a} {b.upper()} {a.upper()}"
        want = ("00000000-0000-4000-8000-000000000001 00000000-0000-4000-8000-000000000002 "
                "00000000-0000-4000-8000-000000000001 00000000-0000-4000-8000-000000000002")
        self.assertEqual(self.sc.text(s), want)
        # The same Scrub keeps the numbers across calls.
        self.assertEqual(self.sc.text(a.upper()), "00000000-0000-4000-8000-000000000002")
        self.assertEqual(mlf.Scrub(self.run).text(a), "00000000-0000-4000-8000-000000000001")


class RolloutTest(TempCase):
    def setUp(self):
        super().setUp()
        self.run = types.SimpleNamespace(home=self.tmp / "home")
        self.sessions = self.run.home / ".codex" / "sessions" / "2026" / "12" / "16"
        self.sessions.mkdir(parents=True)

    def write(self, name, records):
        (self.sessions / name).write_text("".join(json.dumps(r) + "\n" for r in records) + "\n")

    def test_filter(self):
        def msg(role, text):
            return {"type": "response_item",
                    "payload": {"type": "message", "role": role,
                                "content": [{"type": "input_text", "text": text}]}}

        meta = {"type": "session_meta",
                "payload": {"id": "x", "timestamp": "t", "cwd": "/w", "originator": "o",
                            "cli_version": "1.2.3", "source": "cli", "model_provider": "fake",
                            "instructions": "long", "git": {"branch": "main"}}}
        records = [
            meta,
            msg("developer", "the instructions " + mlf.PROMPT),
            msg("user", "<environment_context>...</environment_context>"),
            msg("user", mlf.PROMPT),
            msg("user", mlf.HOLD),
            {"type": "response_item", "payload": {"type": "function_call", "name": mlf.PROMPT}},
            {"type": "event_msg", "payload": {"type": "error", "message": "429"}},
            {"type": "turn_context", "payload": {"cwd": "/w"}},
            {"type": "compacted", "payload": {}},
            {"type": "other"},
        ]
        self.write("rollout-a.jsonl", records)
        got = mlf.rollout(self.run)
        want_meta = {"type": "session_meta",
                     "payload": {k: v for k, v in meta["payload"].items()
                                 if k not in ("instructions", "git")}}
        self.assertEqual(got, [want_meta, msg("user", mlf.PROMPT), msg("user", mlf.HOLD),
                               records[6], records[7]])

    def test_needs_one_file(self):
        with self.assertRaises(SystemExit) as e:
            mlf.rollout(self.run)
        self.assertIn("0 rollout files", str(e.exception.code))
        self.write("rollout-a.jsonl", [])
        self.write("rollout-b.jsonl", [])
        with self.assertRaises(SystemExit) as e:
            mlf.rollout(self.run)
        self.assertIn("2 rollout files", str(e.exception.code))


class PublishTest(TempCase):
    def test_replaces_the_old_folder(self):
        src = self.tmp / "src"
        (src / "sub").mkdir(parents=True)
        (src / "screen.txt").write_text("new\n")
        (src / "sub" / "a.jsonl").write_text("{}\n")
        out = self.tmp / "OUT" / "claude"
        out.mkdir(parents=True)
        (out / "old.txt").write_text("old\n")
        (out / "screen.txt").write_text("old\n")
        mlf.publish(src, out)
        self.assertEqual(sorted(str(p.relative_to(out)) for p in out.rglob("*")),
                         ["screen.txt", "sub", "sub/a.jsonl"])
        self.assertEqual((out / "screen.txt").read_text(), "new\n")
        self.assertTrue((src / "screen.txt").exists())

    def test_makes_a_new_folder(self):
        src = self.tmp / "src"
        src.mkdir()
        (src / "x").write_text("x")
        out = self.tmp / "OUT" / "agy"
        mlf.publish(src, out)
        self.assertEqual((out / "x").read_text(), "x")


class MainTest(TempCase):
    def setUp(self):
        super().setUp()
        old = signal.getsignal(signal.SIGTERM)
        self.addCleanup(signal.signal, signal.SIGTERM, old)
        # main() must not start an agent: each of these fails the test.
        for name in ("version", "case_claude", "case_codex", "case_agy"):
            p = mock.patch.object(mlf, name, side_effect=AssertionError(f"{name} was called"))
            p.start()
            self.addCleanup(p.stop)

    def test_unknown_case(self):
        for cases in (["nope"], ["claude", "nope"], ["claude-steer"], ["agy-x"], ["codex-x"], ["codex-"]):
            with self.subTest(cases=cases):
                out = self.tmp / "out"
                with self.assertRaises(SystemExit) as e:
                    mlf.main(["make-limit-fixtures.py", str(out), *cases])
                self.assertEqual(e.exception.code, f"unknown case: {cases[-1]}")
                self.assertFalse(out.exists())

    def test_no_arguments(self):
        with self.assertRaises(SystemExit) as e:
            mlf.main(["make-limit-fixtures.py"])
        self.assertEqual(e.exception.code, mlf.__doc__)


if __name__ == "__main__":
    unittest.main(verbosity=2)
