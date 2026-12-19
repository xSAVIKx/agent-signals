"""Tests for the parts of scenarios/conpty.py that run on Linux too: the
pyte screen, the screen format, and the helpers. pywinpty runs only on
Windows, so the ConPTY class has no test here.

Run: python -m unittest discover -s scenarios/tests
Needs: pyte (the version that the workflows pin). The tmux test runs only
when tmux is installed.
"""

import os
import shlex
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import conpty  # noqa: E402


def screen_of(text, cols=conpty.COLS, rows=conpty.ROWS):
    t = conpty.Terminal(cols, rows)
    t.feed(text)
    return t.text()


def top(text, cols=conpty.COLS, rows=conpty.ROWS):
    """The screen with the empty lines at the bottom removed."""
    out = screen_of(text, cols, rows)
    lines = out.split("\n")
    assert len(lines) == rows + 1 and lines[-1] == "", "not one line for each row"
    return "\n".join(lines[:-1]).rstrip("\n") + "\n"


# Inputs for the comparison with tmux. Each one is plain VT output, as a
# TUI writes it.
SAMPLES = {
    "plain": "hello\r\nworld   \r\n",
    "clear-and-move": "junk\x1b[2J\x1b[H\x1b[5;10Hx\x1b[1;1Htop",
    "styles": "\x1b[1;31mred\x1b[0m \x1b[38;5;99mviolet\x1b[0m\x1b[7m inv \x1b[m",
    "box": "\u256d" + "\u2500" * 20 + "\u256e\r\n\u2502 > Try \"fix lint\"   \u2502\r\n\u2570" + "\u2500" * 20 + "\u256f\r\n",
    "wide": "\u65e5\u672c\u8a9e | \u2713 ok\r\n\u276f Trust and continue\r\n",
    "wrap": "x" * 130 + "\r\nnext",
    "erase-line": "abcdef\x1b[3G\x1b[K\r\n12345\x1b[2D\x1b[1K",
    "title-and-modes": "\x1b]0;agent title\x07\x1b[?25l\x1b[?2004hready\x1b[?25h",
    "scroll": "".join("line %d\r\n" % i for i in range(60)),
    "alternate-screen": "main 1\r\nmain 2\x1b[?1049h\x1b[H\x1b[2JTrust this folder?\r\n> Yes\x1b[?1049l\r\nafter",
    "alternate-screen-1047": "main\x1b[?1047hdialog\x1b[?1047l back",
    "alternate-screen-modes-in-order": "abc\x1b[?1049;6h\x1b[?1049l!",
    "alternate-screen-47-saves-no-cursor": "abc\x1b[?47h\x1b[Hx\x1b[?1049l!",
    "alternate-screen-cursor-after-last-column": "x" * 120 + "\x1b[?1049h\x1b[?1049l!",
    "alternate-screen-47-cursor-after-last-column": "x" * 120 + "\x1b[?47h\x1b[?47l!",
    "alternate-screen-1047-cursor-after-last-column": "x" * 120 + "\x1b[?1047h\x1b[?1047l!",
    "alternate-screen-second-exit": "abc\x1b[?1049h\x1b[?1049l\x1b[2;5H\x1b[?1049l!",
}


class ScreenFormat(unittest.TestCase):
    def test_plain_lines(self):
        self.assertEqual(top("hello\r\nworld   "), "hello\nworld\n")

    def test_one_line_for_each_row(self):
        self.assertEqual(screen_of(""), "\n" * conpty.ROWS)
        self.assertEqual(screen_of("x", 10, 3), "x\n\n\n")

    def test_bottom_blank_lines_go_inner_ones_stay(self):
        self.assertEqual(top("a\r\n\r\n\r\nb\r\n\r\n"), "a\n\n\nb\n")

    def test_inner_spaces_stay(self):
        self.assertEqual(top("a    b   "), "a    b\n")

    def test_alternate_screen_leaves_no_rows(self):
        # agy 1.5.15 on Windows: the trust question on the alternate screen,
        # then the idle screen on the main screen.
        out = top("\x1b[?1049h\x1b[H\x1b[2JDo you trust this folder?\r\n> Yes\r\n"
                  "\x1b[?1049l? for shortcuts\r\n")
        self.assertEqual(out, "? for shortcuts\n")

    def test_alternate_screen_keeps_the_main_screen(self):
        out = top("one\r\ntwo\x1b[?1049hother\x1b[?1049l!")
        self.assertEqual(out, "one\ntwo!\n")

    def test_reset_leaves_the_alternate_screen(self):
        t = conpty.Terminal()
        t.feed("main\x1b[?1049halt\x1bc")
        self.assertIsNone(t.screen._saved_main)

    def test_cursor_move_and_clear(self):
        self.assertEqual(top("junk\x1b[2J\x1b[3;5Hx"), "\n\n    x\n")

    def test_styles_go(self):
        self.assertEqual(top("\x1b[1;31mred\x1b[0m ok"), "red ok\n")

    def test_wide_characters_take_two_cells(self):
        out = top("\u65e5\u672c|x")
        self.assertEqual(out, "\u65e5\u672c|x\n")
        t = conpty.Terminal()
        t.feed("\u65e5\u672c|")
        self.assertEqual(t.screen.cursor.x, 5)

    def test_wrap_at_120_columns(self):
        self.assertEqual(top("x" * 125), "x" * 120 + "\n" + "xxxxx\n")

    def test_size_is_120_by_40(self):
        lines = screen_of("".join("%d\r\n" % i for i in range(100))).split("\n")
        self.assertEqual(len(lines), conpty.ROWS + 1)
        self.assertEqual(lines[0], "61")
        self.assertEqual(lines[-3], "99")

    def test_broken_sequence_does_not_raise(self):
        t = conpty.Terminal()
        t.feed("\x1b[9999999999999999999;99999999999999999H\x1b[?1049h\x1b[Hok")
        self.assertTrue(t.text().startswith("ok\n"))


class Replies(unittest.TestCase):
    def test_cursor_position_and_attributes(self):
        got = []
        t = conpty.Terminal(reply=got.append)
        t.feed("\x1b[3;4H\x1b[6n\x1b[c\x1b[5n")
        self.assertEqual(got, ["\x1b[3;4R", "\x1b[?6c", "\x1b[0n"])

    def test_private_sequences_keep_the_rest_of_the_chunk(self):
        got = []
        t = conpty.Terminal(20, 3, reply=got.append)
        t.feed("ab\x1b[?6ncd\x1b[?4mef\x1b[>4;2mgh")
        self.assertEqual(t.text(), "abcdefgh\n\n\n")
        self.assertEqual((t.errors, got), (0, []))

    def test_no_reply_callback(self):
        t = conpty.Terminal()
        t.feed("\x1b[6n")
        self.assertEqual(t.text(), "\n" * conpty.ROWS)


class Helpers(unittest.TestCase):
    def test_replace_dir_any_form(self):
        d = r"D:\a\_temp\run.abc"
        text = r"x D:\a\_temp\run.abc\home\.claude d:/a/_temp/RUN.abc/work y"
        self.assertEqual(conpty.replace_dir(text, d), "x <sandbox>\\home\\.claude <sandbox>/work y")

    def test_sandbox_env(self):
        base = {"Path": r"C:\bin", "SYSTEMROOT": r"C:\Windows", "SECRET_TOKEN": "x",
                "USERPROFILE": r"C:\Users\real", "GITHUB_TOKEN": "y"}
        env = conpty.sandbox_env(base, r"D:\t\run.1\home")
        self.assertEqual(env["PATH"], r"C:\bin")
        self.assertEqual(env["SystemRoot"], r"C:\Windows")
        self.assertNotIn("SECRET_TOKEN", env)
        self.assertNotIn("GITHUB_TOKEN", env)
        self.assertEqual(env["USERPROFILE"], r"D:\t\run.1\home")
        self.assertEqual(env["HOME"], r"D:\t\run.1\home")
        self.assertEqual(env["HOMEDRIVE"], "D:")
        self.assertEqual(env["HOMEPATH"], r"\t\run.1\home")
        self.assertEqual(env["APPDATA"], r"D:\t\run.1\home\AppData\Roaming")
        self.assertEqual(env["LOCALAPPDATA"], r"D:\t\run.1\home\AppData\Local")
        self.assertEqual(env["TEMP"], env["TMP"])
        self.assertEqual(env["USERNAME"], "dev")

    def test_descendants_skip_reused_pids(self):
        table = {
            1: (0, 100.0),
            2: (1, 101.0),   # child of 1
            3: (2, 102.0),   # grandchild
            4: (1, 50.0),    # older than 1: its parent pid was reused
            5: (3, 103.0),
        }
        self.assertEqual(conpty.descendants(table, 1), [2, 3, 5])

    def test_diff_entries(self):
        before = {"a": (True, 0, 1), "b": (False, 3, 1), "c": (False, 1, 1)}
        after = {"a": (True, 0, 1), "b": (False, 4, 2), "d": (False, 1, 1)}
        self.assertEqual(conpty.diff_entries(before, after), ["changed b", "gone c", "new d"])

    def test_list_files_and_tree_entries(self):
        d = tempfile.mkdtemp()
        try:
            os.makedirs(os.path.join(d, "home", ".x", "y"))
            with open(os.path.join(d, "home", ".x", "y", "f.json"), "w") as f:
                f.write("{}")
            rows = conpty.list_files(os.path.join(d, "home"), d)
            self.assertEqual(len(rows), 1)
            size, mtime, path = rows[0].split(" ", 2)
            self.assertEqual((size, path), ("2", "<sandbox>/home/.x/y/f.json"))
            self.assertTrue(mtime.isdigit())
            e = conpty.tree_entries([os.path.join(d, "home")], depth=2)
            self.assertEqual(sorted(os.path.relpath(p, d) for p in e),
                             [os.path.join("home", ".x"), os.path.join("home", ".x", "y")])
        finally:
            shutil.rmtree(d)


class ServeArguments(unittest.TestCase):
    def test_parse_serve(self):
        o = conpty.parse_serve(["\\\\.\\pipe\\kit-a", "120", "40", "--cwd", "C:\\w x",
                                "--ready", "r.json", "--", "a.exe", "-x", "b c"])
        self.assertEqual(o["pipe"], "\\\\.\\pipe\\kit-a")
        self.assertEqual((o["cols"], o["rows"]), (120, 40))
        self.assertEqual(o["cwd"], "C:\\w x")
        self.assertEqual(o["ready"], "r.json")
        self.assertEqual(o["argv"], ["a.exe", "-x", "b c"])

    def test_parse_serve_needs_a_command(self):
        with self.assertRaises(ValueError):
            conpty.parse_serve(["p", "120", "40"])
        with self.assertRaises(ValueError):
            conpty.parse_serve(["p", "120", "40", "--"])
        with self.assertRaises(ValueError):
            conpty.parse_serve(["p", "120", "40", "--bad", "--", "a"])

    def test_key_names(self):
        self.assertEqual(conpty.key_text("Enter"), "\r")
        self.assertEqual(conpty.key_text("Escape"), "\x1b")
        self.assertEqual(conpty.key_text("C-c"), "\x03")
        self.assertEqual(conpty.key_text("1"), "1")
        with self.assertRaises(ValueError):
            conpty.key_text("C-m-x")

    def test_key_file(self):
        o = conpty.parse_serve(["p", "120", "40", "--key", "k.txt", "--", "a.exe"])
        self.assertEqual(o["key"], "k.txt")
        d = tempfile.mkdtemp()
        try:
            f = os.path.join(d, "k.txt")
            with open(f, "w") as h:
                h.write("00ff\n")
            self.assertEqual(conpty.read_key(f), b"00ff")
            self.assertIsNone(conpty.read_key(None))
        finally:
            shutil.rmtree(d)

    def test_bad_use_exits_2(self):
        self.assertEqual(conpty.main(["--key"]), 2)
        self.assertEqual(conpty.main(["detach", "p", "1", "2", "--", "a"]), 2)
        self.assertEqual(conpty.main(["serve", "p", "1"]), 2)
        self.assertEqual(conpty.main(["p", "key", "NoSuchKey"]), 2)
        self.assertEqual(conpty.main(["p", "jump"]), 2)


def pid_runs(pid):
    """True when pid runs. On Linux, a zombie does not run."""
    if os.path.isdir("/proc/self"):
        try:
            with open("/proc/%d/stat" % pid, encoding="utf-8", errors="replace") as f:
                stat = f.read()
        except OSError:
            return False
        return stat[stat.rfind(")") + 2:][:1] not in ("Z", "X", "")
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


# On Windows, "tmux" is the shim of psmux (the Chocolatey package installs
# it), not tmux.
@unittest.skipUnless(shutil.which("tmux") and os.name != "nt", "tmux is not installed")
class SameAsTmux(unittest.TestCase):
    """pyte must give the same text as tmux capture-pane -p for the same
    output."""

    def tmux_screen(self, data):
        # Each sample has its own server, on a socket in its own temp
        # folder. With one socket name for all samples, "new-session" of
        # the next sample could reach the server that "kill-server" of the
        # last sample was stopping, and exit 1.
        d = tempfile.mkdtemp()
        sock = os.path.join(d, "sock")
        env = {"PATH": os.environ.get("PATH", ""), "LANG": "C.UTF-8", "TERM": "xterm-256color"}

        def tmux(*args, **kw):
            return subprocess.run(["tmux", "-S", sock] + list(args), env=env, **kw)

        pid = None
        try:
            f = os.path.join(d, "in")
            with open(f, "w", encoding="utf-8", newline="") as fh:
                fh.write(data)
            # The pane signals the channel "done" when cat has written all
            # of the sample. A wait-for that comes later returns at once.
            tmux("-f", "/dev/null", "new-session", "-d", "-s", "t",
                 "-x", str(conpty.COLS), "-y", str(conpty.ROWS),
                 "stty raw -echo; cat %s; tmux wait-for -S done; sleep 30" % shlex.quote(f),
                 check=True)
            pid = int(tmux("display-message", "-p", "-t", "t", "#{pid}",
                           check=True, capture_output=True).stdout)
            tmux("wait-for", "done", check=True, timeout=30)
            # The server reads the pane output on its own. Capture until
            # two captures 0.1 s apart are the same.
            out, last = None, None
            for _ in range(100):
                out = tmux("capture-pane", "-p", "-t", "t", check=True, capture_output=True).stdout
                if out == last:
                    break
                last = out
                time.sleep(0.1)
            return out.decode("utf-8")
        finally:
            tmux("kill-server", capture_output=True)
            # Wait 5 s for the server to end, so that no process stays.
            # A server that still runs gets KILL, and the test fails.
            hung = False
            for _ in range(100):
                if pid is None or not pid_runs(pid):
                    break
                time.sleep(0.05)
            else:
                hung = True
                try:
                    os.kill(pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                for _ in range(100):
                    if not pid_runs(pid):
                        break
                    time.sleep(0.05)
            shutil.rmtree(d)
            if hung:
                self.fail("the tmux server %d did not end in 5 s after kill-server; it got KILL" % pid)

    def test_samples(self):
        for name, data in SAMPLES.items():
            with self.subTest(name):
                self.assertEqual(screen_of(data), self.tmux_screen(data))


if __name__ == "__main__":
    unittest.main()
