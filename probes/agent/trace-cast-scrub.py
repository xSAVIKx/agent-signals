"""trace-cast-scrub.py: scrub the text of an asciicast v2 file.

Run: python3 -I trace-cast-scrub.py --scrub FILE [--cut-name NAME]...
         [--cut-end NAME]... IN OUT

FILE is tools/scrub.sh. The scrub reads lines of text, not JSON. On the
JSON line of an event, a path rule can take the "\\" of an escape such as
\\" or \\u001b, and the line is then not JSON. So this program gives the
scrub the decoded text of each event, and encodes the result again:

1. The header line (the first line) stays as it is. The kit writes it,
   and it holds only numbers.
1a. A cut path. An agent can draw a long folder as "/\u2026/TAIL", for
   example the cwd in a welcome box. The scrub knows only full paths, so
   TAIL can keep a part of the run folder or of the work root. Each
   "/\u2026/TAIL" whose TAIL holds a --cut-name, or whose last folder is a
   --cut-end, becomes "/work/example/LAST", with LAST the last folder of
   TAIL. The program reads the text of the "o" events as one stream, so
   a cut path that is split over two or more events is found too. The
   new text goes to the event where the cut path starts, and the rest of
   the cut path leaves the next events. A color sequence (ESC [ ... m)
   inside TAIL does not end it. It goes after the new text. A space ends
   TAIL, so a cut path with a space in it is not found.
2. The text of each event is split at each line feed. Each part is one
   line of a temp file. A control character other than a tab or a
   carriage return becomes the mark "(@Cxx@)" (xx is its hex code). The
   scrub ends a path at "(", so a path rule does not take the escape
   sequence after a path.
3. "sh FILE TEMP" runs. The scrub keeps the number of lines.
4. Each line goes back to its event, each mark becomes its character
   again, and each event is written as one JSON line.
5. The leak check. An agent can draw a path in parts, with control
   sequences between the parts: for example "/v", a cursor move, and then
   "ar/lib/x". The scrub sees each part alone and does not find the
   path. A part can also stay on the screen from an earlier frame, so the
   characters of the path are never in one place in the bytes. So the
   program reads the scrubbed cast two times and looks for each root: the
   home folder (SCRUB_HOME, else HOME) and each line of SCRUB_EXTRA.
   a. The joined text of the "o" events, and then of the "i" events,
      with the escape sequences and the zero-width characters removed.
      The body of an OSC, DCS, SOS, PM or APC sequence (a title, a
      link) stays. Each other control character, and the end of such a
      sequence, becomes a line feed, so two lines do not join.
   b. The screen. A small terminal model plays the "o" events and reads
      each changed screen line after each event, and after each resize.
      The sequences of the model:
      - Modelled CSI: CUU A, CUD B, CUF C, CUB D, CNL E, CPL F, CHA G,
        CUP H, CHT I, ED J, EL K, IL L, DL M, DCH P, SU S, SD T, ECH X,
        CBT Z, HPA `, HPR a, REP b, VPA d, VPR e, HVP f, HPB j, VPB k,
        DECSTBM r, SCOSC s, SCORC u, DECSED ? J and DECSEL ? K (as ED
        and EL). Modes: LNM 20; private 7 (auto wrap), 47, 1047, 1049
        (alternate screen), 1048 (saved cursor).
      - Modelled ESC: ESC 7, ESC 8, IND ESC D, NEL ESC E, RI ESC M,
        RIS ESC c. The C0 controls BS, HT, LF, VT, FF and CR.
      - Ignored, because they do not move a cell or the cursor: SGR m,
        DA c, MC i, DSR n, DECLL q, DECREQTPARM x, CPR R, XTWINOPS t
        other than 4 and 8, SD T with more than one number (mouse
        tracking), the sequences with a < = > or ? prefix other than the
        ones above (keyboard modes, queries), the other private modes,
        the reset of a mode other than LNM, the set of mode 2 or 12,
        DECSCUSR " q", DECRQM "$p", DECSCA 0 and 2 '"q', the bell volumes
        " t" and " u", the character sets, ESC = and ESC >, and the
        strings (OSC, DCS, SOS, PM, APC) that draw nothing.
      - Refused: IRM 4 h and each other set of a mode that is not
        listed above; the private modes DECCOLM 3 (set or reset),
        DECOM 6, reverse wrap 45 and 1045, and DECLRMM 69 (set);
        XTWINOPS 4 t and 8 t; DECSCA 1 '"q' (protected cells);
        XTRESTORE ? r; REP b with a count larger than the screen or than
        10000; a cursor restore (and the end of the alternate screen)
        that brings back a deferred wrap; CAN and SUB; each other CSI final byte (for example
        TBC g, CTC W, SIMD ^); each other CSI with intermediate bytes
        (for example SL " @", SR " A", DECIC "'}", DECDC "'~", DECFRA
        "$x", DECCRA "$v", DECSTR "!p"); a CSI with parameters that the
        model cannot read; each other ESC sequence (for example HTS ESC H,
        DECBI ESC 6, DECFI ESC 9, DECALN ESC # 8); a string that draws an
        image or a text (OSC 66, OSC 1337 File, sixel, the kitty
        graphics); and a C1 control character (U+0080 to U+009F).
      A refusal names the sequence (not the text of the cast). The model
      does not know the character sets: a terminal can show a different
      glyph, but it does not move a cell.
   A root counts only when no letter, digit, ".", "_" or "-" comes just
   after it, and no path character comes just before it. A root of 4
   characters or fewer is not checked. A Windows drive root (a drive
   letter and a colon first) matches as in tools/scrub.sh: each letter
   in either case, and each run of slashes and backslashes as one or
   more of them. A root that is a replacement text
   of the scrub (such as /work/example), or a part of one, is not
   checked. A root below a replacement text (/work/example/NAME) is
   checked. When the check finds a root, the program writes no output
   file, names the kind of root and the line of the event (not the
   path), and exits 1. The program also refuses a cast with an open
   escape sequence (CSI or a charset choice) longer than 4096
   characters: the model cannot read it. The
   program does not try to scrub such a path: its parts can be in many
   events and in many screen cells.

The environment goes to the scrub as it is (SCRUB_EXTRA and the others).
A line that is not an event of three items stays as it is. The program
exits 1 when the scrub fails, when the scrub changes the number of lines,
when an output line is not valid JSON, or when the leak check finds a
root. The standard library only.
"""

import argparse
import bisect
import json
import os
import re
import subprocess
import sys
import tempfile
import unicodedata

CUT_RE = re.compile("/\u2026/(?:[^\\s\x1b\"'\u2502]|\x1b\\[[0-9;]*m)*")
SGR_RE = re.compile("\x1b\\[[0-9;]*m")
CTRL_RE = re.compile("[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]")
MARK_RE = re.compile(r"\(@C([0-9a-f]{2})@\)")


def hide(text):
    return CTRL_RE.sub(lambda m: "(@C%02x@)" % ord(m.group(0)), text)


def show(text):
    return MARK_RE.sub(lambda m: chr(int(m.group(1), 16)), text)


def cut_fix(events, names, ends):
    """Rewrite the cut paths in the texts of EVENTS (lists of 3 items) in
    place. The texts are read as one stream (read the header)."""
    names = [n for n in names if n]
    ends = [e for e in ends if e]
    if not events or not (names or ends):
        return
    texts = [ev[2] for ev in events]
    joined = "".join(texts)
    if "\u2026" not in joined:
        return
    bounds = []
    pos = 0
    for t in texts:
        bounds.append((pos, pos + len(t)))
        pos += len(t)
    edits = [[] for _ in texts]
    k = 0
    for m in CUT_RE.finditer(joined):
        tail = m.group(0)[3:]
        plain = SGR_RE.sub("", tail)
        last = plain.rstrip("/").rsplit("/", 1)[-1]
        if not (any(n in plain for n in names) or last in ends):
            continue
        new = "/work/example/" + last + "".join(SGR_RE.findall(tail))
        s, e = m.span()
        while bounds[k][1] <= s:
            k += 1
        first = True
        j = k
        while j < len(bounds) and bounds[j][0] < e:
            a, b = bounds[j]
            if b > a:
                lo, hi = max(s, a) - a, min(e, b) - a
                edits[j].append((lo, hi, new if first else ""))
                first = False
            j += 1
    for ev, ed in zip(events, edits):
        if not ed:
            continue
        t = ev[2]
        for lo, hi, new in reversed(ed):
            t = t[:lo] + new + t[hi:]
        ev[2] = t


# A control sequence: CSI, OSC (to BEL or ST), DCS, SOS, PM and APC (to
# ST), a character set choice (ESC ( B), another ESC with one character,
# or one control character.
SEQ_RE = re.compile(
    "\x1b\\[[0-?]*[ -/]*[@-~]"
    "|\x1b\\][^\x07\x1b]*(?:\x07|\x1b\\\\)?"
    "|\x1b[PX^_][^\x1b]*(?:\x1b\\\\)?"
    "|\x1b[()*+#%][\x20-\x7e]?"
    "|\x1b[\x20-\x7e]?"
    "|[\x00-\x1f\x7f]"
)
NAME_CH = re.compile(r"[A-Za-z0-9._-]")
# The parts of a CSI sequence: a private prefix, the numbers, and the
# intermediate bytes.
CSI_PARTS = re.compile(r"([<=>?]?)([0-9:;]*)([ -/]*)")
# The final bytes that do not change a cell or the cursor: DA, MC, SGR,
# DSR, DECLL, DECREQTPARM, and CPR.
CSI_HARMLESS = "cimnqxR"
# The sequences with intermediate bytes that do not change a cell or the
# cursor: DECSCUSR, DECRQM, DECSCA (0 and 2), and the bell volumes.
CSI_INTER_OK = (" q", "$p", "?$p", "\"q", " t", " u")
# The ESC sequences that do not change a cell or the cursor: the keypad
# modes = and >, ST, the character sets, and UTF-8 on or off. An ESC with
# no character after it is the start of the next sequence.
ESC_HARMLESS = re.compile("\x1b(?:[=>\\\\]|[()*+][0-~]|%[@G])?")
# The second character of an OSC, DCS, SOS, PM or APC sequence.
STRINGS = ("]", "P", "X", "^", "_")
# The strings that draw: OSC 66 (sized text of kitty; opencode 2.6.6 sends one
# with only a space, to ask the terminal, and that one passes), OSC 1337 File,
# MultipartFile and FilePart (an image of iTerm2), DCS q (sixel), and APC G
# (an image of kitty) with an action other than a=q (query) or a=d (delete).
STRING_DRAWS = re.compile(
    "\x1b(?:\\]66;[^;\x07\x1b]*; *[^ \x07\x1b]|\\]1337;(?:File|MultipartFile|FilePart)|P[0-9;]*q|_G(?!(?:[^;\x1b]*,)?a=[qd](?:[,;\x1b]|$)))"
)
# The private modes that the model does not model and that move cells:
# DECOM 6, reverse wrap 45 and 1045, DECLRMM 69. DECCOLM 3 is refused
# when set and when reset.
PRIVATE_REFUSE = (6, 45, 69, 1045)
# The C1 control characters.
C1_RE = re.compile("[\x80-\x9f]")
# A character that can be in a path: a root that comes just after one is
# a part of a longer path, not the root.
PATH_CH = re.compile(r"[A-Za-z0-9._~/\\-]")
# The texts that the scrub puts in place of a path. A root that is one of
# them, or a part of one, is not checked: the scrubbed cast holds these
# texts on purpose (AGENT_SIGNALS_WORK=/work/example in CI). A root below
# one of them (/work/example/NAME) is checked: NAME can be private.
SCRUB_TEXTS = ("/work/example", "/var/folders/<dir>", "/tmp/tmp.XXXXXXXXXX", "<sandbox>")
# Characters with no width: the terminal model and check (a) drop them.
ZERO_WIDTH = re.compile("[\u200b\u200c\u200d\u2060\ufeff\ufe0e\ufe0f]")
# A run of characters that are not zero-width.
NOT_ZERO_WIDTH = re.compile("[^\u200b\u200c\u200d\u2060\ufeff\ufe0e\ufe0f]+")
# A file URL up to its path: file:// and a host name, maybe empty
# (OSC 7 gives file://HOST/PATH).
FILE_URL_END = re.compile(r"file://[A-Za-z0-9.-]*\Z", re.IGNORECASE)
# The C0 control characters other than ESC. Check (a) puts a line feed in
# place of each one, so that two lines do not join into a false root.
C0_RE = re.compile("[\x00-\x1a\x1c-\x1f\x7f]")


def leak_roots():
    """The roots that must not be in a scrubbed cast: (kind, path)."""
    found = [("the home folder", os.environ.get("SCRUB_HOME") or os.environ.get("HOME") or "")]
    for line in os.environ.get("SCRUB_EXTRA", "").split("\n"):
        found.append(("a root of SCRUB_EXTRA", line))
    out = []
    for kind, r in found:
        r = r.rstrip("/\\") if WIN_ROOT.match(r) else r.rstrip("/")
        if any(r in t for t in SCRUB_TEXTS):
            continue
        if len(r) > 4 and all(r != o[1] for o in out):
            out.append((kind, r))
    return out


# A Windows drive root, such as C:\Users\name.
WIN_ROOT = re.compile(r"[A-Za-z]:")
_ROOT_RE = {}


def root_re(r):
    """The pattern of root R. A Windows drive root matches as in
    tools/scrub.sh: each letter in either case, and each run of / and \\
    as one or more of / and \\. Another root matches as it is."""
    if r not in _ROOT_RE:
        if WIN_ROOT.match(r):
            pat = ""
            for part in re.split(r"([/\\]+)", r):
                if not part:
                    continue
                if part[0] in "/\\":
                    pat += r"[/\\]+"
                else:
                    pat += "".join(
                        # Only an ASCII letter, as the scrub under LC_ALL=C:
                        # "ß".upper() is "SS".
                        "[%s%s]" % (c.upper(), c.lower()) if c.isascii() and c.isalpha() else re.escape(c)
                        for c in part
                    )
            _ROOT_RE[r] = re.compile(pat)
        else:
            _ROOT_RE[r] = re.compile(re.escape(r))
    return _ROOT_RE[r]


def find_roots(text, roots):
    """Each (kind, index) of a root in TEXT. A root counts when no path
    character comes just before it (a URL such as file:///ROOT or
    file://HOST/ROOT counts) and no name character comes just after it."""
    for kind, r in roots:
        rx = root_re(r)
        mt = rx.search(text)
        while mt:
            i, j = mt.span()
            # The next search starts one character after this match, so
            # an overlapping match is not skipped.
            mt = rx.search(text, i + 1)
            left = (
                i == 0
                or not PATH_CH.match(text[i - 1])
                or text[max(i - 3, 0):i] == "://"
                or FILE_URL_END.search(text, max(i - 270, 0), i) is not None
            )
            if left and (j >= len(text) or not NAME_CH.match(text[j])):
                yield kind, i


def find_root(text, roots):
    """The (kind, index) of the root that comes first in TEXT, or None."""
    return min(find_roots(text, roots), key=lambda h: h[1], default=None)


CSI_DONE = re.compile("\x1b\\[[0-?]*[ -/]*[@-~]")
CSI_OPEN = re.compile("\x1b\\[[0-?]*[ -/]*\\Z")
# The longest end of an event that the model keeps for the next event.
PENDING_MAX = 4096


def split_pending(text):
    """Split TEXT into (TEXT1, PENDING). PENDING is an escape sequence at
    the end of TEXT that is not complete: the recorder can end an event
    in the middle of a sequence, and the next event has the rest."""
    k = text.rfind("\x1b")
    if k < 0:
        return text, ""
    tail = text[k:]
    if len(tail) == 1:
        return text[:k], tail
    c = tail[1]
    if c == "[":
        open_ = not CSI_DONE.match(tail) and CSI_OPEN.match(tail)
    elif c == "]":
        open_ = "\x07" not in tail
    elif c in "PX^_":
        open_ = True
    elif c in "()*+#%":
        open_ = len(tail) == 2
    else:
        open_ = False
    return (text[:k], tail) if open_ else (text, "")


class Screen:
    """A small terminal model. It keeps the text of each screen line, not
    the colors. A cell holds one character. The second cell of a wide
    character holds "". The column can be one past the last column: the
    next character then goes to the next line (the deferred wrap). An
    escape sequence that an event does not end waits for the next event.
    The alternate screen (47, 1047, 1049) starts clear, and the main
    screen comes back when it ends.

    It is not a full terminal emulator. The module comment lists the
    sequences that it models, ignores and refuses. Its other limits: no
    character sets, no scrollback, tab stops only at each 8 columns, and
    the width of a character from unicodedata only (no emoji sequences).
    A path that wraps over two screen lines is not joined."""

    def __init__(self, cols, rows):
        self.cols = min(max(1, cols), 1000)
        self.rows = min(max(1, rows), 1000)
        self.pending = ""
        # in_string: the second character of an OSC, DCS, SOS, PM or APC
        # sequence that is longer than PENDING_MAX and not ended. The
        # model drops its body up to the terminator. str_esc: the last
        # event of the body ended with the ESC of the terminator.
        self.in_string = ""
        self.str_esc = False
        # overflow: an open CSI sequence or charset choice was longer
        # than PENDING_MAX. The check then refuses the cast.
        self.overflow = False
        # unsupported: the first control sequence that the model does not
        # model and that can move, shift, insert or delete cells. The
        # check then refuses the cast.
        self.unsupported = ""
        self.reset()

    def refuse(self, what):
        """Mark the cast as one that the model cannot read: WHAT names
        the sequence (no text of the cast)."""
        if not self.unsupported:
            self.unsupported = what

    def resize(self, cols, rows):
        """A new size. The text of the screen and of the kept main
        screen stays (cut or padded), and so does an open sequence."""
        cols = min(max(1, cols), 1000)
        rows = min(max(1, rows), 1000)

        def fit(grid):
            g = [(r + [" "] * cols)[:cols] for r in grid[:rows]]
            return g + [[" "] * cols for _ in range(rows - len(g))]

        self.cols, self.rows = cols, rows
        self.grid = fit(self.grid)
        if self.main is not None:
            self.main = (fit(self.main[0]), self.main[1])
        self.top, self.bot = 0, rows - 1
        self.clamp()
        self.dirty = set(range(rows))

    def reset(self):
        """ESC c. An open sequence of the next event stays in pending."""
        self.grid = [[" "] * self.cols for _ in range(self.rows)]
        self.x = self.y = 0
        self.top, self.bot = 0, self.rows - 1
        self.saved = (0, 0, False)
        self.main = None
        # The modes that the model knows: auto wrap (?7), the new line
        # mode (20), and the last printed character for REP.
        self.autowrap = True
        self.lnm = False
        self.last = ""
        self.dirty = set(range(self.rows))

    def clamp(self):
        self.x = min(max(self.x, 0), self.cols - 1)
        self.y = min(max(self.y, 0), self.rows - 1)

    def cursor(self):
        """The cursor for a later restore: (x, y, WRAP). WRAP: the next
        character goes to the next line (the deferred wrap)."""
        return self.x, self.y, self.x >= self.cols

    def restore(self, pos):
        """Put the cursor on POS, a result of cursor(). xterm restores a
        deferred wrap, and tmux puts the cursor on the last column. The
        model cannot know the terminal, so it refuses that case."""
        self.x, self.y, wrap = pos
        if wrap:
            self.refuse("a restored cursor after the last column")
        self.clamp()

    def scroll(self, n, up):
        for _ in range(min(n, self.rows)):
            if up:
                del self.grid[self.top]
                self.grid.insert(self.bot, [" "] * self.cols)
            else:
                del self.grid[self.bot]
                self.grid.insert(self.top, [" "] * self.cols)
        self.dirty.update(range(self.top, self.bot + 1))

    def lf(self):
        if self.y == self.bot:
            self.scroll(1, True)
        elif self.y < self.rows - 1:
            self.y += 1

    def put(self, ch):
        w = 1
        if ch >= "\u0300":
            if unicodedata.combining(ch) or ZERO_WIDTH.match(ch):
                return
            if unicodedata.east_asian_width(ch) in ("W", "F"):
                w = 2
        if self.x + w > self.cols:
            if self.autowrap:
                self.x = 0
                self.lf()
            else:
                # No auto wrap: the character goes on the last cells.
                self.x = max(self.cols - w, 0)
        row = self.grid[self.y]
        self.clear_partners(row, self.x, self.x + w)
        row[self.x] = ch
        self.last = ch
        if w == 2 and self.x + 1 < self.cols:
            row[self.x + 1] = ""
        self.dirty.add(self.y)
        self.x += w

    def clear_partners(self, row, a, b):
        """Blank the other half of a wide character that a write to the
        cells [a, b) splits."""
        if 0 < a < self.cols and row[a] == "":
            row[a - 1] = " "
        if b < self.cols and row[b] == "":
            row[b] = " "

    def erase(self, y, a, b):
        a, b = max(a, 0), min(b, self.cols)
        if a < b:
            self.grid[y][a:b] = [" "] * (b - a)
        self.dirty.add(y)

    def csi(self, params, final):
        what = "CSI " + params + final
        m = CSI_PARTS.fullmatch(params)
        if not m:
            self.refuse(what)
            return
        prefix, body, inter = m.groups()
        if inter:
            if inter + final == '"q' and body.strip("0;") not in ("", "2"):
                # DECSCA 1 protects cells from DECSED and DECSEL. The
                # model does not keep the protection of a cell.
                self.refuse(what)
            elif prefix + inter + final not in CSI_INTER_OK and inter + final not in CSI_INTER_OK:
                self.refuse(what)
            return
        nums = []
        for p in body.split(";"):
            try:
                nums.append(int(p.split(":")[0]) if p else 0)
            except ValueError:
                nums.append(0)
        if prefix == "?" and final in "hl":
            self.private_modes(nums, final == "h", what)
            return
        if prefix == "?" and final in "JK":
            # DECSED and DECSEL: the model erases as ED and EL.
            prefix = ""
        if prefix == "?" and final == "r":
            # XTRESTORE gives a private mode (auto wrap, for example) its
            # saved value. The model does not save the modes.
            self.refuse(what)
            return
        if prefix:
            # Other sequences with < = > ?: keyboard modes, queries.
            return

        def arg(i, d=1):
            v = nums[i] if i < len(nums) else 0
            return min(v, 10000) if v else d

        mode = nums[0] if nums else 0
        if final in "hl":
            for md in nums:
                if md == 20:
                    self.lnm = final == "h"
                elif final == "h" and md not in (2, 12):
                    # 4 is IRM, the insert mode.
                    self.refuse(what)
            return
        if final in CSI_HARMLESS:
            return
        if final == "t":
            # XTWINOPS 4 and 8 change the size of the window.
            if mode in (4, 8):
                self.refuse(what)
            return
        if final == "T" and len(nums) > 1:
            # Mouse highlight tracking, not SD.
            return
        if final == "b":
            if mode > min(self.cols * self.rows, 10000):
                # A longer run scrolls and moves the cursor more than the
                # model writes (arg gives 10000 at most).
                self.refuse(what)
            elif self.last:
                self.write(self.last * arg(0))
            return
        if final in "IZ":
            for _ in range(min(arg(0), self.cols)):
                if final == "I":
                    self.x = min((self.x // 8 + 1) * 8, self.cols - 1)
                else:
                    self.x = max((min(self.x, self.cols - 1) - 1) // 8 * 8, 0)
            return
        if final == "j":
            self.x = min(self.x, self.cols - 1) - arg(0)
        elif final == "k":
            self.y -= arg(0)
        elif final in "Hf":
            self.y, self.x = arg(0) - 1, arg(1) - 1
        elif final == "A":
            self.y -= arg(0)
        elif final in "Be":
            self.y += arg(0)
        elif final in "Ca":
            self.x += arg(0)
        elif final == "D":
            self.x = min(self.x, self.cols - 1) - arg(0)
        elif final in "EF":
            self.y += arg(0) if final == "E" else -arg(0)
            self.x = 0
        elif final in "G`":
            self.x = arg(0) - 1
        elif final == "d":
            self.y = arg(0) - 1
        elif final == "K":
            a, b = {0: (self.x, self.cols), 1: (0, self.x + 1)}.get(mode, (0, self.cols))
            self.erase(self.y, a, b)
            return
        elif final == "J":
            if mode == 0:
                self.erase(self.y, self.x, self.cols)
                ys = range(self.y + 1, self.rows)
            elif mode == 1:
                self.erase(self.y, 0, self.x + 1)
                ys = range(0, self.y)
            elif mode == 2:
                ys = range(self.rows)
            else:
                # 3: the scrollback only. The model has no scrollback.
                return
            for y in ys:
                self.erase(y, 0, self.cols)
            return
        elif final == "X":
            self.erase(self.y, self.x, self.x + arg(0))
            return
        elif final in "@P":
            row = self.grid[self.y]
            x = min(self.x, self.cols - 1)
            n = min(arg(0), self.cols)
            if final == "@":
                row[x:x] = [" "] * n
                del row[self.cols:]
            else:
                del row[x:x + n]
                row.extend([" "] * (self.cols - len(row)))
            self.dirty.add(self.y)
            return
        elif final in "LM":
            if self.top <= self.y <= self.bot:
                top = self.top
                self.top = self.y
                self.scroll(arg(0), final == "M")
                self.top = top
                self.x = 0
        elif final in "ST":
            self.scroll(arg(0), final == "S")
            return
        elif final == "r":
            t, b = arg(0) - 1, arg(1, self.rows) - 1
            if 0 <= t < b < self.rows:
                self.top, self.bot = t, b
            else:
                self.top, self.bot = 0, self.rows - 1
            self.x = self.y = 0
        elif final == "s":
            self.saved = self.cursor()
            return
        elif final == "u":
            self.restore(self.saved)
            return
        else:
            # Each other final byte: TBC g, CTC W, SIMD ^, the ECMA-48
            # sequences that xterm does not know, and the unknown ones.
            self.refuse(what)
            return
        self.clamp()

    def private_modes(self, ms, on, what):
        """CSI ? Pm h (ON) or l."""
        for md in ms:
            if md in (47, 1047, 1049):
                self.alt_screen(on, md == 1049)
            elif md == 7:
                self.autowrap = on
            elif md == 1048:
                if on:
                    self.saved = self.cursor()
                else:
                    self.restore(self.saved)
            elif md == 3 or (on and md in PRIVATE_REFUSE):
                self.refuse(what)

    def alt_screen(self, on, cursor):
        """The alternate screen. The model keeps the main screen and gives
        it back at the end of the alternate screen."""
        if on and self.main is None:
            self.main = ([r[:] for r in self.grid], self.cursor())
            for y in range(self.rows):
                self.erase(y, 0, self.cols)
        elif not on and self.main is not None:
            grid, pos = self.main
            self.main = None
            self.grid = grid
            self.restore(pos if cursor else self.cursor())
            self.dirty.update(range(self.rows))

    def control(self, seq):
        c = seq[0]
        if c != "\x1b":
            if c == "\r":
                self.x = 0
            elif c in "\n\x0b\x0c":
                self.lf()
                if self.lnm:
                    self.x = 0
            elif c == "\b":
                self.x = max(min(self.x, self.cols - 1) - 1, 0)
            elif c == "\t":
                self.x = min((self.x // 8 + 1) * 8, self.cols - 1)
        elif seq.startswith("\x1b["):
            self.csi(seq[2:-1], seq[-1])
        elif seq == "\x1b7":
            self.saved = self.cursor()
        elif seq == "\x1b8":
            self.restore(self.saved)
        elif seq == "\x1bD":
            self.lf()
        elif seq == "\x1bE":
            self.x = 0
            self.lf()
        elif seq == "\x1bM":
            if self.y == self.top:
                self.scroll(1, False)
            else:
                self.y = max(self.y - 1, 0)
        elif seq == "\x1bc":
            self.reset()
        elif seq[1:2] in STRINGS:
            self.string(seq)
        elif not ESC_HARMLESS.fullmatch(seq):
            # HTS H (a tab stop), DECBI 6 and DECFI 9 (they can shift the
            # columns), DECALN # 8 (it fills the screen), the double width
            # lines # 3 to # 6, and each ESC sequence that is not known.
            self.refuse("ESC " + seq[1:])

    def string(self, seq):
        """An OSC, DCS, SOS, PM or APC sequence, or its first part. Most
        show nothing. The ones that draw an image or a text are refused:
        they move the cursor."""
        if STRING_DRAWS.match(seq):
            self.refuse("a string that draws (ESC %s)" % seq[1])

    def write(self, run):
        """Put RUN, a text with no control character. A run of narrow
        characters goes in as slices."""
        if not run:
            return
        if max(run) >= "\u0300" or not self.autowrap:
            for ch in run:
                self.put(ch)
            return
        self.last = run[-1]
        i = 0
        while i < len(run):
            if self.x >= self.cols:
                self.x = 0
                self.lf()
            n = min(len(run) - i, self.cols - self.x)
            row = self.grid[self.y]
            self.clear_partners(row, self.x, self.x + n)
            row[self.x:self.x + n] = list(run[i:i + n])
            self.dirty.add(self.y)
            self.x += n
            i += n

    def feed(self, text):
        if "\x18" in text or "\x1a" in text:
            # CAN and SUB end an open sequence. The model does not.
            self.refuse("CAN or SUB")
        if C1_RE.search(text):
            # A terminal can read U+0080..U+009F as C1 controls (U+009B
            # is CSI, and U+009C ends a string). The model does not.
            self.refuse("a C1 control character")
        if self.in_string:
            # An OSC ends at BEL, and each string ends at the first ESC, as
            # a short one does (SEQ_RE). An ESC that starts no ST starts
            # the next sequence.
            if self.str_esc:
                text = "\x1b" + text
            m = re.search("\x1b" + ("|\x07" if self.in_string == "]" else ""), text)
            self.str_esc = m is not None and m.group(0) == "\x1b" and m.end() == len(text)
            if not m or self.str_esc:
                return
            if m.group(0) == "\x07":
                text = text[m.end():]
            elif text[m.end()] == "\\":
                text = text[m.end() + 1:]
            else:
                text = text[m.start():]
            self.in_string = ""
        text, self.pending = split_pending(self.pending + text)
        if len(self.pending) > PENDING_MAX:
            if self.pending[1:2] in STRINGS:
                self.string(self.pending)
                self.in_string = self.pending[1]
                self.str_esc = False
            else:
                self.overflow = True
            self.pending = ""
        pos = 0
        for m in SEQ_RE.finditer(text):
            self.write(text[pos:m.start()])
            pos = m.end()
            self.control(m.group(0))
        self.write(text[pos:])

    def take_dirty(self):
        ys = sorted(self.dirty)
        self.dirty = set()
        return ["".join(self.grid[y]) for y in ys]


# The kind of a refusal for an open sequence that the model cannot hold.
OVERFLOW = "overflow"
# The start of the kind of a refusal for a sequence that the model does
# not model.
UNSUPPORTED = "unsupported: "


def leak_check(header, rows, roots):
    """ROWS: (line number, event). The kind of a root that the scrubbed
    cast still holds and the line number of its event, or None."""
    if not roots:
        return None
    # a. The text with the control sequences removed. The texts of the
    # events of one kind are joined first, so a sequence that two events
    # split is one sequence. The body of an OSC, DCS, SOS, PM or APC
    # sequence (a title, a link) stays, with a line feed for its end.
    for code in ("o", "i"):
        evs = [(n, ev[2]) for n, ev in rows if ev[1] == code]
        if not evs:
            continue
        raw = "".join(t for _, t in evs)
        starts = []
        total = 0
        for _n, t in evs:
            starts.append(total)
            total += len(t)
        parts = []
        # marks: (offset in the joined text, offset in raw) of each part.
        marks = []
        plen = [0]

        def add(text, at):
            # AT: the offset in raw of the first character of TEXT. Each
            # run with no zero-width character gets its own mark.
            for z in NOT_ZERO_WIDTH.finditer(text):
                marks.append((plen[0], at + z.start()))
                parts.append(z.group(0))
                plen[0] += len(z.group(0))

        pos = 0
        for m in SEQ_RE.finditer(raw):
            add(raw[pos:m.start()], pos)
            q = m.group(0)
            if q[:2] in ("\x1b]", "\x1bP", "\x1bX", "\x1b^", "\x1b_"):
                # The body of an OSC, DCS, SOS, PM or APC sequence stays.
                end = 1 if q.endswith("\x07") and q[1] == "]" else 2 if q.endswith("\x1b\\") else 0
                body = q[2:len(q) - end]
                add(body, m.start() + 2)
                if q[1] != "]" and len(body) > 1:
                    # The first character of a DCS or APC body is often
                    # a command letter (APC G of the kitty graphics). The
                    # body is checked a second time with no first
                    # character, so a root can start just after it. The
                    # first copy finds a root at the start of the body.
                    add("\n", m.start() + 2)
                    add(body[1:], m.start() + 3)
                if end:
                    add("\n", m.end() - end)
            elif C0_RE.match(q):
                add("\n", m.start())
            pos = m.end()
        add(raw[pos:], pos)
        # Each hit maps to its offset in raw. A body can be in the text
        # two times (see add above), so the first hit in the text is not
        # always the first hit in raw.
        mp = [x[0] for x in marks]
        best = None
        for kind, i in find_roots("".join(parts), roots):
            j = bisect.bisect_right(mp, i) - 1
            at = marks[j][1] + i - marks[j][0]
            if best is None or at < best[1]:
                best = (kind, at)
        if best:
            k = bisect.bisect_right(starts, best[1]) - 1
            return best[0], evs[max(k, 0)][0]
    # b. The screen.
    try:
        scr = Screen(int(header.get("width") or 80), int(header.get("height") or 24))
    except (TypeError, ValueError):
        scr = Screen(80, 24)
    for n, ev in rows:
        if ev[1] == "r":
            try:
                c, r = (int(v) for v in ev[2].split("x"))
                scr.resize(c, r)
            except ValueError:
                continue
        elif ev[1] == "o":
            scr.feed(ev[2])
            if scr.overflow:
                return OVERFLOW, n
            if scr.unsupported:
                return UNSUPPORTED + scr.unsupported, n
        else:
            continue
        # The changed lines, after an output event or a resize (a resize
        # cuts the lines).
        for line in scr.take_dirty():
            hit = find_root(line, roots)
            if hit:
                return hit[0], n
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--scrub", required=True)
    ap.add_argument("--cut-name", action="append", default=[])
    ap.add_argument("--cut-end", action="append", default=[])
    ap.add_argument("src")
    ap.add_argument("dst")
    args = ap.parse_args()
    with open(args.src, encoding="utf-8") as f:
        lines = f.read().split("\n")
    if lines and lines[-1] == "":
        lines.pop()
    evs = []
    for i, line in enumerate(lines):
        ev = None
        if i > 0:
            try:
                ev = json.loads(line)
            except ValueError:
                ev = None
        ok = isinstance(ev, list) and len(ev) == 3 and isinstance(ev[2], str)
        evs.append(ev if ok else None)
    cut_fix([ev for ev in evs if ev is not None and ev[1] == "o"], args.cut_name, args.cut_end)
    # parts: for each line, None (keep it) or the event and its part count.
    plan = []
    text = []
    for ev in evs:
        if ev is not None:
            parts = ev[2].split("\n")
            plan.append((ev, len(parts)))
            text.extend(hide(p) for p in parts)
        else:
            plan.append((None, 0))
    # The temp file goes next to OUT, not in a shared temp folder.
    fd, tmp = tempfile.mkstemp(
        prefix=".cast-scrub.", dir=os.path.dirname(os.path.abspath(args.dst))
    )
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="") as f:
            f.write("".join(p + "\n" for p in text))
        res = subprocess.run(
            ["sh", args.scrub, tmp],
            stdout=subprocess.PIPE,
            stderr=sys.stderr,
            check=False,
        )
    finally:
        os.unlink(tmp)
    if res.returncode != 0:
        print("trace-cast-scrub: the scrub failed", file=sys.stderr)
        return 1
    got = res.stdout.decode("utf-8", errors="replace").split("\n")
    if got and got[-1] == "":
        got.pop()
    if len(got) != len(text):
        print(
            "trace-cast-scrub: the scrub changed the line count: %d, want %d"
            % (len(got), len(text)),
            file=sys.stderr,
        )
        return 1
    out = []
    pos = 0
    for line, (ev, n) in zip(lines, plan):
        if ev is None:
            out.append(line)
            continue
        ev[2] = "\n".join(show(p) for p in got[pos : pos + n])
        pos += n
        out.append(json.dumps(ev, ensure_ascii=False))
    for i, line in enumerate(out):
        try:
            json.loads(line)
        except ValueError:
            print("trace-cast-scrub: line %d is not JSON" % (i + 1), file=sys.stderr)
            return 1
    try:
        header = json.loads(lines[0]) if lines else {}
    except ValueError:
        header = {}
    if not isinstance(header, dict):
        header = {}
    rows = [(i + 1, ev) for i, (ev, _n) in enumerate(plan) if ev is not None]
    hit = leak_check(header, rows, leak_roots())
    if hit and hit[0].startswith(UNSUPPORTED):
        print(
            "trace-cast-scrub: the cast has a control sequence that the check"
            " does not model (%s, line %d). No output file."
            % (hit[0][len(UNSUPPORTED):].replace("\x1b", "ESC"), hit[1]),
            file=sys.stderr,
        )
        return 1
    if hit and hit[0] == OVERFLOW:
        print(
            "trace-cast-scrub: an open escape sequence is longer than %d"
            " characters, and the check cannot read it (line %d)."
            " No output file." % (PENDING_MAX, hit[1]),
            file=sys.stderr,
        )
        return 1
    if hit:
        print(
            "trace-cast-scrub: %s is in the cast after the scrub, when the"
            " control sequences are removed or played (first at line %d)."
            " No output file." % hit,
            file=sys.stderr,
        )
        return 1
    with open(args.dst, "w", encoding="utf-8") as f:
        f.write("".join(line + "\n" for line in out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
