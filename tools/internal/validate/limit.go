package validate

import (
	"bytes"
	"encoding/json"
	"errors"
	"io"
	"math/big"
	"os"
	"path"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
)

// limitDir holds the usage-limit fixtures, format usage-limit/1.
// fixtures/usage-limit/1/README.md gives the rules of cases.json.
const limitDir = "fixtures/usage-limit/1"

var (
	limitStates = map[string]bool{"IDLE": true, "BUSY": true, "PERMISSION": true}
	limitDate   = regexp.MustCompile(`^[0-9]{4}-[0-9]{2}-[0-9]{2}$`)
)

type limitExpect struct {
	Records []map[string]any `json:"records"`
	Absent  []map[string]any `json:"absent"`
	Same    []string         `json:"same"`
	Lines   []string         `json:"lines"`
	Exact   *string          `json:"exact"`
	State   string           `json:"state"`
}

type limitCase struct {
	Name   string      `json:"name"`
	Agent  string      `json:"agent"`
	File   string      `json:"file"`
	Expect limitExpect `json:"expect"`
	Why    string      `json:"why"`
}

// checkLimitFixtures checks that each file of cases.json holds what its
// case expects. It does nothing when the folder does not exist.
func checkLimitFixtures(root string, add addFunc) {
	dir := filepath.Join(root, filepath.FromSlash(limitDir))
	if _, err := os.Stat(dir); errors.Is(err, os.ErrNotExist) {
		return
	}
	casesPath := limitDir + "/cases.json"
	data, err := os.ReadFile(filepath.Join(dir, "cases.json"))
	if err != nil {
		add(casesPath, "%v", err)
		return
	}
	dec := json.NewDecoder(bytes.NewReader(data))
	dec.DisallowUnknownFields()
	dec.UseNumber()
	var doc struct {
		Format   string      `json:"format"`
		MadeBy   string      `json:"made_by"`
		Measured string      `json:"measured"`
		Cases    []limitCase `json:"cases"`
	}
	if err := dec.Decode(&doc); err != nil {
		add(casesPath, "%s", oneLine(err))
		return
	}
	if err := dec.Decode(&struct{}{}); !errors.Is(err, io.EOF) {
		add(casesPath, "text after the JSON object")
		return
	}
	if doc.Format != "usage-limit/1" {
		add(casesPath, "format is not usage-limit/1")
	}
	if _, err := os.Stat(filepath.Join(root, filepath.FromSlash(doc.MadeBy))); err != nil {
		add(casesPath, "made_by %q does not exist", doc.MadeBy)
	}
	if !limitDate.MatchString(doc.Measured) {
		add(casesPath, "measured is not a date YYYY-MM-DD")
	}
	names := map[string]bool{}
	used := map[string]bool{}
	for _, c := range doc.Cases {
		if c.Name == "" || names[c.Name] {
			add(casesPath, "case name %q is empty or not unique", c.Name)
		}
		names[c.Name] = true
		if !handoffAgents[c.Agent] {
			add(casesPath, "case %s: agent is not claude, agy or codex", c.Name)
		}
		if c.Why == "" {
			add(casesPath, "case %s: why is empty", c.Name)
		}
		clean := path.Clean(c.File)
		if c.File == "" || clean != c.File || path.IsAbs(clean) || strings.HasPrefix(clean, "..") {
			add(casesPath, "case %s: file %q is not a path in the folder", c.Name, c.File)
			continue
		}
		used[c.File] = true
		p := limitDir + "/" + c.File
		file, err := os.ReadFile(filepath.Join(dir, filepath.FromSlash(c.File)))
		if err != nil {
			add(p, "%v", err)
			continue
		}
		for _, problem := range limitProblems(c.Expect, file) {
			add(p, "case %s: %s", c.Name, problem)
		}
	}
	// Each file of the folder is in a case, or it is a file of the set.
	set := map[string]bool{"README.md": true, "cases.json": true, "versions.json": true}
	err = filepath.WalkDir(dir, func(full string, d os.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if d.IsDir() {
			return nil
		}
		rel, _ := filepath.Rel(dir, full)
		rel = filepath.ToSlash(rel)
		data, err := os.ReadFile(full)
		if err != nil {
			add(limitDir+"/"+rel, "%v", err)
			return nil
		}
		checkPrivate(limitDir+"/"+rel, data, add)
		if !set[rel] && !used[rel] {
			add(limitDir+"/"+rel, "no case of cases.json names this file")
		}
		return nil
	})
	if err != nil {
		add(limitDir, "%s", oneLine(err))
	}
}

// limitProblems returns each expectation that the file does not meet.
func limitProblems(e limitExpect, file []byte) []string {
	var out []string
	if e.State != "" && !limitStates[e.State] {
		out = append(out, "state is not IDLE, BUSY or PERMISSION")
	}
	empty := len(e.Records) == 0 && len(e.Absent) == 0 && len(e.Same) == 0 && len(e.Lines) == 0 && e.Exact == nil
	if empty {
		out = append(out, "expect holds no records, absent, lines or exact")
	}
	// exact: the whole file, with or without one line end at the end.
	if e.Exact != nil {
		f := string(file)
		if f != *e.Exact && f != *e.Exact+"\n" {
			out = append(out, "the file is not exactly "+quote(*e.Exact))
		}
	}
	if len(e.Same) > 0 && len(e.Records) == 0 {
		out = append(out, "same needs records")
	}
	for _, want := range e.Lines {
		if want == "" || strings.Contains(want, "\n") {
			out = append(out, "a line is empty or has a line break")
			continue
		}
		if !bytes.Contains(file, []byte(want)) {
			out = append(out, "no line holds "+quote(want))
		}
	}
	if len(e.Records) == 0 && len(e.Absent) == 0 {
		return out
	}
	recs, err := jsonLines(file)
	if err != nil {
		return append(out, err.Error())
	}
	hit := make([]bool, len(recs))
	for _, want := range e.Records {
		if len(want) == 0 {
			out = append(out, "a records object is empty")
			continue
		}
		found := false
		for i, r := range recs {
			if matches(r, want) {
				found = true
				hit[i] = true
			}
		}
		if !found {
			out = append(out, "no line matches "+describe(want))
		}
	}
	// Each line goes in once, also when it matches two records objects.
	var matched []map[string]any
	for i, r := range recs {
		if hit[i] {
			matched = append(matched, r)
		}
	}
	for _, not := range e.Absent {
		if len(not) == 0 {
			out = append(out, "an absent object is empty")
			continue
		}
		// A key that no line holds is a typo: the check would pass with
		// no meaning.
		for k := range not {
			if !anyHolds(recs, k) {
				out = append(out, "no line holds the absent key "+k)
			}
		}
		for _, r := range recs {
			if matches(r, not) {
				out = append(out, "a line matches the absent "+describe(not))
				break
			}
		}
	}
	// same: each matched line that holds the path has one value, and at
	// least two lines hold it.
	for _, p := range e.Same {
		var first any
		n := 0
		for _, r := range matched {
			v, ok := lookup(r, p)
			if !ok {
				continue
			}
			if n > 0 && !jsonEqual(first, v) {
				out = append(out, p+" has more than one value")
				break
			}
			first = v
			n++
		}
		if n < 2 {
			out = append(out, "fewer than two matched lines hold "+p)
		}
	}
	return out
}

func jsonLines(file []byte) ([]map[string]any, error) {
	var out []map[string]any
	for i, line := range strings.Split(string(file), "\n") {
		if strings.TrimSpace(line) == "" {
			continue
		}
		dec := json.NewDecoder(strings.NewReader(line))
		dec.UseNumber()
		var r map[string]any
		if err := dec.Decode(&r); err != nil || r == nil {
			return nil, errors.New("line " + strconv.Itoa(i+1) + " is not a JSON object")
		}
		if err := dec.Decode(&struct{}{}); !errors.Is(err, io.EOF) {
			return nil, errors.New("line " + strconv.Itoa(i+1) + " has text after the JSON object")
		}
		out = append(out, r)
	}
	return out, nil
}

// matches reports whether each dotted path of want has its value in r.
func matches(r, want map[string]any) bool {
	for k, v := range want {
		got, ok := lookup(r, k)
		if !ok || !jsonEqual(got, v) {
			return false
		}
	}
	return true
}

func lookup(r map[string]any, dotted string) (any, bool) {
	var cur any = r
	for _, part := range strings.Split(dotted, ".") {
		m, ok := cur.(map[string]any)
		if !ok {
			return nil, false
		}
		if cur, ok = m[part]; !ok {
			return nil, false
		}
	}
	return cur, true
}

// jsonEqual compares two decoded JSON values. Numbers compare by value at
// each depth, so 100 equals 100.0.
func jsonEqual(a, b any) bool {
	switch x := a.(type) {
	case json.Number:
		y, ok := b.(json.Number)
		if !ok {
			return false
		}
		// big.Rat keeps each digit, so 9007199254740993 differs from
		// 9007199254740992, and 1e400 does not overflow.
		rx, okx := new(big.Rat).SetString(string(x))
		ry, oky := new(big.Rat).SetString(string(y))
		return okx && oky && rx.Cmp(ry) == 0
	case map[string]any:
		y, ok := b.(map[string]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			w, ok := y[k]
			if !ok || !jsonEqual(v, w) {
				return false
			}
		}
		return true
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !jsonEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	default:
		return a == b
	}
}

func anyHolds(recs []map[string]any, dotted string) bool {
	for _, r := range recs {
		if _, ok := lookup(r, dotted); ok {
			return true
		}
	}
	return false
}

func describe(m map[string]any) string {
	keys := make([]string, 0, len(m))
	for k := range m {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	parts := make([]string, len(keys))
	for i, k := range keys {
		v, _ := json.Marshal(m[k])
		parts[i] = k + "=" + string(v)
	}
	return "{" + strings.Join(parts, ", ") + "}"
}

func quote(s string) string {
	b, _ := json.Marshal(s)
	return string(b)
}
