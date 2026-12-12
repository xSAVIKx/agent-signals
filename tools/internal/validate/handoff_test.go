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

func TestHandoffTooLargeNote(t *testing.T) {
	got := strings.Join(noteProblems(readFixture(t, "too-large.md")), "; ")
	for _, want := range []string{"more than 32 KiB", "summary has more than 4,000"} {
		if !strings.Contains(got, want) {
			t.Errorf("too-large.md: want %q in %q", want, got)
		}
	}
	if strings.Contains(got, "front matter") || strings.Contains(got, "section") {
		t.Errorf("too-large.md must break only the caps: %q", got)
	}
}

func TestHandoffRules(t *testing.T) {
	valid := string(readFixture(t, "valid.md"))
	cases := []struct {
		name, from, to, want string
	}{
		{"uppercase id", "handoff_id: 7f1c2a9e-0000-4000-8000-000000000001", "handoff_id: 7F1C2A9E-0000-4000-8000-000000000001", "lowercase UUID"},
		{"local time", "created: 2026-12-12T10:00:00Z", "created: 2026-12-12T12:00:00+02:00", "in UTC"},
		{"same agent", "to_agent: agy", "to_agent: claude", "the same agent"},
		{"bad reason", "reason: limit", "reason: quota", "reason is not"},
		{"bad tool", "tool: aw", "tool: other", "tool is not"},
		{"no goal", "# Goal\n\nAdd a test for the parser of the settings file.\n\n", "", "no section Goal"},
		{"long goal", "Add a test for the parser of the settings file.", strings.Repeat("x", 501), "1 to 500"},
		{"bad order", "# Recent turns", "# Rules for the target session\n\n# Recent turns", "two times"},
		{"bad turn", "## claude", "## other", "not from Operator"},
		{"long turn", "Write the test for an empty settings file.", strings.Repeat("y", 1001), "more than 1,000"},
		{"seven turns", "## Operator\n", strings.Repeat("## Operator\nA turn.\n\n", 6) + "## Operator\n", "more than 6"},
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
	root := corpus(t)
	write(t, root, "docs/specs/spec.md", "# Spec\n")
	cases := `{"format": "handoff-note/1", "spec": "docs/specs/spec.md", "cases": [
  {"name": "valid", "file": "valid.md", "expect": "refuse"},
  {"name": "link", "make": "sh none.sh folder DIR TOOL", "expect": "refuse"}]}`
	write(t, root, handoffDir+"/cases.json", cases)
	write(t, root, handoffDir+"/valid.md", string(readFixture(t, "valid.md")))
	got := check(t, root)
	text := ""
	for _, p := range got {
		text += p.String() + "\n"
	}
	for _, want := range []string{"a reader must refuse the note, but it breaks no rule", "no script none.sh"} {
		if !strings.Contains(text, want) {
			t.Errorf("want %q in:\n%s", want, text)
		}
	}
}
