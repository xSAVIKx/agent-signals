#!/bin/sh
# Test the fixtures of fixtures/handoff-note/1/: make-symlink-case.sh with
# both kinds and with bad arguments, and the generated notes.
# Run: sh tools/test-handoff-fixtures.sh
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
fx=$root/fixtures/handoff-note/1
script=$fx/make-symlink-case.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tmp=$(CDPATH='' cd -- "$tmp" && pwd -P)
fail=0
ok() { echo "ok: $1"; }
bad() { echo "FAIL: $1" >&2; fail=1; }
id=7f1c2a9e-0000-4000-8000-000000000003

# A folder name with a space checks the quoting of the script.
d="$tmp/folder case"
mkdir "$d"
path=$(sh "$script" folder "$d" tg-bridge)
if [ "$path" = "$d/project/.tg-bridge/handoff/$id.md" ]; then ok "folder: the script prints the note path"; else bad "folder: path $path"; fi
if [ -L "$d/project/.tg-bridge" ]; then ok "folder: .tg-bridge is a symbolic link"; else bad "folder: .tg-bridge is not a symbolic link"; fi
if [ -f "$path" ] && grep -q "^handoff_id: $id\$" "$path" && grep -q '^tool: tg-bridge$' "$path"; then
  ok "folder: the note is readable through the link and has the id and the tool"
else bad "folder: the note through the link"; fi

d="$tmp/note case"
mkdir "$d"
path=$(sh "$script" note "$d" aw)
if [ "$path" = "$d/project/.aw/handoff/$id.md" ]; then ok "note: the script prints the note path"; else bad "note: path $path"; fi
if [ ! -L "$d/project/.aw" ] && [ ! -L "$d/project/.aw/handoff" ] && [ -L "$path" ]; then
  ok "note: only the note file is a symbolic link"
else bad "note: the links are wrong"; fi
if [ -f "$path" ] && grep -q '^tool: aw$' "$path"; then ok "note: the link points to a note"; else bad "note: the link is broken"; fi
if [ -f "$d/project/.aw/.gitignore" ]; then ok "note: .gitignore exists"; else bad "note: no .gitignore"; fi

# refused NAME KIND DIR TOOL...: the script must refuse and make no file.
refused() {
  name=$1
  shift
  if sh "$script" "$@" >/dev/null 2>&1; then bad "accepted: $name"; else ok "refused: $name"; fi
}
mkdir "$tmp/e1" "$tmp/e2" "$tmp/e3" "$tmp/full"
: >"$tmp/full/x"
refused "a bad kind" other "$tmp/e1" aw
refused "a bad tool" folder "$tmp/e2" x
refused "a tool with a slash" folder "$tmp/e2" ../x
refused "two arguments" folder "$tmp/e3"
refused "a folder that is not empty" folder "$tmp/full" aw
refused "a folder that does not exist" folder "$tmp/none" aw
if [ -z "$(ls -A "$tmp/e1")" ] && [ -z "$(ls -A "$tmp/e2")" ] && [ -z "$(ls -A "$tmp/e3")" ]; then
  ok "a refusal makes no file"
else bad "a refusal made files"; fi

# The generated notes must be the output of the generator.
mkdir -p "$tmp/gen/tools" "$tmp/gen/fixtures/handoff-note/1"
cp "$root/tools/make-handoff-fixtures.py" "$tmp/gen/tools/"
cp "$fx/valid.md" "$tmp/gen/fixtures/handoff-note/1/"
python3 -I "$tmp/gen/tools/make-handoff-fixtures.py"
for f in too-large.md summary-too-long.md; do
  if cmp -s "$fx/$f" "$tmp/gen/fixtures/handoff-note/1/$f"; then ok "$f is up to date"; else bad "$f differs from the generator output"; fi
done

[ "$fail" -eq 0 ] || exit 1
echo "test-handoff-fixtures: all pass"
