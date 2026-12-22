#!/bin/sh
# Runs the tests of the agent kit (probes/agent): each file
# tools/agent-kit-tests/*.sh, each in a new shell. A test file prints
# "pass: <name>" or "fail: <name>: <reason>" for each case and exits 1
# when a case fails.
# Run: sh tools/test-agent-kit.sh [FILE ...]
# KIT_TEST_SHARD=I/N runs only file I, I+N, I+2N and so on of the list.
# KIT_TEST_JOBS=N runs N files at the same time (1 to 9, the default is 1).
# The tests sleep most of the time. The output of a file then comes in one
# piece, when the file ends.
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
if [ "$#" -eq 0 ]; then
  set -- "$root"/tools/agent-kit-tests/test-*.sh
fi
shard_i=1
shard_n=1
case ${KIT_TEST_SHARD:-} in
  '') ;;
  [1-9]/[1-9])
    shard_i=${KIT_TEST_SHARD%/*}
    shard_n=${KIT_TEST_SHARD#*/}
    [ "$shard_i" -le "$shard_n" ] || { echo "bad KIT_TEST_SHARD: $KIT_TEST_SHARD" >&2; exit 2; }
    ;;
  *) echo "bad KIT_TEST_SHARD: $KIT_TEST_SHARD" >&2; exit 2 ;;
esac
jobs=${KIT_TEST_JOBS:-1}
case $jobs in
  [1-9]) ;;
  *) echo "bad KIT_TEST_JOBS: $jobs" >&2; exit 2 ;;
esac

# The files of this shard go back into the arguments.
k=0
n=$#
while [ "$k" -lt "$n" ]; do
  k=$((k + 1))
  t=$1
  shift
  if [ $(((k - 1) % shard_n + 1)) -eq "$shard_i" ]; then set -- "$@" "$t"; fi
done

if [ "$jobs" = 1 ]; then
  fail=0
  for t in "$@"; do
    echo "== $(basename "$t")"
    ROOT=$root sh "$t" || fail=1
  done
  exit "$fail"
fi

# stop CODE: tell the workers to stop. The end of the script waits for them.
# It runs in a trap, so its variables have their own names.
workers=
status=
stop() {
  status=$1
  for _w in $workers; do kill "$_w" 2>/dev/null; done
}
trap 'stop 130' INT
trap 'stop 143' TERM

# The files of the runner for the test file I: I.take (the worker that made
# it runs the file), I.out and I.rc.
tmp=$(mktemp -d) || exit 1
total=$#
# tidy: delete the files of the runner by their names, then the folder.
tidy() {
  i=0
  while [ "$i" -lt "$total" ]; do
    i=$((i + 1))
    rm -f "$tmp/$i.take" "$tmp/$i.out" "$tmp/$i.rc"
  done
  rm -f "$tmp/print"
  rmdir "$tmp"
}
# take FILE: make FILE, and fail when it exists. The shell makes the file
# with O_EXCL (set -C). "mkdir" is not a safe lock: with the uutils mkdir
# 0.10.0 of Ubuntu 26.04, 2 or 3 of 3 processes made the same folder with
# exit code 0 in 85 of 600 tries. GNU mkdir 9.4, "ln -s" and "set -C" gave
# 0 of 600 (measured 2026-12-21).
take() { (set -C; : >"$1") 2>/dev/null; }

# work FILE...: take the next file that no worker took, run it, and print
# its output. The test-steps files take the longest time, so they go first. On
# TERM, a worker stops its test file, waits for its end, and ends. A test
# file stops its processes and deletes its folder on TERM.
work() {
  child=
  stopped=
  trap 'stopped=1; [ -z "$child" ] || kill "$child" 2>/dev/null' TERM
  for turn in first rest; do
    i=0
    for t in "$@"; do
      i=$((i + 1))
      case $turn:${t##*/} in
        first:test-steps*.sh | rest:*) ;;
        *) continue ;;
      esac
      [ -z "$stopped" ] || return 0
      take "$tmp/$i.take" || continue
      ROOT=$root sh "$t" >"$tmp/$i.out" 2>&1 &
      child=$!
      # A TERM before the line above found no child.
      [ -z "$stopped" ] || kill "$child" 2>/dev/null
      rc=0
      wait "$child" || rc=$?
      # A TERM ends "wait" before the test file ends.
      while kill -0 "$child" 2>/dev/null; do wait "$child"; done
      child=
      [ -z "$stopped" ] || return 0
      # One worker prints at a time, so the lines of two files do not mix.
      while ! take "$tmp/print"; do sleep 0.1; done
      echo "== ${t##*/}"
      cat "$tmp/$i.out"
      rm -f "$tmp/print"
      echo "$rc" >"$tmp/$i.rc"
    done
  done
}

j=0
while [ "$j" -lt "$jobs" ] && [ -z "$status" ]; do
  j=$((j + 1))
  work "$@" &
  workers="$workers $!"
done
# A signal between the start of a worker and its line in the list.
[ -z "$status" ] || stop "$status"
for p in $workers; do
  while kill -0 "$p" 2>/dev/null; do wait "$p"; done
done
if [ -n "$status" ]; then
  tidy
  exit "$status"
fi
fail=0
i=0
for t in "$@"; do
  i=$((i + 1))
  # A file with no exit code did not end: its worker stopped.
  rc=$(cat "$tmp/$i.rc" 2>/dev/null) || rc=none
  if [ "$rc" != 0 ]; then
    echo "failed: ${t##*/}"
    fail=1
  fi
done
tidy
# A signal can come after the check above.
exit "${status:-$fail}"
