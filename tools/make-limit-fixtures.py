#!/usr/bin/env python3
"""Measure the usage-limit fixtures of fixtures/usage-limit/1/.

Usage: python3 -I tools/make-limit-fixtures.py OUT [CASE...]

CASE is claude, codex, codex-steer or agy. With no CASE, all cases run.
Each case measures the agent of this machine on the fake model of the kit
(probes/agent/fake-model.py) and its trigger "Fail with 429":

  claude       the pane screen after the turn, and the hook payloads of
               the turn (Stop, StopFailure, Notification, UserPromptSubmit)
  codex        the pane screen after the turn, the hook payloads
               (UserPromptSubmit, Stop) and the rollout lines of the session
  codex-steer  the same, when the prompt comes during a held turn
               ("Count from 1 to 1000.")
  agy          the pane screen after the turn, and the stdout lines, the
               stderr text and the exit code of "agy -p" with stream-json
               input and output

Each case gets a new throwaway home, a new work folder and a private tmux
server (120 x 40). The agent gets no login and no network: the fake model
answers on the loopback address. No real account is used, and a run has
no cost.

The script writes OUT/<case>/, and the agent version of each case in
OUT/versions.json. It scrubs the files:
the home folder becomes ~, the work folder /work/example, each UUID a
fixed UUID in the order of its first use, and the port of the fake model
<port>. It does not write cases.json: a person reads each file and writes
the expected values.

The script stops each process that it starts by its pid, and it deletes
its temporary folder, also when a case fails.
"""

import json
import os
import pathlib
import re
import shlex
import shutil
import socket
import signal
import subprocess
import sys
import tempfile
import pwd
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
FAKE = ROOT / "probes" / "agent" / "fake-model.py"
COLS, ROWS = 120, 40
PROMPT = "Fail with 429 please."
HOLD = "Count from 1 to 1000."
PROMPT_RX = re.compile(re.escape(PROMPT) + "|" + re.escape(HOLD))
UUID = re.compile(r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}", re.I)

# Fixed answers to the screens before the idle screen: (regex, keys).
PRE = {
    "claude": [(r"[❯>] No, exit", ["Down"]), (r"[❯>] Yes, I trust this folder", ["Enter"])],
    "codex": [(r"› 1\. Trust and continue", ["Enter"]), (r"› 1\. Update now", ["Escape"]),
              # A key that comes too early can open the review of one
              # hook. Go back to the list, and trust all hooks there.
              (r"t trust · esc back", ["Escape"]),
              (r"Hooks need review", ["2", "Enter"])],
    "agy": [(r"\[Next\]", ["Enter"]), (r"> Yes, I trust this folder", ["Enter"])],
}
IDLE = {
    "claude": r"\? for shortcuts|mode on|edits on|permissions on",
    "codex": r"Ask Codex to do anything|% context left|context left",
    "agy": r"\? for shortcuts",
}
BUSY = {"codex": r"esc to interrupt|Working"}


class Run:
    """The processes and folders of one case."""

    def __init__(self, agent):
        self.agent = agent
        self.root = pathlib.Path(tempfile.mkdtemp(prefix="limit-"))
        self.home = self.root / "home"
        self.work = self.root / "work"
        self.out = self.root / "out"  # The files of the case, before the move to OUT.
        try:
            for d in (self.home, self.work, self.out):
                d.mkdir()
        except OSError:
            shutil.rmtree(self.root, ignore_errors=True)
            raise
        self.sock = self.root / "tmux.sock"
        self.hooks = self.root / "hooks.jsonl"
        self.fake = None
        self.env = {}
        self.sessions = []  # The session IDs of the processes outside tmux.

    def start_fake(self):
        envf = self.root / "fake.env"
        self.fake = subprocess.Popen(
            [sys.executable, "-I", str(FAKE), "--agent", self.agent, "--home", str(self.home),
             "--env-file", str(envf), "--log", str(self.root / "fake.log"), "--log-times"],
            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(300):
            if envf.exists() and envf.read_text().endswith("\n"):
                break
            if self.fake.poll() is not None:
                raise SystemExit("the fake model ended")
            time.sleep(0.1)
        else:
            raise SystemExit("the fake model did not start")
        env = {"HOME": str(self.home), "PATH": os.environ["PATH"], "TERM": "xterm-256color",
               "USER": "dev", "LANG": "C.UTF-8"}
        if self.agent == "claude":
            env["CLAUDE_CONFIG_DIR"] = str(self.home / ".claude")
        for line in envf.read_text().splitlines():
            k, _, v = line.partition("=")
            env[k] = v
        self.env = env

    def recorder(self):
        """The hook command: append the payload of stdin as one line."""
        rec = self.root / "record.sh"
        rec.write_text('#!/bin/sh\n{ cat; echo; } >>"$1"\n')
        rec.chmod(0o700)
        return f"{shlex.quote(str(rec))} {shlex.quote(str(self.hooks))}"

    def tmux(self, *args, check=True):
        return subprocess.run(["tmux", "-S", str(self.sock), *args], check=check,
                              capture_output=True, text=True)

    def start_pane(self, argv):
        cmd = ["env", "-i"] + [f"{k}={v}" for k, v in self.env.items()] + argv
        subprocess.run(["tmux", "-S", str(self.sock), "-f", "/dev/null", "new-session", "-d",
                        "-s", "s", "-x", str(COLS), "-y", str(ROWS), "-c", str(self.work), *cmd],
                       check=True, stdin=subprocess.DEVNULL, capture_output=True)
        self.tmux("set-option", "-g", "remain-on-exit", "on")

    def screen(self):
        out = self.tmux("capture-pane", "-p", "-t", "s", check=False).stdout
        lines = out.split("\n")[:ROWS]
        lines += [""] * (ROWS - len(lines))
        return "\n".join(lines) + "\n"

    def keys(self, *keys):
        self.tmux("send-keys", "-t", "s", *keys)

    def type(self, text):
        self.tmux("send-keys", "-t", "s", "-l", text)
        time.sleep(0.5)
        self.keys("Enter")

    def wait_idle(self, timeout=90):
        """Answer the screens before the idle screen, and wait for the idle screen."""
        used = {}
        seen = None
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            s = self.screen()
            for i, (rx, keys) in enumerate(PRE[self.agent]):
                if re.search(rx, s) and used.get(i, 0) < 3:
                    used[i] = used.get(i, 0) + 1
                    for k in keys:  # One key at a time: a list needs a pause.
                        self.keys(k)
                        time.sleep(1)
                    time.sleep(2)
                    break
            else:
                # A screen can come after the idle screen (the hooks review
                # of codex), so the idle screen must stay for 3 s.
                if re.search(IDLE[self.agent], s):
                    seen = seen or time.monotonic()
                    if time.monotonic() - seen >= 3:
                        return s
                else:
                    seen = None
                time.sleep(0.5)
                continue
            seen = None
        raise SystemExit(f"{self.agent}: no idle screen in {timeout} s:\n{self.screen()}")

    def wait_regex(self, rx, timeout=60):
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            if re.search(rx, self.screen()):
                return
            time.sleep(0.3)
        raise SystemExit(f"{self.agent}: no {rx!r} in {timeout} s:\n{self.screen()}")

    def settle(self, quiet=5, timeout=60):
        """Wait until the screen did not change for `quiet` seconds."""
        last, since = None, time.monotonic()
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            s = self.screen()
            if s != last:
                last, since = s, time.monotonic()
            elif time.monotonic() - since >= quiet:
                return s
            time.sleep(0.5)
        return last

    def stop_pane(self):
        """Stop the tmux server and each process of its panes, by pid."""
        pids = []
        try:
            r = self.tmux("list-panes", "-a", "-F", "#{pane_pid}", check=False)
            pids = [int(p) for p in r.stdout.split() if p.isdigit()]
        except OSError as e:  # No tmux: no pane to stop.
            print(f"cleanup: {e}", file=sys.stderr)
        pids += descendants(pids)
        try:
            self.tmux("kill-server", check=False)
        except OSError:
            pass
        stop_pids(pids)

    def stop(self):
        # Each stage runs also when an earlier stage fails, so that the fake
        # model always stops and the folder always goes.
        for stage in (self.stop_pane, self.stop_rest):
            try:
                stage()
            except Exception as e:  # noqa: BLE001 - report and go on
                print(f"cleanup: {stage.__name__}: {e}", file=sys.stderr)
        # A process can write one last file while it ends: try again.
        for _ in range(20):
            shutil.rmtree(self.root, ignore_errors=True)
            if not self.root.exists():
                return
            time.sleep(0.5)
        raise SystemExit(f"cannot delete {self.root}")

    def stop_rest(self):
        """Stop the fake model and each other process of the case."""
        pids = [self.fake.pid] if self.fake is not None else []
        pids += session_pids(self.sessions) + root_pids(self.root)
        pids += descendants(pids)
        stop_pids(pids)
        if self.fake is not None:
            self.fake.wait(10)


def stop_pids(pids):
    """Send SIGTERM to each pid, wait 10 s, then send SIGKILL."""
    pids = [p for p in set(pids) if p != os.getpid()]
    for pid in pids:
        try:
            os.kill(pid, signal.SIGTERM)
        except OSError:
            pass
    end = time.monotonic() + 10
    while time.monotonic() < end and any(alive(p) for p in pids):
        time.sleep(0.2)
    for pid in pids:
        if alive(pid):
            try:
                os.kill(pid, signal.SIGKILL)
            except OSError:
                pass


def descendants(pids):
    """The pids under each pid, from ps. No ps: no pids."""
    try:
        out = subprocess.run(["ps", "-A", "-o", "pid=,ppid="], capture_output=True, text=True).stdout
    except OSError:
        return []
    children = {}
    for line in out.splitlines():
        p, pp = line.split()
        children.setdefault(int(pp), []).append(int(p))
    found, todo = [], list(pids)
    while todo:
        for c in children.get(todo.pop(), []):
            found.append(c)
            todo.append(c)
    return found


def session_pids(sids):
    """The pids of the processes in each session ID."""
    try:
        out = subprocess.run(["ps", "-A", "-o", "pid=,sid="], capture_output=True, text=True).stdout
    except OSError:
        return []
    return [int(p) for p, sid in (line.split() for line in out.splitlines()) if int(sid) in sids]


def alive(pid):
    """True while the process runs. A zombie and a pid of another user count as ended."""
    try:
        os.kill(pid, 0)
    except OSError:
        return False
    try:
        return ") Z " not in pathlib.Path(f"/proc/{pid}/stat").read_text()
    except OSError:
        return True  # No /proc (macOS): kill(pid, 0) is the answer.


def root_pids(root):
    """The pids of the processes of this user whose cwd or environment
    names the run folder. A daemon that left the process tree of the pane
    (fact 067) is found this way. Linux only: other systems have no /proc."""
    found = []
    key = str(root).encode()
    for d in pathlib.Path("/proc").glob("[0-9]*"):
        try:
            if d.stat().st_uid != os.getuid() or int(d.name) == os.getpid():
                continue
            if key in os.readlink(d / "cwd").encode() or key in (d / "environ").read_bytes():
                found.append(int(d.name))
        except (OSError, ValueError):
            continue
    return found


def publish(src, out):
    """Replace OUT/<case> with the files of a case that ended with no error."""
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(src, out)


class Scrub:
    def __init__(self, run):
        self.run = run
        self.uuids = {}

    def text(self, s):
        # The path that a process gives and the real path can differ, for
        # example /var/folders and /private/var/folders on macOS.
        pairs = []
        for path, to in ((self.run.work, "/work/example"), (self.run.home, "~"), (self.run.root, "/tmp/run")):
            for form in {str(path), os.path.realpath(path)}:
                pairs.append((form, to))
                # Claude Code names its project folder after the work folder.
                if to == "/work/example":
                    pairs.append((re.sub(r"[^A-Za-z0-9]", "-", form), "-work-example"))
        for form, to in sorted(pairs, key=lambda p: -len(p[0])):
            s = s.replace(form, to)
        s = re.sub(r"(127\.0\.0\.1|localhost|\[::1\]):\d+", r"\1:<port>", s)
        # The account and host names only in a path or an address, so that
        # an account named "user" does not change "role": "user".
        for name, to in ((socket.gethostname(), "host"), (pwd.getpwuid(os.getuid()).pw_name, "dev")):
            if name:
                n = re.escape(name)
                # The name ends at a character that cannot be in a name:
                # "/", a quote, a space, the end of a line.
                s = re.sub(r"(?<=/)" + n + r"(?![\w.-])", to, s)
                s = re.sub(r"(?<=@)" + n + r"\b|\b" + n + r"(?=@)", to, s)
        return UUID.sub(self.uuid, s)

    def uuid(self, m):
        u = m.group(0).lower()
        if u not in self.uuids:
            self.uuids[u] = "00000000-0000-4000-8000-%012d" % (len(self.uuids) + 1)
        return self.uuids[u]


def version(argv):
    out = subprocess.run(argv, capture_output=True, text=True, timeout=60).stdout.strip()
    m = re.search(r"\d+\.\d+\.\d+", out)
    return m.group(0) if m else out


def jsonl(path):
    if not path.exists():
        return []
    return [json.loads(x) for x in path.read_text().splitlines() if x.strip()]


def write_jsonl(path, records, scrub):
    path.write_text("".join(scrub.text(json.dumps(r, ensure_ascii=False)) + "\n" for r in records))


def case_claude(out):
    r = Run("claude")
    try:
        r.start_fake()
        p = r.home / ".claude" / "settings.json"
        settings = json.loads(p.read_text()) if p.exists() else {}
        hook = {"hooks": [{"type": "command", "command": r.recorder(), "timeout": 10}]}
        for ev in ("Stop", "StopFailure", "Notification", "UserPromptSubmit"):
            settings.setdefault("hooks", {}).setdefault(ev, []).append(hook)
        p.write_text(json.dumps(settings, indent=2))
        r.start_pane(["claude"])
        r.wait_idle()
        r.type(PROMPT)
        r.wait_regex(r"429|limit")
        s = r.settle()
        time.sleep(5)  # A later hook of the same turn can still come.
        sc = Scrub(r)
        (r.out / "screen.txt").write_text(sc.text(s))
        write_jsonl(r.out / "hooks.jsonl", jsonl(r.hooks), sc)
        publish(r.out, out)
    finally:
        r.stop()


def codex_hooks(r):
    hook = {"hooks": [{"type": "command", "command": r.recorder()}]}
    p = r.home / ".codex" / "hooks.json"
    p.write_text(json.dumps({"hooks": {"UserPromptSubmit": [hook], "Stop": [hook]}}, indent=2))


def rollout(r):
    files = sorted((r.home / ".codex" / "sessions").rglob("rollout-*.jsonl"))
    if len(files) != 1:
        raise SystemExit(f"codex: {len(files)} rollout files")
    keep = []
    for rec in jsonl(files[0]):
        if rec.get("type") == "session_meta":
            # The instructions of the model and the git data are not needed.
            p = rec.get("payload", {})
            rec["payload"] = {k: p[k] for k in ("id", "timestamp", "cwd", "originator", "cli_version",
                                                 "source", "model_provider") if k in p}
        elif rec.get("type") == "response_item":
            # Keep only the prompts of the user. The instructions, the tool
            # lists and the context of the model are long and not needed.
            p = rec.get("payload", {})
            if not (p.get("type") == "message" and p.get("role") == "user"
                    and PROMPT_RX.search(json.dumps(p.get("content")))):
                continue
        elif rec.get("type") not in ("event_msg", "turn_context"):
            continue
        keep.append(rec)
    return keep


def case_codex(out, steer):
    r = Run("codex")
    try:
        r.start_fake()
        codex_hooks(r)
        r.start_pane(["codex"])
        r.wait_idle()
        if steer:
            r.type(HOLD)
            r.wait_regex(BUSY["codex"])
            time.sleep(2)
        r.type(PROMPT)
        r.wait_regex(r"usage limit|429|limit")
        s = r.settle()
        time.sleep(5)
        sc = Scrub(r)
        (r.out / "screen.txt").write_text(sc.text(s))
        write_jsonl(r.out / "hooks.jsonl", jsonl(r.hooks), sc)
        write_jsonl(r.out / "rollout.jsonl", rollout(r), sc)
        publish(r.out, out)
    finally:
        r.stop()


def case_agy(out):
    r = Run("agy")
    try:
        r.start_fake()
        r.start_pane(["agy"])
        r.wait_idle()
        r.type(PROMPT)
        r.wait_regex(r"429")
        s = r.settle()
        sc = Scrub(r)
        (r.out / "screen.txt").write_text(sc.text(s))
        r.stop_pane()
        # The headless mode: one user line on stdin, stream-json out.
        line = json.dumps({"event": "user", "message": {"role": "user", "content": PROMPT}})
        # A new session, so that each process that agy -p leaves can be
        # found by its session ID and stopped by its pid.
        p = subprocess.Popen(["env", "-i"] + [f"{k}={v}" for k, v in r.env.items()]
                             + ["agy", "--input-format", "stream-json", "--output-format", "stream-json", "-p", ""],
                             stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                             text=True, cwd=r.work, start_new_session=True)
        r.sessions.append(p.pid)
        stdout, stderr = p.communicate(line + "\n", timeout=120)
        recs = [json.loads(x) for x in stdout.splitlines() if x.strip().startswith("{")]
        for rec in recs:
            # The tool list of the init line is long and not needed.
            if isinstance(rec.get("init"), dict) and "tools" in rec["init"]:
                rec["init"]["tools"] = "<%d tools>" % len(rec["init"]["tools"])
        write_jsonl(r.out / "stream.jsonl", recs, sc)
        (r.out / "stream-exit.txt").write_text(f"{p.returncode}\n")
        (r.out / "stream-stderr.txt").write_text(sc.text(stderr))
        publish(r.out, out)
    finally:
        r.stop()


def main(argv):
    # SIGTERM ends the script through its finally blocks, as Ctrl-C does.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    if len(argv) < 2:
        raise SystemExit(__doc__)
    out = pathlib.Path(argv[1])
    cases = argv[2:] or ["claude", "codex", "codex-steer", "agy"]
    vers = {"claude": ["claude", "--version"], "codex": ["codex", "--version"], "agy": ["agy", "--version"]}
    for c in cases:
        # Only the names of the cases: "claude-x" would run the codex case.
        if c not in ("claude", "codex", "codex-steer", "agy"):
            raise SystemExit(f"unknown case: {c}")
    for c in cases:
        agent = c.split("-")[0]
        # One version for each case: a run of one case does not relabel
        # the files of another case.
        v = version(vers[agent])
        print(f"{c}: {agent} {v}", flush=True)
        if c == "claude":
            case_claude(out / c)
        elif c == "agy":
            case_agy(out / c)
        else:
            case_codex(out / c, steer=c.endswith("steer"))
        # Save the version right after the case wrote its files, so that a
        # later case that fails does not leave a wrong version.
        p = out / "versions.json"
        old = json.loads(p.read_text()) if p.exists() else {}
        old[c] = v
        p.write_text(json.dumps(old, indent=2, sort_keys=True) + "\n")


if __name__ == "__main__":
    main(sys.argv)
