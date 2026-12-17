#!/bin/sh
# Copies corpus/ and facts/ into python/src/agent_signals/data/, so that the
# Python package holds them. Run it from any folder after each change of the
# corpus. tools/sync-go-data.sh runs this script too.
#
# The script makes each folder with mkdir -p and copies each regular file
# with a plain cp. It does not use cp -R, because cp -R copies the mode of
# each folder. On a host where the folders have the setgid bit, that copy
# can fail with "Operation not permitted".
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
dest="$root/python/src/agent_signals/data"
rm -rf "$dest"
mkdir -p "$dest"
cd "$root"
find corpus facts -type d -exec sh -ec \
  'd=$1; shift; for p do mkdir -p "$d/$p"; done' sh "$dest" {} +
find corpus facts -type f -exec sh -ec \
  'd=$1; shift; for p do cp "$p" "$d/$p"; done' sh "$dest" {} +
