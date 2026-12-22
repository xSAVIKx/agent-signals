package validate

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func readFixture(t *testing.T, name string) []byte {
	t.Helper()
	data, err := os.ReadFile(filepath.Join("..", "..", "..", filepath.FromSlash(handoffDir), name))
	if err != nil {
		t.Fatal(err)
	}
	return data
}

func TestHandoffValidNote(t *testing.T) {
	if got := noteProblems(readFixture(t, "valid.md")); len(got) > 0 {
		t.Fatalf("valid.md breaks: %v", got)
	}
}

// Each generated note must break exactly one cap, so that a reader that
// checks only the other cap fails the case.
func TestHandoffOneCapEach(t *testing.T) {
	for file, want := range map[string]string{
		"too-large.md":        "the note has more than 32 KiB",
		"summary-too-long.md": "the summary has more than 4,000 characters",
	} {
		got := noteProblems(readFixture(t, file))
		if len(got) != 1 || got[0] != want {
			t.Errorf("%s: want only %q, got %q", file, want, got)
		}
	}
}

func TestHandoffRules(t *testing.T) {
	valid := string(readFixture(t, "valid.md"))
	cases := []struct {
		name, from, to, want string
	}{
		{"uppercase id", "handoff_id: 7f1c2a9e-0000-4000-8000-000000000001", "handoff_id: 7F1C2A9E-0000-4000-8000-000000000001", "lowercase UUID"},
		{"local time", "created: 2026-12-12T10:00:00Z", "created: 2026-12-12T12:00:00+02:00", "in UTC"},
		{"one-digit hour", "created: 2026-12-12T10:00:00Z", "created: 2026-12-12T1:00:00Z", "in UTC"},
		{"no field", "reason: limit\n", "", "no field reason"},
		{"bad reason", "reason: limit", "reason: quota", "reason is not"},
		{"bad tool", "tool: aw", "tool: other", "tool is not"},
		{"no goal", "# Goal\n\nAdd a test for the parser of the settings file.\n\n", "", "no section Goal"},
		{"long goal", "Add a test for the parser of the settings file.", strings.Repeat("x", 501), "more than 500"},
		{"duplicate", "# Recent turns", "# Rules for the target session\n\n# Recent turns", "two times"},
		{"bad turn", "## claude", "## other", "not from Operator"},
		{"long turn", "Write the test for an empty settings file.", strings.Repeat("y", 1001), "more than 1,000"},
		{"seven turns", "## Operator\n", strings.Repeat("## Operator\nA turn.\n\n", 6) + "## Operator\n", "more than 6"},
		{"bad UTF-8", "# Goal", "# Goal\xff", "not valid UTF-8"},
		{"no front matter", "---\n", "", "does not start with a front matter block"},
		{"open front matter", "\n---\n", "\n", "the front matter block has no end"},
		{"front matter is a list", "format: ", "- format: ", "not a YAML map of strings"},
		{"other format", "format: handoff-note/1", "format: handoff-note/2", "format is not handoff-note/1"},
		{"other from_agent", "from_agent: claude", "from_agent: other", "from_agent and to_agent must be"},
		{"other to_agent", "to_agent: agy", "to_agent: other", "from_agent and to_agent must be"},
		{"empty from_session", "from_session: example-session-1", `from_session: ""`, "from_session is empty"},
		{"text before the sections", "# Goal\n", "Some text.\n\n# Goal\n", "text before the first section"},
		{"unknown section", "# Recent turns", "# Notes\n\n# Recent turns", "unknown section: Notes"},
		{"text before the turns", "# Recent turns\n", "# Recent turns\n\nSome text.\n", "text before the first turn"},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			if !strings.Contains(valid, c.from) {
				t.Fatalf("valid.md has no %q", c.from)
			}
			note := strings.Replace(valid, c.from, c.to, 1)
			got := strings.Join(noteProblems([]byte(note)), "; ")
			if !strings.Contains(got, c.want) {
				t.Fatalf("want %q in %q", c.want, got)
			}
		})
	}
}

func TestHandoffMultibyteCharacters(t *testing.T) {
	valid := string(readFixture(t, "valid.md"))
	// 500 characters of 3 bytes each: within the cap of the goal.
	note := strings.Replace(valid, "Add a test for the parser of the settings file.", strings.Repeat("€", 500), 1)
	if got := noteProblems([]byte(note)); len(got) > 0 {
		t.Fatalf("500 characters must be accepted: %v", got)
	}
}

func TestHandoffFixturesInCheck(t *testing.T) {
	head := `{"format": "handoff-note/1", "spec": "docs/specs/spec.md", "cases": [`
	runs := []struct {
		name, cases string
		want        []string
	}{
		{"bad cases", head + `
  {"name": "valid", "file": "valid.md", "expect": "refuse"},
  {"name": "symbolic-link-folder", "make": "sh none.sh folder DIR TOOL", "expect": "refuse"},
  {"name": "symbolic-link-folder2", "make": "sh none.sh note DIR TOOL", "expect": "refuse"},
  {"name": "symbolic-link-note", "make": "sh none.sh note DIR TOOL", "expect": "accept"},
  {"name": "symbolic-link-other", "make": "sh none.sh other DIR TOOL", "expect": "refuse"}]}`, []string{
			"a reader must refuse the note, but it breaks no rule",
			"no script none.sh",
			"case symbolic-link-folder2: the name does not match the kind note",
			"case symbolic-link-note: a case with a symbolic link must be refused",
			"case symbolic-link-other: make is not",
		}},
		{"bad case fields", `{"format": "handoff-note/2", "spec": "docs/specs/none.md", "cases": [
  {"name": "valid", "file": "valid.md", "expect": "accept"},
  {"name": "valid", "file": "valid.md", "expect": "accept"},
  {"name": "", "file": "valid.md", "expect": "accept"},
  {"name": "other-result", "file": "valid.md", "expect": "maybe"},
  {"name": "two-sources", "file": "valid.md", "make": "sh none.sh note DIR TOOL", "expect": "refuse"},
  {"name": "no-source", "expect": "refuse"},
  {"name": "no-file", "file": "none.md", "expect": "refuse"},
  {"name": "bad-note", "file": "bad.md", "expect": "accept"}]}`, []string{
			"format is not handoff-note/1",
			`spec "docs/specs/none.md" does not exist`,
			`case name "valid" is empty or not unique`,
			`case name "" is empty or not unique`,
			"case other-result: expect is not accept or refuse",
			"case two-sources: give file or make, not both",
			"case no-source: give file or make, not both",
			handoffDir + "/none.md: ",
			"case bad-note: a reader must accept the note, but it breaks: the note does not start",
		}},
		{"unknown field", head + `], "other": 1}`, []string{"unknown field"}},
		{"text after the object", head + `]}{}`, []string{"text after the JSON object"}},
	}
	for _, r := range runs {
		t.Run(r.name, func(t *testing.T) {
			root := corpus(t)
			write(t, root, "docs/specs/spec.md", "# Spec\n")
			write(t, root, handoffDir+"/cases.json", r.cases)
			write(t, root, handoffDir+"/valid.md", string(readFixture(t, "valid.md")))
			write(t, root, handoffDir+"/bad.md", "# Goal\n")
			text := ""
			for _, p := range check(t, root) {
				text += p.String() + "\n"
			}
			for _, want := range r.want {
				if !strings.Contains(text, want) {
					t.Errorf("want %q in:\n%s", want, text)
				}
			}
		})
	}
}

// Notes that the spec allows must be accepted.
func TestHandoffAllowed(t *testing.T) {
	valid := string(readFixture(t, "valid.md"))
	cases := []struct{ name, from, to string }{
		{"empty goal", "Add a test for the parser of the settings file.\n", ""},
		{"zero offset", "created: 2026-12-12T10:00:00Z", "created: 2026-12-12T10:00:00+00:00"},
		{"long fence", "exists. Two tests pass.", "exists.\n\n````\n```\n# Notes\n````\n\nTwo tests pass."},
		{"fence with text after", "exists. Two tests pass.", "exists.\n\n```\n``` not a close\n# Notes\n```\n\nTwo tests pass."},
		{"indented code line", "exists. Two tests pass.", "exists.\n\n    ```\n\nTwo tests pass."},
		{"quoted time", "created: 2026-12-12T10:00:00Z", `created: "2026-12-12T10:00:00Z"`},
		{"other field order", "format: handoff-note/1\nhandoff_id: 7f1c2a9e-0000-4000-8000-000000000001", "handoff_id: 7f1c2a9e-0000-4000-8000-000000000001\nformat: handoff-note/1"},
		{"same agents", "to_agent: agy", "to_agent: claude"},
		{"heading in a code block", "exists. Two tests pass.", "exists.\n\n```sh\n# install the tools\n## more\n```\n\nTwo tests pass."},
		{"inline code with three backticks", "exists. Two tests pass.", "exists.\n\n```inline``` is not a fence.\n\nTwo tests pass."},
		{"tilde fence with a backtick in its text", "exists. Two tests pass.", "exists.\n\n~~~ a`b\n# Notes\n~~~\n\nTwo tests pass."},
		{"heading in a tilde block", "I will\nadd the test now.", "I will\n~~~\n## Notes\n~~~\nadd the test now."},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			if !strings.Contains(valid, c.from) {
				t.Fatalf("valid.md has no %q", c.from)
			}
			note := strings.Replace(valid, c.from, c.to, 1)
			if got := noteProblems([]byte(note)); len(got) > 0 {
				t.Fatalf("want no problem, got %q", got)
			}
		})
	}
}

func TestHandoffOrder(t *testing.T) {
	valid := string(readFixture(t, "valid.md"))
	// Swap the headings of Goal and Summary: each section is there one time.
	note := strings.NewReplacer("# Goal\n", "# Summary from the source agent\n",
		"# Summary from the source agent\n", "# Goal\n").Replace(valid)
	got := strings.Join(noteProblems([]byte(note)), "; ")
	if !strings.Contains(got, "the section Goal is out of order") || strings.Contains(got, "two times") {
		t.Fatalf("want only an order problem, got %q", got)
	}
}
