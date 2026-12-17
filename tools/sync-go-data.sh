#!/bin/sh
# Copies corpus/ and facts/ into go/data/, so that the Go library can embed
# them. Then it runs tools/sync-python-data.sh, which makes the copy for the
# Python package. Run it from any folder after each change of the corpus.
#
# The script makes each folder with mkdir -p and copies each regular file
# with a plain cp. It does not use cp -R, because cp -R copies the mode of
# each folder. On a host where the folders have the setgid bit, that copy
# can fail with "Operation not permitted".
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
dest="$root/go/data"
rm -rf "$dest"
mkdir -p "$dest"
cd "$root"
find corpus facts -type d -exec sh -ec \
  'd=$1; shift; for p do mkdir -p "$d/$p"; done' sh "$dest" {} +
find corpus facts -type f -exec sh -ec \
  'd=$1; shift; for p do cp "$p" "$d/$p"; done' sh "$dest" {} +
sh "$root/tools/sync-python-data.sh"
