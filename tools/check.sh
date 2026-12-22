#!/bin/sh
# Run the checks of the CI workflow (.github/workflows/ci.yml) with one
# command, some of them at the same time. Use it before a commit.
# Run: sh tools/check.sh [NAME ...]
#      sh tools/check.sh --list
# CHECK_JOBS=N runs N checks at the same time (the default is 4).
#
# Before the checks go-library and python-library, the script runs the two sync
# scripts, so go/data and the data of the Python library match the corpus.
# Commit those files too. Do not run the script two times at the same time in
# one checkout: the second run writes these copies again. Each check
# prints one line: "ok", "skip" with the missing tool, or "FAIL". The output
# of a failed check comes at the end.
#
# Only one test of the agent kit is here, the one that reads the corpus: all
# of them take many minutes. For a change in probes/agent or in its tests, run
# tools/test-agent-kit.sh too.
# Exit status: 0 when no check failed, 1 when one failed, 2 for a bad name.
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root" || exit 1

names() {
  # The slow checks go first.
  echo shellcheck
  echo go-tools
  echo go-library
  echo validate
  echo site
  echo python-library
  echo python-compile
  echo markdown-links
  echo driver
  echo orchestrator-self-test
  echo kit-regexes
  # Each test script of tools/ is a check, so a new one is here at once. The
  # tests of the kit are the exception.
  for f in tools/test-*.sh tools/test-*.py; do
    f=${f#tools/}
    case $f in
      test-agent-kit.sh | test-kit-runner.sh | test-shells.sh | test-orchestrator.sh | test-guided-step.sh) ;;
      *) echo "${f%.*}" ;;
    esac
  done
}

# need TOOL: exit 77, the status of a skip, when TOOL is not there.
need() { command -v "$1" >/dev/null 2>&1 || { echo "no $1"; exit 77; }; }

# go_module DIR: the checks of one Go module.
go_module() {
  need go
  cd "$1" || exit 1
  out=$("$(go env GOROOT)/bin/gofmt" -l .) || exit 1
  [ -z "$out" ] || { echo "gofmt: $out"; exit 1; }
  go vet ./... && go test -count=1 ./...
}

# one NAME: run one check in this shell.
one() {
  case $1 in
    go-tools) go_module tools ;;
    go-library) go_module go ;;
    validate) need go; cd tools && go run ./cmd/validate .. ;;
    site) need go; cd tools && go run ./cmd/site -root .. -out "$CHECK_TMP/site" ;;
    python-library)
      need uv
      PYTHONPATH=python/src uv run -q --no-project --with 'pytest>=7' --with 'PyYAML>=6.0' \
        python -B -m pytest -q -p no:cacheprovider python
      ;;
    shellcheck)
      need shellcheck
      # One ShellCheck for each area, at the same time. A file alone gives
      # false warnings about the variables that a file it sources uses.
      rc=0
      pids=
      for area in probes scenarios tools/agent-kit-tests rest; do
        case $area in
          rest) set -- '*.sh' ':!probes' ':!scenarios' ':!tools/agent-kit-tests' ;;
          *) set -- "$area/*.sh" ;;
        esac
        # The kit tests are the slowest area. Two processes share them, and
        # each one also gets the libraries.
        split=
        [ "$area" != tools/agent-kit-tests ] || split='-n 8 -P 2'
        list=$CHECK_TMP/shellcheck.$(echo "$area" | tr / .)
        # shellcheck disable=SC2086
        {
          git ls-files -z "$@" >"$list" && [ -s "$list" ] || { echo "no file list for $area"; exit 1; }
          xargs -0 $split shellcheck --severity=warning \
            probes/agent/lib.sh tools/agent-kit-tests/*lib.sh <"$list"
        } &
        pids="$pids $!"
      done
      for p in $pids; do wait "$p" || rc=1; done
      return "$rc"
      ;;
    python-compile)
      git ls-files -z '*.py' |
        xargs -0 python3 -I -X pycache_prefix="$CHECK_TMP/pycache" -m py_compile
      ;;
    markdown-links) python3 -I tools/check-links.py ;;
    driver)
      need uv
      need tmux
      uv run -q --no-project --python 3.12 --with pyte==0.8.2 --with wcwidth==0.9.4 \
        python -B -m unittest discover -s scenarios/tests
      ;;
    # The one kit test that reads the corpus screens.
    kit-regexes) sh tools/test-agent-kit.sh tools/agent-kit-tests/test-core-plan.sh ;;
    orchestrator-self-test) sh tools/test-orchestrator.sh --self-test ;;
    *) if [ -f "tools/$1.sh" ]; then sh "tools/$1.sh"; else python3 -I "tools/$1.py"; fi ;;
  esac
}

case ${1:-} in
  --list) names; exit 0 ;;
  --one)
    # The script calls itself with --one for each check.
    start=$(date +%s)
    (one "$2") >"$CHECK_TMP/$2.log" 2>&1
    rc=$?
    took=$(($(date +%s) - start))
    case $rc in
      0) echo "ok    $2 (${took} s)" ;;
      77) echo "skip  $2: $(tail -n 1 "$CHECK_TMP/$2.log")" ;;
      *) echo "FAIL  $2 (${took} s)"; echo "$2" >>"$CHECK_TMP/failed" ;;
    esac
    exit 0
    ;;
esac

known=$(names)
for n in "$@"; do
  echo "$known" | grep -qxF -- "$n" || { echo "no check with the name $n. Run: sh tools/check.sh --list" >&2; exit 2; }
done
jobs=${CHECK_JOBS:-4}
case $jobs in
  [1-9] | [1-9][0-9]) ;;
  *) echo "bad CHECK_JOBS: $jobs" >&2; exit 2 ;;
esac
CHECK_TMP=$(mktemp -d) || exit 1
export CHECK_TMP

# tree PID: PID and each process below it, the parent before its children.
tree() {
  echo "$1"
  for child in $(ps -e -o pid= -o ppid= | awk -v p="$1" '$2 == p { print $1 }'); do tree "$child"; done
}
# stop STATUS: stop the checks that run, wait for their end, and exit.
runner=
stop() {
  trap '' INT TERM
  if [ -n "$runner" ]; then
    left=$(tree "$runner")
    sig=TERM
    n=0
    while [ -n "$left" ] && [ "$n" -lt 100 ]; do
      [ "$n" -lt 50 ] || sig=KILL
      now=
      for p in $left; do kill -s "$sig" "$p" 2>/dev/null && now="$now $p"; done
      left=$now
      [ -z "$left" ] || sleep 0.1
      n=$((n + 1))
    done
  fi
  exit "$1"
}
trap 'rm -rf "$CHECK_TMP"' EXIT
trap 'stop 130' INT
trap 'stop 143' TERM

case " $* " in
  '  ' | *' go-library '* | *' python-library '*)
    for s in sync-go-data sync-python-data; do
      sh "tools/$s.sh" >"$CHECK_TMP/$s.log" 2>&1 || { cat "$CHECK_TMP/$s.log"; echo "FAIL  $s"; exit 1; }
    done
    ;;
esac
# The checks run in the background, so that a signal reaches this script at
# once.
if [ "$#" -gt 0 ]; then printf '%s\n' "$@"; else echo "$known"; fi >"$CHECK_TMP/names"
# The temporary files of the checks go below CHECK_TMP. So nothing stays when a
# signal stops a check that then cannot remove its own.
mkdir "$CHECK_TMP/tmp" || exit 1
TMPDIR=$CHECK_TMP/tmp xargs -n 1 -P "$jobs" sh tools/check.sh --one <"$CHECK_TMP/names" &
runner=$!
wait "$runner"
rc=$?
runner=
# A worker exits 0 also when its check failed.
[ "$rc" -eq 0 ] || echo "FAIL  xargs did not run all checks (exit $rc)"
if [ -f "$CHECK_TMP/failed" ]; then
  while read -r n; do
    echo
    lines=$(wc -l <"$CHECK_TMP/$n.log")
    echo "== $n (the last 100 of $((lines)) lines)"
    tail -n 100 "$CHECK_TMP/$n.log"
  done <"$CHECK_TMP/failed"
  exit 1
fi
[ "$rc" -eq 0 ]
