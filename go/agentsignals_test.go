package agentsignals

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"reflect"
	"sort"
	"strings"
	"testing"

	"go.yaml.in/yaml/v3"
)

const repoRoot = ".."

func TestScreensLoadAll(t *testing.T) {
	all, err := Screens()
	if err != nil {
		t.Fatal(err)
	}
	if len(all) == 0 {
		t.Fatal("no screens")
	}
	sorted := sort.SliceIsSorted(all, func(i, j int) bool {
		if all[i].Agent != all[j].Agent {
			return all[i].Agent < all[j].Agent
		}
		return all[i].Slug < all[j].Slug
	})
	if !sorted {
		t.Error("screens are not sorted by agent and then by slug")
	}
	for _, s := range all {
		if len(s.Bytes) == 0 {
			t.Errorf("%s/%s has no bytes", s.Agent, s.Slug)
		}
		if s.Expect.State == "" || s.AgentVersion == "" || s.Measured == "" {
			t.Errorf("%s/%s lacks a required field: %+v", s.Agent, s.Slug, s)
		}
	}
}

// fullScreen has each property of the schema, with a value that is not the
// zero value of its type.
const fullScreen = `
schema: 1
agent: claude
agent_version: "1"
measured: "2026-12-22"
capture: plain
pane: {cols: 120, rows: 40}
provenance: derived
edits: [e]
derived_from: d
description: d
expect:
  state: PERMISSION
  dialog: d
  question: q
  options: [{n: 1, label: l, selected: true}]
  box_text: b
valid_from: "1"
superseded_by: s
negative_control_for: n
known_false_positive: true
known_false_positive_reason: r
facts: [1]
`

// Each property of the schema must reach the Screen. A property that the
// loader does not read or does not copy is lost for a Go program, with no
// error.
func TestEverySchemaPropertyReachesTheScreen(t *testing.T) {
	raw, err := os.ReadFile(filepath.Join(repoRoot, "schema", "screen.schema.json"))
	if err != nil {
		t.Skip("the schema of the repository is not available")
	}
	var schema, doc map[string]any
	if err := json.Unmarshal(raw, &schema); err != nil {
		t.Fatal(err)
	}
	if err := yaml.Unmarshal([]byte(fullScreen), &doc); err != nil {
		t.Fatal(err)
	}
	if n := missingProperties(t, schema, doc, ""); n < 20 {
		t.Fatalf("the schema has %d properties, want 20 or more", n)
	}

	var f screenFile
	dec := yaml.NewDecoder(strings.NewReader(fullScreen))
	dec.KnownFields(true)
	if err := dec.Decode(&f); err != nil {
		t.Fatalf("screenFile does not read a property: %v", err)
	}
	noZeroField(t, reflect.ValueOf(f.screen("slug", []byte("x"))), "Screen")
}

// missingProperties reports each property of schema that value does not
// have, also in objects and in lists, and gives the number of properties.
func missingProperties(t *testing.T, schema map[string]any, value any, at string) int {
	t.Helper()
	if items, ok := schema["items"].(map[string]any); ok {
		if list, ok := value.([]any); ok && len(list) > 0 {
			return missingProperties(t, items, list[0], at+"[0]")
		}
	}
	props, _ := schema["properties"].(map[string]any)
	object, _ := value.(map[string]any)
	n := len(props)
	for name, sub := range props {
		v, ok := object[name]
		if !ok {
			t.Errorf("fullScreen has no %s.%s: add it, and read it in the loader", at, name)
			continue
		}
		if sub, ok := sub.(map[string]any); ok {
			n += missingProperties(t, sub, v, at+"."+name)
		}
	}
	return n
}

// noZeroField reports each field of v that has the zero value.
func noZeroField(t *testing.T, v reflect.Value, at string) {
	t.Helper()
	if v.IsZero() {
		t.Errorf("%s is not set", at)
		return
	}
	switch v.Kind() {
	case reflect.Pointer:
		noZeroField(t, v.Elem(), at)
	case reflect.Slice:
		for i := range v.Len() {
			noZeroField(t, v.Index(i), fmt.Sprintf("%s[%d]", at, i))
		}
	case reflect.Struct:
		for i := range v.NumField() {
			noZeroField(t, v.Field(i), at+"."+v.Type().Field(i).Name)
		}
	}
}

func TestCountsMatchFolders(t *testing.T) {
	root := filepath.Join(repoRoot, "corpus")
	if _, err := os.Stat(root); err != nil {
		t.Skip("the repository corpus is not available")
	}
	agents, _ := os.ReadDir(root)
	total := 0
	for _, a := range agents {
		files, err := filepath.Glob(filepath.Join(root, a.Name(), "screens", "*.yaml"))
		if err != nil {
			t.Fatal(err)
		}
		got, err := ScreensFor(a.Name())
		if err != nil {
			t.Fatal(err)
		}
		if len(got) != len(files) {
			t.Errorf("%s: %d screens loaded, %d yaml files", a.Name(), len(got), len(files))
		}
		total += len(files)
	}
	all, _ := Screens()
	if len(all) != total {
		t.Errorf("Screens() gives %d, folders hold %d", len(all), total)
	}
}

func TestEveryYamlHasItsBytes(t *testing.T) {
	err := fs.WalkDir(data, "data/corpus", func(p string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() || !strings.HasSuffix(p, ".yaml") || strings.HasSuffix(p, "coverage.yaml") {
			return err
		}
		if _, err := fs.Stat(data, strings.TrimSuffix(p, ".yaml")+".screen"); err != nil {
			t.Errorf("%s has no .screen file", p)
		}
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}
}

func TestScreenBytesAreExact(t *testing.T) {
	root := filepath.Join(repoRoot, "corpus")
	if _, err := os.Stat(root); err != nil {
		t.Skip("the repository corpus is not available")
	}
	all, _ := Screens()
	for _, s := range all {
		want, err := os.ReadFile(filepath.Join(root, s.Agent, "screens", s.Slug+".screen"))
		if err != nil {
			t.Fatal(err)
		}
		if !bytes.Equal(want, s.Bytes) {
			t.Errorf("%s/%s: bytes differ from the file", s.Agent, s.Slug)
		}
	}
}

func TestUnknownAgent(t *testing.T) {
	for _, a := range []string{"nope", "", "..", "claude/screens"} {
		if _, err := ScreensFor(a); err == nil {
			t.Errorf("ScreensFor(%q): want an error", a)
		}
		if _, err := Coverage(a); err == nil {
			t.Errorf("Coverage(%q): want an error", a)
		}
	}
}

func TestCoverage(t *testing.T) {
	v, err := Coverage("claude")
	if err != nil {
		t.Fatal(err)
	}
	if len(v) == 0 || v[0].Version == "" || v[0].Date == "" || v[0].Method == "" {
		t.Errorf("bad coverage: %+v", v)
	}
}

func TestOptionNIsZeroWhenAbsent(t *testing.T) {
	s := find(t, "claude", "trust")
	if len(s.Expect.Options) == 0 {
		t.Fatal("no options")
	}
	for _, o := range s.Expect.Options {
		if o.N != 0 {
			t.Errorf("option %q has N=%d, want 0", o.Label, o.N)
		}
	}
	numbered := find(t, "agy", "permission-v1-4-5")
	if numbered.Expect.Options[0].N != 1 {
		t.Errorf("first option has N=%d, want 1", numbered.Expect.Options[0].N)
	}
}

func TestBoxTextNilAndEmpty(t *testing.T) {
	if s := find(t, "claude", "after-deny-v2-1-309"); s.Expect.BoxText != nil {
		t.Errorf("box_text null: want nil, got %q", *s.Expect.BoxText)
	}
	all, _ := Screens()
	pinned := 0
	for _, s := range all {
		if s.Expect.BoxText != nil && *s.Expect.BoxText != "" {
			pinned++
		}
	}
	if pinned == 0 {
		t.Error("no screen pins a box text")
	}
	// The corpus has no empty box text yet, so parse one here.
	var f screenFile
	if err := yaml.Unmarshal([]byte("expect: {state: IDLE, box_text: \"\"}\n"), &f); err != nil {
		t.Fatal(err)
	}
	if f.Expect.BoxText == nil || *f.Expect.BoxText != "" {
		t.Errorf("box_text empty: want a pointer to an empty string, got %v", f.Expect.BoxText)
	}
}

func TestPaneOptional(t *testing.T) {
	s := find(t, "claude", "after-deny-v2-1-309")
	if s.Pane == nil || s.Pane.Cols != 120 || s.Pane.Rows != 40 {
		t.Errorf("pane: %+v", s.Pane)
	}
}

func find(t *testing.T, agent, slug string) Screen {
	t.Helper()
	list, err := ScreensFor(agent)
	if err != nil {
		t.Fatal(err)
	}
	for _, s := range list {
		if s.Slug == slug {
			return s
		}
	}
	t.Fatalf("no screen %s/%s", agent, slug)
	return Screen{}
}

func TestFactsMatchFiles(t *testing.T) {
	got, err := Facts()
	if err != nil {
		t.Fatal(err)
	}
	paths, err := filepath.Glob(filepath.Join(repoRoot, "facts", "[0-9][0-9][0-9]-*.md"))
	if err != nil {
		t.Fatal(err)
	}
	if len(paths) == 0 {
		t.Skip("the repository is not available")
	}
	sort.Strings(paths)
	if len(got) != len(paths) {
		t.Fatalf("got %d facts, want %d", len(got), len(paths))
	}
	for i, f := range got {
		want, err := os.ReadFile(paths[i])
		if err != nil {
			t.Fatal(err)
		}
		if name := fmt.Sprintf("%03d-%s.md", f.Number, f.Slug); name != filepath.Base(paths[i]) {
			t.Errorf("fact %d has name %s, want %s", f.Number, name, filepath.Base(paths[i]))
		}
		if f.Text != string(want) {
			t.Errorf("fact %d text differs from the file", f.Number)
		}
		first, _, _ := strings.Cut(string(want), "\n")
		if f.Title == "" || strings.HasPrefix(f.Title, "#") || !strings.HasSuffix(first, f.Title) {
			t.Errorf("fact %d has title %q for heading %q", f.Number, f.Title, first)
		}
	}
}

func TestFactTitle(t *testing.T) {
	all, err := Facts()
	if err != nil {
		t.Fatal(err)
	}
	first := all[0]
	if first.Number != 1 || first.Slug != "idle-must-be-proved-by-a-frame" ||
		first.Title != "An idle input box must be proved by its frame" {
		t.Errorf("unexpected first fact: %d %q %q", first.Number, first.Slug, first.Title)
	}
}

func TestEveryScreenFactExists(t *testing.T) {
	facts, err := Facts()
	if err != nil {
		t.Fatal(err)
	}
	known := map[int]bool{}
	for _, f := range facts {
		known[f.Number] = true
	}
	screens, err := Screens()
	if err != nil {
		t.Fatal(err)
	}
	for _, s := range screens {
		for _, n := range s.Facts {
			if !known[n] {
				t.Errorf("%s/%s names fact %d, which does not exist", s.Agent, s.Slug, n)
			}
		}
	}
}

// TestDataIsInSync fails when go/data differs from the corpus and the facts
// of the repository. Run tools/sync-go-data.sh to fix it.
func TestDataIsInSync(t *testing.T) {
	for _, dir := range []string{"corpus", "facts"} {
		src := filepath.Join(repoRoot, dir)
		if _, err := os.Stat(src); err != nil {
			t.Skip("the repository is not available")
		}
		want := readTree(t, os.DirFS(src))
		sub, err := fs.Sub(data, "data/"+dir)
		if err != nil {
			t.Fatal(err)
		}
		got := readTree(t, sub)
		for name, w := range want {
			g, ok := got[name]
			switch {
			case !ok:
				t.Errorf("go/data/%s/%s is missing; run tools/sync-go-data.sh", dir, name)
			case !bytes.Equal(g, w):
				t.Errorf("go/data/%s/%s differs; run tools/sync-go-data.sh", dir, name)
			}
		}
		for name := range got {
			if _, ok := want[name]; !ok {
				t.Errorf("go/data/%s/%s is not in the repository; run tools/sync-go-data.sh", dir, name)
			}
		}
	}
}

func readTree(t *testing.T, fsys fs.FS) map[string][]byte {
	t.Helper()
	out := map[string][]byte{}
	err := fs.WalkDir(fsys, ".", func(p string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() {
			return err
		}
		b, err := fs.ReadFile(fsys, p)
		out[p] = b
		return err
	})
	if err != nil {
		t.Fatal(err)
	}
	return out
}
