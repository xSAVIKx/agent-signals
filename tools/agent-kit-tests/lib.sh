# shellcheck shell=sh
# Helpers for the agent kit tests. A test file starts with:
#   . "$ROOT/tools/agent-kit-tests/lib.sh"
# Each test gets a new folder in $T, which the EXIT trap deletes.
set -u
: "${ROOT:=$(cd "$(dirname "$0")/../.." && pwd)}"
# kit ARGS: run the agent kit of this checkout.
kit() { sh "$ROOT/probes/agent/kit.sh" "$@"; }
T=$(mktemp -d)
# The work folders stay in RUN/work, also in a temp folder
# (kit_work_root in probes/agent/lib.sh).
export AGENT_SIGNALS_WORK=in-run
# A folder under $T is not in a git work tree, so a run folder there passes
# the checks of kit start.
_fail=0
# _left: the pids of the processes whose command line names $T, other than
# this shell and the ps pipeline. A daemon of an agent (the Codex app-server,
# fact 067) can outlive its session and keep its test home.
_left() {
  # The folder goes through the environment: an argument of awk would put
  # $T into the command line of awk, and ps can see awk (macOS).
  ps -A -o pid= -o args= 2>/dev/null | LEFT_DIR="$T/" awk -v me="$$" 'index($0, ENVIRON["LEFT_DIR"]) && $1 != me { print $1 }'
}
# _cleanup: stop the background pids of the test and each process that still
# names $T, delete $T, and fail the test when a process stayed.
_cleanup() {
  _rc=$?
  [ -f "$T/.pids" ] && while read -r p; do kill "$p" 2>/dev/null; done <"$T/.pids"
  # A stopped background pid can take a moment to end.
  _n=0
  _stay=$(_left)
  while [ -n "$_stay" ] && [ "$_n" -lt 30 ]; do
    sleep 0.1
    _n=$((_n + 1))
    _stay=$(_left)
  done
  if [ -n "$_stay" ]; then
    echo "fail: a process of the test stayed after the test: $(echo $_stay | wc -w | tr -d ' ')"
    ps -o pid= -o args= -p "$(echo $_stay | tr ' ' ',')" 2>/dev/null | cut -c1-160 | sed 's/^/  left: /'
    for p in $_stay; do kill "$p" 2>/dev/null; done
    sleep 1
    for p in $_stay; do kill -9 "$p" 2>/dev/null; done
    _rc=1
  fi
  rm -rf "$T"
  exit "$_rc"
}
trap _cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# bg_pid PID: kill PID when the test file ends.
bg_pid() { echo "$1" >>"$T/.pids"; }

pass() { echo "pass: $1"; }
fail() { echo "fail: $1: $2"; _fail=1; }

# expect_code NAME WANT GOT
expect_code() {
  if [ "$2" = "$3" ]; then pass "$1"; else fail "$1" "exit $3, want $2"; fi
}

# show_text: print the last 60 lines of the input below a "fail:" line. The
# log of a CI job then holds the cause of a failure that comes one time in
# many runs.
show_text() { tail -n 60 | cut -c1-200 | sed 's/^/  | /'; }

# expect_line NAME ERE FILE
expect_line() {
  if grep -Eq -- "$2" "$3"; then
    pass "$1"
  else
    fail "$1" "no line matches: $2"
    if [ -s "$3" ]; then show_text <"$3"; else echo "  | (no text in the file)"; fi
  fi
}

# expect_no_line NAME ERE FILE
expect_no_line() {
  if grep -Eq -- "$2" "$3"; then
    fail "$1" "a line matches: $2"
    grep -En -- "$2" "$3" | show_text
  else
    pass "$1"
  fi
}

done_tests() { exit "$_fail"; }
