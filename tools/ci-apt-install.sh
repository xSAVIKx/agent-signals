#!/bin/sh
# Install Debian packages on a CI runner. A package that is already
# installed is skipped: the full Ubuntu images have tmux. apt-get
# sometimes stops on a slow mirror with no error. This script sets
# network time limits, stops each apt-get call after 300 s, and tries 3
# times. A slow mirror that still sends data can need more than 120 s for
# "apt-get update" (measured on 2026-12-08).
# Run: sh tools/ci-apt-install.sh PACKAGE...
# Set CI_APT_TRIES and CI_APT_LIMIT (seconds) to change the defaults. A
# job with a short time limit, such as ubuntu-slim (15 min), sets a
# smaller CI_APT_LIMIT.
set -u
[ "$#" -gt 0 ] || { echo "usage: sh tools/ci-apt-install.sh PACKAGE..." >&2; exit 2; }
need=
for p in "$@"; do
  if [ "$(dpkg-query -W -f '${db:Status-Status}' "$p" 2>/dev/null)" != installed ]; then
    need="$need $p"
  fi
done
if [ -z "$need" ]; then
  echo "ci-apt-install: installed: $*"
  exit 0
fi
tries=${CI_APT_TRIES:-3}
limit=${CI_APT_LIMIT:-300}
opts='-q -o Acquire::Retries=3 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30'
i=1
while :; do
  # shellcheck disable=SC2086 # opts and need are lists of words.
  if sudo timeout "$limit" apt-get $opts update &&
    sudo DEBIAN_FRONTEND=noninteractive timeout "$limit" apt-get $opts install -y $need; then
    exit 0
  fi
  echo "ci-apt-install: try $i of $tries failed" >&2
  [ "$i" -lt "$tries" ] || exit 1
  i=$((i + 1))
  sleep 5
done
