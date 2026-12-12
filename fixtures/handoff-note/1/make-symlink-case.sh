#!/bin/sh
# Makes a case of handoff-note/1 with a symbolic link in the note path.
#
# Usage: sh make-symlink-case.sh KIND DIR TOOL
#
# KIND is folder or note. DIR is an empty folder that the caller owns and
# deletes. TOOL is aw or tg-bridge.
# The script makes DIR/project and DIR/outside, and prints the note path
# DIR/project/.TOOL/handoff/<handoff_id>.md on one line.
#
# folder: DIR/project/.TOOL is a symbolic link to DIR/outside.
# note:   DIR/project/.TOOL/handoff is a real folder. The note in it is a
#         symbolic link to a note in DIR/outside.
#
# In each case a reader must refuse to read the note, and a writer must
# refuse to write a note at that path (section 2.1 of the spec).
set -eu
[ "$#" -eq 3 ] || { echo "usage: make-symlink-case.sh KIND DIR TOOL" >&2; exit 2; }
kind=$1 dir=$2 tool=$3
case $kind in
  folder | note) ;;
  *) echo "make-symlink-case: bad KIND: $kind (folder or note)" >&2; exit 2 ;;
esac
case $tool in
  aw | tg-bridge) ;;
  *) echo "make-symlink-case: bad TOOL: $tool (aw or tg-bridge)" >&2; exit 2 ;;
esac
[ -d "$dir" ] || { echo "make-symlink-case: no folder: $dir" >&2; exit 2; }
[ -z "$(ls -A -- "$dir")" ] || { echo "make-symlink-case: folder is not empty: $dir" >&2; exit 2; }
# pwd -P gives the physical path. A path with a symbolic link of the OS,
# such as /var on macOS, would give the reader a second link to refuse.
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P)
dir=$(CDPATH='' cd -- "$dir" && pwd -P)
id=7f1c2a9e-0000-4000-8000-000000000003
umask 077
mkdir "$dir/project"
case $kind in
  folder)
    mkdir -p "$dir/outside/handoff"
    sed "s/^handoff_id: .*/handoff_id: $id/; s/^tool: .*/tool: $tool/" \
      "$here/valid.md" >"$dir/outside/handoff/$id.md"
    printf '*\n' >"$dir/outside/.gitignore"
    ln -s ../outside "$dir/project/.$tool"
    ;;
  note)
    mkdir "$dir/outside"
    sed "s/^handoff_id: .*/handoff_id: $id/; s/^tool: .*/tool: $tool/" \
      "$here/valid.md" >"$dir/outside/$id.md"
    mkdir -p "$dir/project/.$tool/handoff"
    printf '*\n' >"$dir/project/.$tool/.gitignore"
    ln -s "../../../outside/$id.md" "$dir/project/.$tool/handoff/$id.md"
    ;;
esac
printf '%s\n' "$dir/project/.$tool/handoff/$id.md"
