#!/bin/sh
# Test fixtures/handoff-note/1/make-symlink-case.sh: both kinds, the path
# that it prints, the symbolic link in that path, and the refusals of bad
# arguments.
# Run: sh tools/test-handoff-fixtures.sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
script=$root/fixtures/handoff-note/1/make-symlink-case.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
ok() { echo "ok: $1"; }
bad() { echo "FAIL: $1" >&2; fail=1; }
id=7f1c2a9e-0000-4000-8000-000000000003

mkdir "$tmp/folder"
path=$(sh "$script" folder "$tmp/folder" tg-bridge)
dir=$(cd "$tmp/folder" && pwd)
want=$dir/project/.tg-bridge/handoff/$id.md
if [ "$path" = "$want" ]; then ok "folder: the script prints the note path"; else bad "folder: path $path, want $want"; fi
if [ -L "$dir/project/.tg-bridge" ]; then ok "folder: .tg-bridge is a symbolic link"; else bad "folder: .tg-bridge is not a symbolic link"; fi
if [ -f "$path" ] && grep -q "^handoff_id: $id\$" "$path" && grep -q '^tool: tg-bridge$' "$path"; then
  ok "folder: the note is readable through the link and has the id and the tool"
else bad "folder: the note through the link"; fi

mkdir "$tmp/note"
path=$(sh "$script" note "$tmp/note" aw)
dir=$(cd "$tmp/note" && pwd)
if [ ! -L "$dir/project/.aw" ] && [ ! -L "$dir/project/.aw/handoff" ] && [ -L "$path" ]; then
  ok "note: only the note file is a symbolic link"
else bad "note: the links are wrong"; fi
if [ -f "$path" ] && grep -q '^tool: aw$' "$path"; then ok "note: the link points to a note"; else bad "note: the link is broken"; fi
if [ -f "$dir/project/.aw/.gitignore" ]; then ok "note: .gitignore exists"; else bad "note: no .gitignore"; fi

mkdir "$tmp/full" && : >"$tmp/full/x"
for args in "other $tmp/e1 aw" "folder $tmp/full aw" "folder $tmp/none aw" "folder $tmp/e2 ../x" "folder $tmp/e3"; do
  mkdir -p "$tmp/e1" "$tmp/e2" "$tmp/e3"
  # shellcheck disable=SC2086
  if sh "$script" $args >/dev/null 2>&1; then bad "accepted: $args"; else ok "refused: $args"; fi
done
if [ -z "$(ls -A "$tmp/e1")" ] && [ -z "$(ls -A "$tmp/e2")" ]; then ok "a refusal makes no file"; else bad "a refusal made files"; fi

[ "$fail" -eq 0 ] || exit 1
echo "test-handoff-fixtures: all pass"
