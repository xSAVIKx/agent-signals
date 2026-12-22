#!/bin/sh
# Test tools/version-drift.py with a small corpus and stored answers. The
# test uses no network.
# Run: sh tools/test-version-drift.sh
set -eu
dir=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

ok() { echo "pass: $1"; }
bad() { echo "fail: $1"; fail=1; }
# want NAME LINE: the output holds exactly this line.
want() { if grep -qxF -- "$2" "$tmp/out"; then ok "$1"; else bad "$1"; sed 's/^/  out: /' "$tmp/out"; fi; }

# screen AGENT SLUG VERSION, and a coverage file with a second version.
screen() {
  mkdir -p "$tmp/corpus/$1/screens"
  printf 'schema: 1\nagent_version: %s\n' "$3" >"$tmp/corpus/$1/screens/$2.yaml"
}
mkdir "$tmp/answers"
# 2.1.9 is older than 2.1.10. A text sort gives the other order.
screen claude a 2.1.9
screen claude b '"2.1.10"'
printf 'agent: claude\nverified:\n  - version: 2.1.8\n' >"$tmp/corpus/claude/coverage.yaml"
echo '{"dist-tags":{"latest":"2.1.13"},"versions":{"2.1.9":{},"2.1.10":{},"2.1.11":{},"2.1.12-beta.1":{},"2.1.13":{},"2.1.14":{}}}' >"$tmp/answers/claude.json"
# coverage.yaml names a newer version than the screens.
screen aider a 0.86.1
printf 'verified:\n  - version: 0.86.2\n' >"$tmp/corpus/aider/coverage.yaml"
echo '{"info":{"version":"0.86.2"},"releases":{"0.86.2":[{}],"0.86.1":[{}]}}' >"$tmp/answers/aider.json"
screen agy a 1.5.30
echo '[{"tag_name":"v1.7.0","prerelease":true,"draft":false},{"tag_name":"v1.6.1","prerelease":false,"draft":false},{"tag_name":"nightly","prerelease":false,"draft":false},{"tag_name":"v1.6.0","prerelease":false,"draft":false}]' >"$tmp/answers/agy.json"
screen cursor a 2026.12.10-bbb5732
echo 'URL=https://downloads.example.com/lab/2026.12.15-99da7c2/linux' >"$tmp/answers/cursor.txt"
screen kiro a 2.37.0

run() { python3 -I "$dir/version-drift.py" --root "$tmp" --from "$tmp/answers" "$@" >"$tmp/out" 2>"$tmp/err"; }

if run; then ok "exit 0 when each source answers"; else bad "exit 0 when each source answers"; cat "$tmp/err"; fi
# shellcheck disable=SC2016
{
  want "npm: numbers sort as numbers, and a pre-release does not count" '| claude | 2.1.10 | 2.1.13 | 2 | npm `@anthropic-ai/claude-code` |'
  want "pypi: the coverage file counts" '| aider | 0.86.2 | 0.86.2 | 0 | pypi `aider-chat` |'
  want "github: no pre-release and no tag without a version" '| agy | 1.5.30 | 1.6.1 | 2 | github `google-antigravity/antigravity-cli` |'
}
want "the build in the Cursor install script" '| cursor | 2026.12.10-bbb5732 | 2026.12.15-99da7c2 | not known | https://cursor.com/install |'
want "an agent with no release list" '| kiro | 2.37.0 | no source | | |'

run claude
if grep -q aider "$tmp/out"; then bad "an agent name selects its row"; else ok "an agent name selects its row"; fi

# claude_row NAME HAVE NEWEST COUNT VERSIONS: the row for these versions.
claude_row() {
  printf 'agent: claude\nverified:\n  - {date: 2026-12-17, version: %s, method: manual capture}\n' "$2" >"$tmp/corpus/claude/coverage.yaml"
  printf '{"dist-tags":{"latest":"%s"},"versions":%s}\n' "$3" "$5" >"$tmp/answers/claude.json"
  run claude || true
  # shellcheck disable=SC2016
  want "$1" "| claude | $2 | $3 | $4 | npm \`@anthropic-ai/claude-code\` |"
}
claude_row "a coverage entry on one line" 2.1.11 2.1.13 1 '{"2.1.11":{},"2.1.13":{}}'
claude_row "beta.9 is before beta.10" 2.1.13-beta.9 2.1.13-beta.10 1 '{"2.1.13-beta.9":{},"2.1.13-beta.10":{}}'
claude_row "a pre-release with no dash is before its release" 3.0.0rc1 3.0.0 1 '{"3.0.0rc1":{},"3.0.0":{}}'
claude_row "a post-release is after its release" 3.0.0 3.0.0.post1 1 '{"3.0.0":{},"3.0.0.post1":{}}'
claude_row "a post-release is newer than the release" 3.0.0.post1 3.0.0 0 '{"3.0.0":{},"3.0.0.post1":{}}'
printf 'agent: claude\n' >"$tmp/corpus/claude/coverage.yaml"

# 100 releases, and all of them are newer than the corpus: there can be more.
python3 -I -c 'import json
print(json.dumps([{"tag_name": "v1.6.%d" % n, "prerelease": False, "draft": False} for n in range(100)]))' >"$tmp/answers/agy.json"
run agy
# shellcheck disable=SC2016
want "github: a full page that does not reach the corpus version" '| agy | 1.5.30 | 1.6.99 | 100 or more | github `google-antigravity/antigravity-cli` |'
screen agy a 1.6.90
run agy
# shellcheck disable=SC2016
want "github: a full page that reaches the corpus version" '| agy | 1.6.90 | 1.6.99 | 9 | github `google-antigravity/antigravity-cli` |'

for answer in '[]' 'null' '{"dist-tags":null,"versions":{}}' '{"dist-tags":{"latest":null},"versions":{}}' '{"dist-tags":{"latest":"next"},"versions":{}}'; do
  echo "$answer" >"$tmp/answers/claude.json"
  rc=0
  run || rc=$?
  if [ "$rc" = 1 ] && grep -q '^| claude | 2.1.10 | failed |' "$tmp/out" && grep -q '^| kiro |' "$tmp/out"; then
    ok "an answer with another form fails only its row: $answer"
  else
    bad "an answer with another form fails only its row: $answer: exit $rc"
  fi
done

echo 'not json' >"$tmp/answers/claude.json"
rc=0
run || rc=$?
if [ "$rc" = 1 ]; then ok "exit 1 when a source fails"; else bad "exit 1 when a source fails: $rc"; fi
# shellcheck disable=SC2016
want "the row of a failed source" '| claude | 2.1.10 | failed | | npm `@anthropic-ai/claude-code` |'
want "the other rows stay" '| kiro | 2.37.0 | no source | | |'
rc=0
run nope || rc=$?
if [ "$rc" = 2 ]; then ok "exit 2 for an unknown agent"; else bad "exit 2 for an unknown agent: $rc"; fi

# Each agent of the corpus has a source, or its name is in this list.
for a in "$dir"/../corpus/*/; do
  a=$(basename "$a")
  case $a in grok | interpreter | junie | kimi | kiro) continue ;; esac
  if grep -q "^    \"$a\": (" "$dir/version-drift.py"; then ok "$a has a source"; else bad "$a has a source"; fi
done
exit "$fail"
