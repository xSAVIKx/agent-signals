#!/bin/sh
# Tests tools/test-agent-kit.sh with small test files: the exit code, the
# output, KIT_TEST_JOBS, KIT_TEST_SHARD, and the stop on TERM.
# Run: sh tools/test-kit-runner.sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
runner=$root/tools/test-agent-kit.sh
d=$(mktemp -d) || exit 1
known="test-steps-watch.sh test-steps-kinds.sh test-trace.sh test-steps-faults.sh test-prompt.sh"
mkdir "$d/tmp"
clean() {
  for f in $known; do rm -f "$d/$f"; done
  rm -f "$d/a.sh" "$d/b.sh" "$d/bad.sh" "$d/test-steps.sh" "$d/slow.sh" "$d/out" "$d/slow.pid" "$d/order" "$d/pids.sh" "$d/pids" "$d/parts"
  rmdir "$d/tmp" "$d"
}
# p is the runner in the background. A signal to this test stops it, and
# the runner stops its test files.
p=
halt() {
  if [ -n "$p" ]; then kill "$p" 2>/dev/null; wait "$p"; fi
  exit "$1"
}
trap clean EXIT
trap 'halt 130' INT
trap 'halt 143' TERM
fail=0
check() {
  if [ "$2" = "$3" ]; then echo "pass: $1"; else echo "fail: $1: got '$2', want '$3'"; fail=1; fi
}
cat >"$d/a.sh" <<EOF
echo a >>"$d/order"
echo "pass: a1"; sleep 1; echo "pass: a2"
EOF
cat >"$d/b.sh" <<EOF
echo b >>"$d/order"
echo "pass: b1"; sleep 1; echo "pass: b2"
EOF
echo 'echo "fail: bad: x"; exit 1' >"$d/bad.sh"
echo "echo steps >>'$d/order'; echo 'pass: steps'" >"$d/test-steps.sh"
cat >"$d/slow.sh" <<EOF
echo \$\$ >"$d/slow.pid"
trap 'exit 143' TERM
n=0
while [ "\$n" -lt 200 ]; do sleep 0.1; n=\$((n + 1)); done
EOF

# run JOBS SHARD FILE...: the runner, with its temp folder in $d/tmp.
run() {
  j=$1 s=$2
  shift 2
  : >"$d/order"
  TMPDIR=$d/tmp KIT_TEST_JOBS=$j KIT_TEST_SHARD=$s sh "$runner" "$@" >"$d/out" 2>&1
}
lines() { tr '\n' '|' <"$d/out"; }

run 1 "" "$d/a.sh" "$d/b.sh"
check "one job: exit 0" "$?" 0
check "one job: the output" "$(lines)" "== a.sh|pass: a1|pass: a2|== b.sh|pass: b1|pass: b2|"
run 2 "" "$d/a.sh" "$d/b.sh"
check "two jobs: exit 0" "$?" 0
case $(lines) in
  "== a.sh|pass: a1|pass: a2|== b.sh|pass: b1|pass: b2|" | "== b.sh|pass: b1|pass: b2|== a.sh|pass: a1|pass: a2|")
    echo "pass: two jobs: the lines of two files do not mix" ;;
  *) echo "fail: two jobs: the lines of two files do not mix: $(lines)"; fail=1 ;;
esac
run 2 "" "$d/a.sh" "$d/bad.sh" "$d/b.sh"
check "two jobs: a failed file gives exit 1" "$?" 1
check "two jobs: the last line names the failed file" "$(tail -n 1 "$d/out")" "failed: bad.sh"
check "two jobs: each file ran" "$(grep -c '^== ' "$d/out")" 3
run 1 "" "$d/bad.sh" "$d/a.sh"
check "one job: a failed file gives exit 1" "$?" 1
run 2 "2/2" "$d/a.sh" "$d/b.sh"
check "a shard runs only its files" "$(lines)" "== b.sh|pass: b1|pass: b2|"
# The parts of a list with slow and fast files: each file is in one part,
# and the slowest file runs first.
for f in $known; do echo "echo $f >>'$d/order'" >"$d/$f"; done
: >"$d/parts"
for s in 1/3 2/3 3/3; do
  run 1 "$s" "$d/test-prompt.sh" "$d/a.sh" "$d/test-trace.sh" "$d/b.sh" "$d/test-steps-faults.sh" "$d/test-steps-kinds.sh" "$d/test-steps-watch.sh"
  check "part $s: exit 0" "$?" 0
  [ "$s" != 1/3 ] || check "the slowest file runs first" "$(head -n 1 "$d/order")" "test-steps-watch.sh"
  check "part $s holds one of the three slowest files" "$(grep -Ec 'watch|kinds|trace' "$d/order")" 1
  cat "$d/order" >>"$d/parts"
done
check "each file is in one part" "$(sort "$d/parts" | tr '\n' ' ')" "a b $(printf '%s\n' $known | sort | tr '\n' ' ')"
run 2 "" "$d/a.sh" "$d/b.sh" "$d/test-steps.sh"
check "three files on two jobs: exit 0" "$?" 0
check "three files on two jobs: each file ran one time" "$(sort "$d/order" | tr '\n' ' ')" "a b steps "
check "test-steps.sh does not start last" "$(tail -n 1 "$d/order" | grep -c steps)" 0
run x "" "$d/a.sh"
check "a bad KIT_TEST_JOBS is bad use" "$?" 2

# TERM stops the test file, and the runner leaves nothing.
TMPDIR=$d/tmp KIT_TEST_JOBS=2 KIT_TEST_SHARD="" sh "$runner" "$d/slow.sh" >"$d/out" 2>&1 &
p=$!
n=0
while [ ! -s "$d/slow.pid" ] && [ "$n" -lt 100 ]; do sleep 0.1; n=$((n + 1)); done
slow=$(cat "$d/slow.pid" 2>/dev/null)
if [ -n "$slow" ] && kill -0 "$slow" 2>/dev/null; then echo "pass: TERM: the test file runs before"; else echo "fail: TERM: the test file runs before: pid '$slow'"; fail=1; fi
kill "$p"
wait "$p"
check "TERM: exit 143" "$?" 143
p=
if [ -n "$slow" ] && kill -0 "$slow" 2>/dev/null; then echo "fail: TERM: the test file stops: it runs"; fail=1; else echo "pass: TERM: the test file stops"; fi

# A TERM at different times after the start, also before a worker knows its
# test file: no test file runs on. Each file writes its pid at its start.
cat >"$d/pids.sh" <<EOF
echo \$\$ >>"$d/pids"
trap 'exit 143' TERM
n=0
while [ "\$n" -lt 100 ]; do sleep 0.1; n=\$((n + 1)); done
EOF
: >"$d/pids"
bad=
for wait_s in 0 0.01 0.02 0.03 0.04 0.05 0.06 0.08 0.1 0.15; do
  TMPDIR=$d/tmp KIT_TEST_JOBS=3 KIT_TEST_SHARD="" sh "$runner" "$d/pids.sh" "$d/pids.sh" "$d/pids.sh" >"$d/out" 2>&1 &
  p=$!
  sleep "$wait_s"
  kill "$p"
  wait "$p"
  p=
  # Now, and not after the last try: a test file ends after 10 s.
  while read -r q; do
    if kill -0 "$q" 2>/dev/null; then bad="$bad $q"; kill "$q"; fi
  done <"$d/pids"
  : >"$d/pids"
done
check "TERM at 10 different times: no test file runs on" "$bad" ""
check "the runner leaves no temp file" "$(find "$d/tmp" -mindepth 1 | wc -l | tr -d ' ')" 0
exit "$fail"
