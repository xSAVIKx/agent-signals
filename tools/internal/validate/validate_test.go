package validate

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

const goodMeta = `schema: 1
agent: claude
agent_version: 2.1.309
measured: 2026-10-24
capture: plain
pane: {cols: 80, rows: 24}
provenance: measured
expect:
  state: PERMISSION
  dialog: question
  question: Which colour?
  options:
    - {n: 1, label: Red, selected: true}
    - {n: 2, label: Blue}
facts: [1]
`

const goodScreen = " Which colour?\n ❯ 1. Red\n   2. Blue\n\n Esc to cancel\n"

// corpus builds a minimal valid repository in a temporary folder, with the
// real schemas, and returns its root.
func corpus(t *testing.T) string {
	t.Helper()
	root := t.TempDir()
	for _, name := range []string{"screen.schema.json", "coverage.schema.json", "trace.schema.json"} {
		data, err := os.ReadFile(filepath.Join("..", "..", "..", "schema", name))
		if err != nil {
			t.Fatal(err)
		}
		write(t, root, "schema/"+name, string(data))
	}
	write(t, root, "facts/001-example-fact.md", "# Example\n")
	write(t, root, "corpus/claude/coverage.yaml", "agent: claude\nverified:\n  - {version: 2.1.309, date: 2026-10-24, method: manual capture}\n")
	write(t, root, "corpus/claude/screens/ask.screen", goodScreen)
	write(t, root, "corpus/claude/screens/ask.yaml", goodMeta)
	return root
}

func write(t *testing.T, root, path, content string) {
	t.Helper()
	full := filepath.Join(root, filepath.FromSlash(path))
	if err := os.MkdirAll(filepath.Dir(full), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(full, []byte(content), 0o644); err != nil {
		t.Fatal(err)
	}
}

func check(t *testing.T, root string) []Problem {
	t.Helper()
	problems, err := Check(root)
	if err != nil {
		t.Fatal(err)
	}
	return problems
}

// wantOne asserts exactly one problem, on path, whose message holds want.
func wantOne(t *testing.T, problems []Problem, path, want string) {
	t.Helper()
	if len(problems) != 1 || problems[0].Path != path || !strings.Contains(problems[0].Message, want) {
		t.Fatalf("want one problem on %s with %q, got %v", path, want, problems)
	}
}

func TestAValidCorpusHasNoProblem(t *testing.T) {
	if p := check(t, corpus(t)); len(p) != 0 {
		t.Fatalf("want no problem, got %v", p)
	}
}

func TestTheRepositoryCorpusIsValid(t *testing.T) {
	if p := check(t, filepath.Join("..", "..", "..")); len(p) != 0 {
		t.Fatalf("the corpus of this repository has problems: %v", p)
	}
}

func TestAScreenWithoutMetadataIsAProblem(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/screens/lonely.screen", goodScreen)
	wantOne(t, check(t, root), "corpus/claude/screens/lonely.screen", "no lonely.yaml")
}

func TestAnUnexpectedFileOrFolderIsAProblem(t *testing.T) {
	const screens = "corpus/claude/screens"
	for _, c := range []struct{ file, path, want string }{
		{"corpus/notes.md", "corpus/notes.md", "one folder per agent"},
		{screens + "/notes.md", screens + "/notes.md", "unexpected file"},
		{screens + "/more/notes.md", screens + "/more", "unexpected folder"},
	} {
		t.Run(c.file, func(t *testing.T) {
			root := corpus(t)
			write(t, root, c.file, "text\n")
			wantOne(t, check(t, root), c.path, c.want)
		})
	}
}

// A file that the check cannot read must be a problem, not a pass.
func TestAMissingOrUnreadableFileIsAProblem(t *testing.T) {
	const (
		screen   = "corpus/claude/screens/ask.screen"
		meta     = "corpus/claude/screens/ask.yaml"
		coverage = "corpus/claude/coverage.yaml"
		trace    = "traces/claude/2.1.319/permission/trace.json"
	)
	remove := func(path string) func(*testing.T, string) {
		return func(t *testing.T, root string) {
			t.Helper()
			if err := os.RemoveAll(filepath.Join(root, filepath.FromSlash(path))); err != nil {
				t.Fatal(err)
			}
		}
	}
	// A symbolic link with no target is in the folder, but nobody can read it.
	link := func(path string) func(*testing.T, string) {
		return func(t *testing.T, root string) {
			t.Helper()
			write(t, root, path, "")
			remove(path)(t, root)
			if err := os.Symlink("none", filepath.Join(root, filepath.FromSlash(path))); err != nil {
				t.Skip(err)
			}
		}
	}
	text := func(path, content string) func(*testing.T, string) {
		return func(t *testing.T, root string) { t.Helper(); write(t, root, path, content) }
	}
	for _, c := range []struct {
		name, path string
		change     func(*testing.T, string)
	}{
		{"no coverage file", coverage, remove(coverage)},
		{"coverage is not YAML", coverage, text(coverage, "agent: [\n")},
		{"no screens folder", "corpus/claude/screens", remove("corpus/claude/screens")},
		{"metadata is not YAML", meta, text(meta, "agent: [\n")},
		{"a trace is not JSON", trace, text(trace, "{\n")},
		{"no handoff cases", handoffDir + "/cases.json", text(handoffDir+"/README.md", "text\n")},
		{"no limit cases", limitDir + "/cases.json", text(limitDir+"/README.md", "text\n")},
		{"a screen cannot be read", screen, link(screen)},
		{"metadata cannot be read", meta, link(meta)},
		{"a trace cannot be read", trace, link(trace)},
	} {
		t.Run(c.name, func(t *testing.T) {
			root := corpus(t)
			c.change(t, root)
			wantOne(t, check(t, root), c.path, "")
		})
	}
}

func TestMetadataWithoutAScreenIsAProblem(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/screens/lonely.yaml", goodMeta)
	wantOne(t, check(t, root), "corpus/claude/screens/lonely.yaml", "no lonely.screen")
}

func TestAnUnknownStateFailsTheSchema(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/screens/ask.yaml", strings.Replace(goodMeta, "PERMISSION", "WAITING", 1))
	wantOne(t, check(t, root), "corpus/claude/screens/ask.yaml", "schema")
}

func TestAMeasuredEditedScreenNeedsItsEdits(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/screens/ask.yaml", strings.Replace(goodMeta, "provenance: measured", "provenance: measured-edited", 1))
	wantOne(t, check(t, root), "corpus/claude/screens/ask.yaml", "schema")
}

func TestOnlyAMeasuredScreenNeedsItsPane(t *testing.T) {
	root := corpus(t)
	noPane := strings.Replace(goodMeta, "pane: {cols: 80, rows: 24}\n", "", 1)
	write(t, root, "corpus/claude/screens/ask.yaml", noPane)
	wantOne(t, check(t, root), "corpus/claude/screens/ask.yaml", "schema")

	edited := strings.Replace(noPane, "provenance: measured", "provenance: measured-edited\nedits: [rule lines shortened]", 1)
	write(t, root, "corpus/claude/screens/ask.yaml", edited)
	if p := check(t, root); len(p) != 0 {
		t.Fatalf("an edited screen with no known pane is valid, got %v", p)
	}
	derived := strings.Replace(noPane, "provenance: measured", "provenance: derived\nderived_from: hand-built", 1)
	write(t, root, "corpus/claude/screens/ask.yaml", derived)
	if p := check(t, root); len(p) != 0 {
		t.Fatalf("a derived screen with no known pane is valid, got %v", p)
	}
}

func TestADerivedScreenMustNameAnExistingSource(t *testing.T) {
	root := corpus(t)
	meta := strings.Replace(goodMeta, "provenance: measured", "provenance: derived\nderived_from: \"missing: one Down\"", 1)
	write(t, root, "corpus/claude/screens/ask.yaml", meta)
	wantOne(t, check(t, root), "corpus/claude/screens/ask.yaml", `"missing"`)

	write(t, root, "corpus/claude/screens/ask.yaml", strings.Replace(meta, "missing", "ask", 1))
	if p := check(t, root); len(p) != 0 {
		t.Fatalf("a source that exists is valid, got %v", p)
	}
	write(t, root, "corpus/claude/screens/ask.yaml", strings.Replace(meta, `"missing: one Down"`, "hand-built", 1))
	if p := check(t, root); len(p) != 0 {
		t.Fatalf("hand-built is valid, got %v", p)
	}
}

func TestAKnownFalsePositiveNeedsAReason(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/screens/ask.yaml", goodMeta+"known_false_positive: true\n")
	wantOne(t, check(t, root), "corpus/claude/screens/ask.yaml", "schema")

	write(t, root, "corpus/claude/screens/ask.yaml", goodMeta+"known_false_positive: true\nknown_false_positive_reason: a quoted dialog is read as a dialog, which is safe\n")
	if p := check(t, root); len(p) != 0 {
		t.Fatalf("want no problem, got %v", p)
	}
}

func TestAnAgentThatDiffersFromItsFolderIsAProblem(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/screens/ask.yaml", strings.Replace(goodMeta, "agent: claude", "agent: agy", 1))
	wantOne(t, check(t, root), "corpus/claude/screens/ask.yaml", "folder is claude")
}

func TestAMissingFactIsAProblem(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/screens/ask.yaml", strings.Replace(goodMeta, "facts: [1]", "facts: [1, 7]", 1))
	wantOne(t, check(t, root), "corpus/claude/screens/ask.yaml", "no 007-*.md")
}

func TestAMissingNegativeControlTargetIsAProblem(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/screens/ask.yaml", goodMeta+"negative_control_for: nothing\n")
	wantOne(t, check(t, root), "corpus/claude/screens/ask.yaml", `"nothing"`)
}

func TestScreenBytes(t *testing.T) {
	for name, content := range map[string]string{
		"no trailing newline": strings.TrimSuffix(goodScreen, "\n"),
		"carriage return":     strings.ReplaceAll(goodScreen, "\n", "\r\n"),
		"not valid UTF-8":     "\xff\xfe\n",
		"empty screen":        "",
	} {
		t.Run(name, func(t *testing.T) {
			root := corpus(t)
			write(t, root, "corpus/claude/screens/ask.screen", content)
			wantOne(t, check(t, root), "corpus/claude/screens/ask.screen", name)
		})
	}
}

func TestPrivateTextIsAProblem(t *testing.T) {
	for _, text := range []string{
		"/srv/work/project",
		"/home/someone/code",
		"/Users/someone/code",
		`C:\Users\someone`,
		"/var/folders/xx/yyyy/T/run",
		"/private/var/folders/xx/yyyy/T/run",
		"/private/tmp/run",
		"/root/code",
		"cd=/root/code",
		"cwd /root",
		`"/root"`,
		"https://claude.ai/code/session_0123456789abcdef",
		"host.example.ts.net",
	} {
		t.Run(text, func(t *testing.T) {
			root := corpus(t)
			write(t, root, "corpus/claude/screens/ask.screen", goodScreen+" "+text+"\n")
			wantOne(t, check(t, root), "corpus/claude/screens/ask.screen", "line 6 holds")
		})
	}
}

// The home folder of root at the start of a line is reported on its own
// line, not on the line before it.
func TestRootAtLineStartHasItsOwnLine(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/screens/ask.screen", goodScreen+"\n/root/code\n")
	wantOne(t, check(t, root), "corpus/claude/screens/ask.screen", "line 7 holds")
}

// A word after session_ with no digit is not a session address: a file of
// the plugin marketplace of Claude Code is test_review_session_persistence.py.
func TestASessionWordIsAllowed(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/screens/ask.screen", goodScreen+" test_review_session_persistence.py\n")
	if p := check(t, root); len(p) != 0 {
		t.Fatalf("want no problem, got %v", p)
	}
}

// A session address after a session word on the same text is still found.
func TestASessionAddressAfterASessionWordIsAProblem(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/screens/ask.screen", goodScreen+" session_persistence session_0123456789abcdef\n")
	wantOne(t, check(t, root), "corpus/claude/screens/ask.screen", "line 6 holds a session address")
}

func TestTheScrubbedPathIsAllowed(t *testing.T) {
	for _, text := range []string{
		"/work/example",
		"~",
		"~/code",
		"/tmp/run",
		"/work/example/root/code",
		"example/root/code",
		"/rootfs/code",
	} {
		t.Run(text, func(t *testing.T) {
			root := corpus(t)
			write(t, root, "corpus/claude/screens/ask.screen", goodScreen+" "+text+"\n")
			if p := check(t, root); len(p) != 0 {
				t.Fatalf("want no problem, got %v", p)
			}
		})
	}
}

func TestACoverageFileOfTheWrongAgentIsAProblem(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/claude/coverage.yaml", "agent: codex\nverified: []\n")
	wantOne(t, check(t, root), "corpus/claude/coverage.yaml", "folder is claude")
}

// agents holds each folder name that the schemas allow.
var agents = []string{
	"claude", "agy", "codex", "copilot", "gemini", "cursor", "opencode",
	"qwen", "aider", "amp", "goose", "crush", "kimi", "continue", "droid",
	"cline", "kilo", "auggie", "openhands", "opencode2", "kiro", "junie",
	"codebuff", "qoder", "codebuddy", "letta", "neovate", "everycode", "iflow",
	"vibe", "gptme", "interpreter", "grok",
}

func TestEachKnownAgentIsValid(t *testing.T) {
	for _, a := range agents {
		t.Run(a, func(t *testing.T) {
			root := corpus(t)
			write(t, root, "corpus/"+a+"/coverage.yaml", "agent: "+a+"\nverified:\n  - {version: 1.0.0, date: 2026-10-30, method: CI capture}\n")
			write(t, root, "corpus/"+a+"/screens/ask.screen", goodScreen)
			write(t, root, "corpus/"+a+"/screens/ask.yaml", strings.Replace(goodMeta, "agent: claude", "agent: "+a, 1))
			if p := check(t, root); len(p) != 0 {
				t.Fatalf("want no problem, got %v", p)
			}
		})
	}
}

func TestAnUnknownAgentIsAProblem(t *testing.T) {
	root := corpus(t)
	write(t, root, "corpus/nobody/coverage.yaml", "agent: nobody\nverified: []\n")
	write(t, root, "corpus/nobody/screens/ask.screen", goodScreen)
	write(t, root, "corpus/nobody/screens/ask.yaml", strings.Replace(goodMeta, "agent: claude", "agent: nobody", 1))
	p := check(t, root)
	if len(p) != 2 {
		t.Fatalf("want two schema problems, got %v", p)
	}
	for _, q := range p {
		if !strings.Contains(q.Message, "schema") {
			t.Errorf("want a schema problem, got %v", q)
		}
	}
}

// tracesRoot builds a corpus with the trace schema and one trace file from
// testdata/trace under traces/claude/2.1.319/<step>/trace.json.
func tracesRoot(t *testing.T, step, testFile string) (string, string) {
	t.Helper()
	root := corpus(t)
	data, err := os.ReadFile(filepath.Join("..", "..", "testdata", "trace", testFile))
	if err != nil {
		t.Fatal(err)
	}
	path := "traces/claude/2.1.319/" + step + "/trace.json"
	write(t, root, path, string(data))
	return root, path
}

func TestTraces(t *testing.T) {
	t.Run("a valid trace has no problem", func(t *testing.T) {
		root, _ := tracesRoot(t, "permission", "valid.json")
		if p := check(t, root); len(p) != 0 {
			t.Fatalf("want no problem, got %v", p)
		}
	})
	t.Run("a trace without provenance is a problem", func(t *testing.T) {
		root, path := tracesRoot(t, "permission", "no-provenance.json")
		wantOne(t, check(t, root), path, "provenance")
	})
	t.Run("an unknown event kind fails the schema", func(t *testing.T) {
		root, path := tracesRoot(t, "question", "bad-kind.json")
		wantOne(t, check(t, root), path, "schema:")
	})
	t.Run("a trace with the eBPF events has no problem", func(t *testing.T) {
		root, _ := tracesRoot(t, "permission", "ebpf.json")
		if p := check(t, root); len(p) != 0 {
			t.Fatalf("want no problem, got %v", p)
		}
	})
	t.Run("an exec event without a path fails the schema", func(t *testing.T) {
		root, path := tracesRoot(t, "permission", "bad-exec.json")
		wantOne(t, check(t, root), path, "schema:")
	})
	t.Run("a derived trace without derived_from fails the schema", func(t *testing.T) {
		root, path := tracesRoot(t, "permission", "derived-no-source.json")
		wantOne(t, check(t, root), path, "derived_from")
	})
	t.Run("a derived trace with derived_from has no problem", func(t *testing.T) {
		root, path := tracesRoot(t, "permission", "derived-no-source.json")
		data, _ := os.ReadFile(filepath.Join(root, path))
		write(t, root, path, strings.Replace(string(data), `"provenance": "derived"`,
			`"provenance": "derived", "derived_from": "permission: the times are scaled"`, 1))
		if p := check(t, root); len(p) != 0 {
			t.Fatalf("want no problem, got %v", p)
		}
	})
	t.Run("a measured-edited trace needs one edits line", func(t *testing.T) {
		root, path := tracesRoot(t, "permission", "valid.json")
		data, _ := os.ReadFile(filepath.Join(root, path))
		write(t, root, path, strings.Replace(string(data), `"measured"`, `"measured-edited"`, 1))
		wantOne(t, check(t, root), path, "edits")
	})
	t.Run("a terminal cast is allowed at the step folder", func(t *testing.T) {
		root, _ := tracesRoot(t, "permission", "valid.json")
		write(t, root, "traces/claude/2.1.319/permission/terminal.cast", "{\"version\": 2}\n")
		if p := check(t, root); len(p) != 0 {
			t.Fatalf("want no problem, got %v", p)
		}
	})
	t.Run("private text in a trace is a problem", func(t *testing.T) {
		root, path := tracesRoot(t, "permission", "valid.json")
		data, _ := os.ReadFile(filepath.Join(root, path))
		write(t, root, path, strings.Replace(string(data), "WORK/note.txt", "/srv/work/note.txt", 1))
		if p := check(t, root); len(p) == 0 || p[0].Path != path || !strings.Contains(p[0].Message, "/srv/") {
			t.Fatalf("want a private-text problem on %s, got %v", path, p)
		}
	})
	t.Run("another file is a problem", func(t *testing.T) {
		root, _ := tracesRoot(t, "permission", "valid.json")
		write(t, root, "traces/x.txt", "x\n")
		wantOne(t, check(t, root), "traces/x.txt", "unexpected file")
	})
	t.Run("a file at the wrong depth is a problem", func(t *testing.T) {
		root, _ := tracesRoot(t, "permission", "valid.json")
		write(t, root, "traces/claude/trace.json", "{}\n")
		wantOne(t, check(t, root), "traces/claude/trace.json", "unexpected file")
	})
}
