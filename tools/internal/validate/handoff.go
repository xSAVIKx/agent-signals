package validate

import (
	"bytes"
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"
	"unicode/utf8"
)

// handoffDir holds the fixtures of the handoff note, format handoff-note/1.
// docs/specs/handoff-and-operator-tools-v1.md, section 2, gives the rules.
const handoffDir = "fixtures/handoff-note/1"

// The caps of section 2.2. A character is one Unicode code point.
const (
	noteMaxBytes    = 32 * 1024
	goalMaxChars    = 500
	summaryMaxChars = 4000
	turnsMax        = 6
	turnMaxChars    = 1000
)

var (
	handoffID     = regexp.MustCompile(`^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$`)
	handoffAgents = map[string]bool{"claude": true, "agy": true, "codex": true}
	handoffTools  = map[string]bool{"aw": true, "tg-bridge": true}
	handoffReason = map[string]bool{"user": true, "limit": true, "auth": true, "error": true}
	// The sections of section 2.3, in their order.
	handoffSections = []string{"Goal", "Summary from the source agent", "Recent turns", "Rules for the target session"}
	handoffFields   = []string{"format", "handoff_id", "created", "tool", "from_agent", "from_session", "to_agent", "reason"}
)

// noteProblems returns each rule of handoff-note/1 that the note breaks.
// An empty result means that a reader accepts the note.
func noteProblems(data []byte) []string {
	var out []string
	if len(data) > noteMaxBytes {
		out = append(out, "the note has more than 32 KiB")
	}
	if !utf8.Valid(data) {
		return append(out, "the note is not valid UTF-8")
	}
	text := string(data)
	if !strings.HasPrefix(text, "---\n") {
		return append(out, "the note does not start with a front matter block")
	}
	end := strings.Index(text[4:], "\n---\n")
	if end < 0 {
		return append(out, "the front matter block has no end")
	}
	out = append(out, frontMatterProblems(text[4:4+end+1])...)
	return append(out, bodyProblems(text[4+end+5:])...)
}

func frontMatterProblems(block string) []string {
	var out []string
	got := map[string]string{}
	var order []string
	for _, line := range strings.Split(strings.TrimSuffix(block, "\n"), "\n") {
		k, v, ok := strings.Cut(line, ": ")
		if !ok {
			out = append(out, "a front matter line is not 'key: value': "+line)
			continue
		}
		if _, dup := got[k]; dup {
			out = append(out, "the front matter field "+k+" is there two times")
		}
		got[k] = v
		order = append(order, k)
	}
	if strings.Join(order, ",") != strings.Join(handoffFields, ",") {
		out = append(out, "the front matter fields are not "+strings.Join(handoffFields, ", ")+", in this order")
	}
	if got["format"] != "handoff-note/1" {
		out = append(out, "format is not handoff-note/1")
	}
	if !handoffID.MatchString(got["handoff_id"]) {
		out = append(out, "handoff_id is not a lowercase UUID")
	}
	if t, err := time.Parse(time.RFC3339, got["created"]); err != nil || !strings.HasSuffix(got["created"], "Z") || t.IsZero() {
		out = append(out, "created is not an RFC 3339 time in UTC")
	}
	if !handoffTools[got["tool"]] {
		out = append(out, "tool is not aw or tg-bridge")
	}
	if !handoffAgents[got["from_agent"]] || !handoffAgents[got["to_agent"]] {
		out = append(out, "from_agent and to_agent must be claude, agy or codex")
	} else if got["from_agent"] == got["to_agent"] {
		out = append(out, "from_agent and to_agent are the same agent")
	}
	if got["from_session"] == "" {
		out = append(out, "from_session is empty")
	}
	if !handoffReason[got["reason"]] {
		out = append(out, "reason is not user, limit, auth or error")
	}
	return out
}

func bodyProblems(body string) []string {
	var out []string
	sections := map[string]string{}
	var order []string
	cur := ""
	for _, line := range strings.SplitAfter(body, "\n") {
		if strings.HasPrefix(line, "# ") {
			cur = strings.TrimSpace(line[2:])
			if _, dup := sections[cur]; dup {
				out = append(out, "the section "+cur+" is there two times")
			}
			sections[cur] = ""
			order = append(order, cur)
			continue
		}
		if cur == "" {
			if strings.TrimSpace(line) != "" {
				out = append(out, "text before the first section")
			}
			continue
		}
		sections[cur] += line
	}
	next := 0
	for _, name := range order {
		i := indexOf(handoffSections, name)
		if i < 0 {
			out = append(out, "unknown section: "+name)
			continue
		}
		if i < next {
			out = append(out, "the section "+name+" is out of order")
		}
		next = i + 1
	}
	for _, need := range []string{"Goal", "Rules for the target session"} {
		if _, ok := sections[need]; !ok {
			out = append(out, "no section "+need)
		}
	}
	goal := strings.TrimSpace(sections["Goal"])
	if n := utf8.RuneCountInString(goal); n == 0 || n > goalMaxChars {
		out = append(out, "the goal must have 1 to 500 characters")
	}
	if utf8.RuneCountInString(strings.TrimSpace(sections["Summary from the source agent"])) > summaryMaxChars {
		out = append(out, "the summary has more than 4,000 characters")
	}
	if turns, ok := sections["Recent turns"]; ok {
		out = append(out, turnProblems(turns)...)
	}
	return out
}

func turnProblems(text string) []string {
	var out []string
	var turns []string
	for _, line := range strings.SplitAfter(text, "\n") {
		if strings.HasPrefix(line, "## ") {
			who := strings.TrimSpace(line[3:])
			if who != "Operator" && !handoffAgents[who] {
				out = append(out, "a turn is not from Operator, claude, agy or codex: "+who)
			}
			turns = append(turns, "")
			continue
		}
		if len(turns) == 0 {
			if strings.TrimSpace(line) != "" {
				out = append(out, "text before the first turn")
			}
			continue
		}
		turns[len(turns)-1] += line
	}
	if len(turns) > turnsMax {
		out = append(out, "more than 6 recent turns")
	}
	for _, t := range turns {
		if utf8.RuneCountInString(strings.TrimSpace(t)) > turnMaxChars {
			out = append(out, "a turn has more than 1,000 characters")
		}
	}
	return out
}

func indexOf(list []string, s string) int {
	for i, v := range list {
		if v == s {
			return i
		}
	}
	return -1
}

type handoffCase struct {
	Name   string `json:"name"`
	File   string `json:"file"`
	Make   string `json:"make"`
	Expect string `json:"expect"`
	Why    string `json:"why"`
}

// checkHandoffFixtures checks that each fixture note in cases.json gives
// its expected result. It does nothing when the folder does not exist.
func checkHandoffFixtures(root string, add addFunc) {
	dir := filepath.Join(root, filepath.FromSlash(handoffDir))
	if _, err := os.Stat(dir); errors.Is(err, os.ErrNotExist) {
		return
	}
	casesPath := handoffDir + "/cases.json"
	data, err := os.ReadFile(filepath.Join(dir, "cases.json"))
	if err != nil {
		add(casesPath, "%v", err)
		return
	}
	dec := json.NewDecoder(bytes.NewReader(data))
	dec.DisallowUnknownFields()
	var doc struct {
		Format string        `json:"format"`
		Spec   string        `json:"spec"`
		Cases  []handoffCase `json:"cases"`
	}
	if err := dec.Decode(&doc); err != nil {
		add(casesPath, "%s", oneLine(err))
		return
	}
	if doc.Format != "handoff-note/1" {
		add(casesPath, "format is not handoff-note/1")
	}
	if _, err := os.Stat(filepath.Join(root, filepath.FromSlash(doc.Spec))); err != nil {
		add(casesPath, "spec %q does not exist", doc.Spec)
	}
	names := map[string]bool{}
	for _, c := range doc.Cases {
		if c.Name == "" || names[c.Name] {
			add(casesPath, "case name %q is empty or not unique", c.Name)
		}
		names[c.Name] = true
		if c.Expect != "accept" && c.Expect != "refuse" {
			add(casesPath, "case %s: expect is not accept or refuse", c.Name)
		}
		if (c.File == "") == (c.Make == "") {
			add(casesPath, "case %s: give file or make, not both", c.Name)
			continue
		}
		if c.Make != "" {
			script := strings.Fields(c.Make)
			if len(script) < 2 || script[0] != "sh" {
				add(casesPath, "case %s: make does not start with sh SCRIPT", c.Name)
			} else if _, err := os.Stat(filepath.Join(dir, script[1])); err != nil {
				add(casesPath, "case %s: no script %s", c.Name, script[1])
			}
			continue
		}
		path := handoffDir + "/" + c.File
		note, err := os.ReadFile(filepath.Join(dir, filepath.FromSlash(c.File)))
		if err != nil {
			add(path, "%v", err)
			continue
		}
		checkPrivate(path, note, add)
		got := noteProblems(note)
		switch {
		case c.Expect == "accept" && len(got) > 0:
			add(path, "case %s: a reader must accept the note, but it breaks: %s", c.Name, strings.Join(got, "; "))
		case c.Expect == "refuse" && len(got) == 0:
			add(path, "case %s: a reader must refuse the note, but it breaks no rule", c.Name)
		}
	}
}
