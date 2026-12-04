#!/bin/sh
# Install Debian packages on a CI runner. apt-get sometimes stops on a
# slow mirror with no error. This script sets network time limits, stops
# each apt-get call after 120 s, and tries 3 times. The worst case
# (about 12 min) stays in the 15 min limit of an ubuntu-slim job.
# Run: sh tools/ci-apt-install.sh PACKAGE...
# Set CI_APT_TRIES and CI_APT_LIMIT (seconds) to change the defaults.
set -u
[ "$#" -gt 0 ] || { echo "usage: sh tools/ci-apt-install.sh PACKAGE..." >&2; exit 2; }
tries=${CI_APT_TRIES:-3}
limit=${CI_APT_LIMIT:-120}
opts='-q -o Acquire::Retries=3 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30'
i=1
while :; do
  # shellcheck disable=SC2086 # opts is a list of words.
  if sudo timeout "$limit" apt-get $opts update &&
    sudo DEBIAN_FRONTEND=noninteractive timeout "$limit" apt-get $opts install -y "$@"; then
    exit 0
  fi
  echo "ci-apt-install: try $i of $tries failed" >&2
  [ "$i" -lt "$tries" ] || exit 1
  i=$((i + 1))
  sleep 5
done
