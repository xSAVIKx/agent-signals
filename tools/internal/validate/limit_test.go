package validate

import (
	"encoding/json"
	"strings"
	"testing"
)

func expect(t *testing.T, text string) limitExpect {
	t.Helper()
	dec := json.NewDecoder(strings.NewReader(text))
	dec.UseNumber()
	var e limitExpect
	if err := dec.Decode(&e); err != nil {
		t.Fatal(err)
	}
	return e
}

const hooks = `{"hook_event_name": "UserPromptSubmit", "turn_id": "a", "n": 100.0}
{"hook_event_name": "UserPromptSubmit", "turn_id": "a", "payload": {"type": "x"}}
{"hook_event_name": "StopFailure", "error": "rate_limit"}
`

func TestLimitExpectations(t *testing.T) {
	runs := []struct {
		name, expect, file string
		want               []string
	}{
		{"all met", `{"records": [{"hook_event_name": "StopFailure", "error": "rate_limit"}, {"n": 100}, {"payload.type": "x"}],
		  "absent": [{"hook_event_name": "Stop"}], "same": ["turn_id"]}`, hooks, nil},
		{"dotted path", `{"records": [{"payload.type": "x"}]}`, hooks, nil},
		{"no match", `{"records": [{"error": "server_error"}]}`, hooks, []string{"no line matches {error=\"server_error\"}"}},
		{"type matters", `{"records": [{"n": "100"}]}`, hooks, []string{"no line matches"}},
		{"absent found", `{"absent": [{"hook_event_name": "StopFailure"}]}`, hooks, []string{"a line matches the absent"}},
		{"same differs", `{"records": [{"hook_event_name": "UserPromptSubmit"}, {"error": "rate_limit"}], "same": ["hook_event_name"]}`,
			hooks, []string{"hook_event_name has more than one value"}},
		{"same in one line only", `{"records": [{"error": "rate_limit"}], "same": ["error"]}`, hooks,
			[]string{"fewer than two matched lines hold error"}},
		{"same with no records", `{"same": ["turn_id"], "lines": ["x"]}`, "x\n", []string{"same needs records"}},
		{"one line for two records", `{"records": [{"a": "x"}, {"b": "y"}], "same": ["id"]}`,
			"{\"a\": \"x\", \"b\": \"y\", \"id\": 1}\n{\"c\": 1}\n", []string{"fewer than two matched lines hold id"}},
		{"nested number", `{"records": [{"o": {"n": 100, "l": [1, 2.0]}}]}`, "{\"o\": {\"n\": 100.0, \"l\": [1.0, 2]}}\n", nil},
		{"nested differs", `{"records": [{"o": {"n": 100}}]}`, "{\"o\": {\"n\": 100, \"m\": 1}}\n", []string{"no line matches"}},
		{"text after a line", `{"records": [{"a": "x"}]}`, "{\"a\": \"x\"} junk\n", []string{"line 1 has text after the JSON object"}},
		{"absent key typo", `{"absent": [{"hook_event_nme": "Stop"}]}`, hooks, []string{"no line holds the absent key hook_event_nme"}},
		{"empty objects", `{"records": [{}], "absent": [{}]}`, hooks, []string{"a records object is empty", "an absent object is empty"}},
		{"big integers differ", `{"records": [{"n": 9007199254740992}]}`, "{\"n\": 9007199254740993}\n", []string{"no line matches"}},
		{"big exponent", `{"records": [{"n": 1e400}]}`, "{\"n\": 10e399}\n", nil},
		{"exact found", `{"exact": "3"}`, "3\n", nil},
		{"exact differs", `{"exact": "3"}`, "13\n", []string{`the file is not exactly "3"`}},
		{"line found", `{"lines": ["\u00a0Resend"]}`, "❯\u00a0Resend your message\n", nil},
		{"line not found", `{"lines": [" Resend"]}`, "❯\u00a0Resend your message\n", []string{`no line holds " Resend"`}},
		{"empty line", `{"lines": [""]}`, "x\n", []string{"a line is empty or has a line break"}},
		{"two lines in one", `{"lines": ["x\ny"]}`, "x\ny\n", []string{"a line is empty or has a line break"}},
		{"bad state", `{"state": "WAITING", "lines": ["x"]}`, "x\n", []string{"state is not IDLE, BUSY or PERMISSION"}},
		{"empty", `{"state": "IDLE"}`, "x\n", []string{"expect holds no records, absent, lines or exact"}},
		{"not JSON lines", `{"records": [{"a": 1}]}`, "{\"a\": 1}\nnot json\n", []string{"line 2 is not a JSON object"}},
	}
	for _, r := range runs {
		t.Run(r.name, func(t *testing.T) {
			got := strings.Join(limitProblems(expect(t, r.expect), []byte(r.file)), "\n")
			if len(r.want) == 0 && got != "" {
				t.Fatalf("want no problem, got:\n%s", got)
			}
			for _, w := range r.want {
				if !strings.Contains(got, w) {
					t.Errorf("want %q in:\n%s", w, got)
				}
			}
		})
	}
}

func TestLimitFixturesInCheck(t *testing.T) {
	head := `{"format": "usage-limit/1", "made_by": "tools/make.py", "measured": "2026-12-16", "cases": [`
	good := `{"name": "c", "agent": "claude", "file": "claude/hooks.jsonl", "why": "w",
	  "expect": {"records": [{"error": "rate_limit"}]}}`
	runs := []struct {
		name, cases string
		extra       string
		want        []string
	}{
		{"valid", head + good + `]}`, "", nil},
		{"bad cases", `{"format": "usage-limit/2", "made_by": "none.py", "measured": "16.12.2026", "cases": [` + good + `,` + good + `,
		  {"name": "d", "agent": "gemini", "file": "../x", "why": "", "expect": {"lines": ["x"]}},
		  {"name": "e", "agent": "codex", "file": "codex/none.txt", "why": "w", "expect": {"lines": ["x"]}}]}`, "", []string{
			"format is not usage-limit/1",
			`made_by "none.py" does not exist`,
			"measured is not a date",
			`case name "c" is empty or not unique`,
			"case d: agent is not claude, agy or codex",
			"case d: why is empty",
			`case d: file "../x" is not a path in the folder`,
			"codex/none.txt",
		}},
		{"an expectation that the file does not meet", head + strings.Replace(good, "rate_limit", "other", 1) + `]}`, "",
			[]string{"claude/hooks.jsonl: case c: no line matches"}},
		{"a file with no case", head + good + `]}`, "claude/other.txt", []string{"no case of cases.json names this file"}},
		{"text after the object", head + good + `]}{}`, "", []string{"text after the JSON object"}},
		{"unknown field", head + `{"name": "c", "agent": "claude", "file": "claude/hooks.jsonl", "why": "w", "expect": {"recods": []}}]}`,
			"", []string{"unknown field"}},
	}
	for _, r := range runs {
		t.Run(r.name, func(t *testing.T) {
			root := corpus(t)
			write(t, root, "tools/make.py", "\n")
			write(t, root, limitDir+"/cases.json", r.cases)
			write(t, root, limitDir+"/claude/hooks.jsonl", hooks)
			if r.extra != "" {
				write(t, root, limitDir+"/"+r.extra, "x\n")
			}
			text := ""
			for _, p := range check(t, root) {
				text += p.String() + "\n"
			}
			if len(r.want) == 0 && strings.Contains(text, limitDir) {
				t.Fatalf("want no problem in %s, got:\n%s", limitDir, text)
			}
			for _, want := range r.want {
				if !strings.Contains(text, want) {
					t.Errorf("want %q in:\n%s", want, text)
				}
			}
		})
	}
}
