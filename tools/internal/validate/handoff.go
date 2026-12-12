package validate

import (
	"bytes"
	"encoding/json"
	"errors"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"
	"unicode/utf8"

	"go.yaml.in/yaml/v3"
)

// handoffDir holds the fixtures of the handoff note, format handoff-note/1.
// docs/specs/handoff-and-operator-tools-v1.md, section 2, gives the rules.
const handoffDir = "fixtures/handoff-note/1"

// The caps of section 2.2. A character is one Unicode code point, as in
// fixtures/handoff-note/1/README.md.
const (
	noteMaxBytes    = 32 * 1024
	goalMaxChars    = 500
	summaryMaxChars = 4000
	turnsMax        = 6
	turnMaxChars    = 1000
)

var (
	// utcTime is the RFC 3339 syntax with a UTC offset. time.Parse alone
	// also accepts a one-digit hour.
	utcTime       = regexp.MustCompile(`^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?(Z|\+00:00)$`)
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
	// Decode into strings, so that an unquoted time stays as it was written.
	got := map[string]string{}
	if err := yaml.Unmarshal([]byte(block), &got); err != nil {
		return []string{"the front matter is not a YAML map of strings: " + oneLine(err)}
	}
	for _, k := range handoffFields {
		if _, ok := got[k]; !ok {
			out = append(out, "the front matter has no field "+k)
		}
	}
	if got["format"] != "handoff-note/1" {
		out = append(out, "format is not handoff-note/1")
	}
	if !handoffID.MatchString(got["handoff_id"]) {
		out = append(out, "handoff_id is not a lowercase UUID")
	}
	if _, err := time.Parse(time.RFC3339, got["created"]); err != nil || !utcTime.MatchString(got["created"]) {
		out = append(out, "created is not an RFC 3339 time in UTC")
	}
	if !handoffTools[got["tool"]] {
		out = append(out, "tool is not aw or tg-bridge")
	}
	if !handoffAgents[got["from_agent"]] || !handoffAgents[got["to_agent"]] {
		out = append(out, "from_agent and to_agent must be claude, agy or codex")
	}
	if got["from_session"] == "" {
		out = append(out, "from_session is empty")
	}
	if !handoffReason[got["reason"]] {
		out = append(out, "reason is not user, limit, auth or error")
	}
	return out
}

// splitHeadings splits text at each line that starts with prefix, outside
// a fenced code block. It returns the text before the first heading, and the
// name and the text of each heading.
func splitHeadings(text, prefix string) (before string, names, parts []string) {
	open := ""
	for _, line := range strings.SplitAfter(text, "\n") {
		marker, rest := fenceMarker(line)
		switch {
		case open != "":
			// A closing fence uses the same character, is at least as long,
			// and has only white space after it.
			if marker != "" && marker[0] == open[0] && len(marker) >= len(open) && strings.TrimSpace(rest) == "" {
				open = ""
			}
		case marker != "":
			open = marker
		case strings.HasPrefix(line, prefix):
			names = append(names, strings.TrimSpace(line[len(prefix):]))
			parts = append(parts, "")
			continue
		}
		if len(parts) == 0 {
			before += line
		} else {
			parts[len(parts)-1] += line
		}
	}
	return before, names, parts
}

// fenceMarker returns the fence marker at the start of line (three or more
// backticks or tildes, after at most three spaces) and the text after it.
// It returns an empty marker when the line is not a fence (CommonMark 0.31.2,
// section 4.5).
func fenceMarker(line string) (marker, rest string) {
	trim := strings.TrimLeft(line, " ")
	if len(line)-len(trim) > 3 || trim == "" || (trim[0] != '`' && trim[0] != '~') {
		return "", ""
	}
	n := len(trim) - len(strings.TrimLeft(trim, trim[:1]))
	// The info text of a backtick fence has no backtick. Such a line is
	// inline code, not a fence.
	if n < 3 || (trim[0] == '`' && strings.Contains(trim[n:], "`")) {
		return "", ""
	}
	return trim[:n], trim[n:]
}

func bodyProblems(body string) []string {
	var out []string
	before, names, parts := splitHeadings(body, "# ")
	if strings.TrimSpace(before) != "" {
		out = append(out, "text before the first section")
	}
	sections := map[string]string{}
	next := 0
	for i, name := range names {
		if _, dup := sections[name]; dup {
			out = append(out, "the section "+name+" is there two times")
		}
		sections[name] = parts[i]
		at := indexOf(handoffSections, name)
		if at < 0 {
			out = append(out, "unknown section: "+name)
			continue
		}
		if at < next {
			out = append(out, "the section "+name+" is out of order")
		}
		next = at + 1
	}
	for _, need := range []string{"Goal", "Rules for the target session"} {
		if _, ok := sections[need]; !ok {
			out = append(out, "no section "+need)
		}
	}
	if utf8.RuneCountInString(strings.TrimSpace(sections["Goal"])) > goalMaxChars {
		out = append(out, "the goal has more than 500 characters")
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
	before, names, turns := splitHeadings(text, "## ")
	if strings.TrimSpace(before) != "" {
		out = append(out, "text before the first turn")
	}
	for _, who := range names {
		if who != "Operator" && !handoffAgents[who] {
			out = append(out, "a turn is not from Operator, claude, agy or codex: "+who)
		}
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
	if err := dec.Decode(&struct{}{}); !errors.Is(err, io.EOF) {
		add(casesPath, "text after the JSON object")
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
			// The only script is make-symlink-case.sh. The case name gives
			// its kind, and each case with a link must be refused.
			f := strings.Fields(c.Make)
			if len(f) != 5 || f[0] != "sh" || f[3] != "DIR" || f[4] != "TOOL" || (f[2] != "folder" && f[2] != "note") {
				add(casesPath, "case %s: make is not 'sh SCRIPT folder|note DIR TOOL'", c.Name)
				continue
			}
			if _, err := os.Stat(filepath.Join(dir, f[1])); err != nil {
				add(casesPath, "case %s: no script %s", c.Name, f[1])
			}
			if c.Name != "symbolic-link-"+f[2] {
				add(casesPath, "case %s: the name does not match the kind %s", c.Name, f[2])
			}
			if c.Expect != "refuse" {
				add(casesPath, "case %s: a case with a symbolic link must be refused", c.Name)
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
