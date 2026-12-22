# shellcheck shell=sh
# The terminal check: trace-cast.py (asciicast v2) and the recording of a
# traced tmux session in "kit session start".
. "$ROOT/tools/agent-kit-tests/lib.sh"
. "$ROOT/tools/agent-kit-tests/core-lib.sh"
. "$ROOT/tools/agent-kit-tests/steps-lib.sh"

cast=$ROOT/probes/agent/trace-cast.py
stub=$ROOT/tools/testdata/agent-kit/stub-agent.sh

# pids_run RUN: each pid of RUN/pids/ that still runs.
pids_run() {
  for f in "$1"/pids/*; do
    [ -f "$f" ] || continue
    p=$(basename "$f")
    kill -0 "$p" 2>/dev/null && echo "$p"
  done
}

# Unit: a character split over two writes stays whole.
printf '1700000000123\n' >"$T/t0"
{
  printf 'a\342\224'
  sleep 0.2
  printf '\200b'
} | python3 -I "$cast" --t0 "$T/t0" --out "$T/u.cast" --width 120 --height 40
expect_code "unit: trace-cast.py exits 0" 0 $?
want='{"version": 2, "width": 120, "height": 40, "timestamp": 1700000000, "env": {"TERM": "xterm-256color"}}'
if [ "$(head -n 1 "$T/u.cast")" = "$want" ]; then pass "unit: the header"; else fail "unit: the header" "$(head -n 1 "$T/u.cast")"; fi
text=$(python3 -I -c '
import json, sys
ev = [json.loads(l) for l in open(sys.argv[1], encoding="utf-8")][1:]
assert all(e[1] == "o" for e in ev)
sys.stdout.write("".join(e[2] for e in ev))' "$T/u.cast")
if [ "$text" = "a─b" ]; then pass "unit: the joined text is a─b"; else fail "unit: the joined text is a─b" "$text"; fi
# A second run on the same file adds no second header.
printf 'c' | python3 -I "$cast" --t0 "$T/t0" --out "$T/u.cast" --width 120 --height 40
n=$(grep -c '"version"' "$T/u.cast")
if [ "$n" = 1 ]; then pass "unit: a second run adds no header"; else fail "unit: a second run adds no header" "$n headers"; fi

# An incomplete character at the end becomes U+FFFD.
printf 'x\342\224' | python3 -I "$cast" --t0 "$T/t0" --out "$T/e.cast" --width 120 --height 40
last=$(tail -n 1 "$T/e.cast" | python3 -I -c 'import json,sys; sys.stdout.write(json.loads(sys.stdin.read())[2])')
if [ "$last" = "$(printf '\357\277\275')" ]; then pass "unit: an incomplete end gives U+FFFD"; else fail "unit: an incomplete end gives U+FFFD" "$last"; fi

# A write to the cast fails after the open (/dev/full): exit 1 and the
# --failed file.
if [ -w /dev/full ]; then
  printf 'abc' | python3 -I "$cast" --t0 "$T/t0" --out /dev/full --failed "$T/full.failed" --width 120 --height 40 2>"$T/full.err"
  expect_code "unit: a failed write exits 1" 1 $?
  if [ -e "$T/full.failed" ]; then pass "unit: a failed write makes the --failed file"; else fail "unit: a failed write makes the --failed file" "no file"; fi
  expect_line "unit: a failed write gives one stderr line" 'a write to the cast failed' "$T/full.err"
else
  echo "skip: unit: /dev/full is missing"
fi
# A good run makes no --failed file.
printf 'd' | python3 -I "$cast" --t0 "$T/t0" --out "$T/g.cast" --failed "$T/g.failed" --width 120 --height 40
expect_code "unit: a good run exits 0" 0 $?
if [ ! -e "$T/g.failed" ]; then pass "unit: a good run makes no --failed file"; else fail "unit: a good run makes no --failed file" "file exists"; fi

# --pid-file holds the pid of the recorder and a newline.
python3 -I "$cast" --t0 "$T/t0" --out "$T/p.cast" --pid-file "$T/p.pid" --width 120 --height 40 </dev/null &
_pp=$!
wait "$_pp"
expect_code "unit: a run with --pid-file exits 0" 0 $?
if [ "$(cat "$T/p.pid")" = "$_pp" ]; then pass "unit: --pid-file holds the pid of the recorder"; else fail "unit: --pid-file holds the pid of the recorder" "$(cat "$T/p.pid") / $_pp"; fi

# rec_gone FILE: pass when the pid in FILE (recorder.pid) does not run.
rec_gone() {
  _rp=$(cat "$1" 2>/dev/null)
  if [ -z "$_rp" ]; then
    fail "$2" "no pid in $1"
  elif kill -0 "$_rp" 2>/dev/null; then
    fail "$2" "pid $_rp runs"
  else
    pass "$2"
  fi
}

if ! command -v tmux >/dev/null 2>&1; then
  echo "skip: tmux is not installed"
  done_tests
fi

mkdir -m 700 "$T/run1"
raw=$T/raw
mkdir -m 0700 "$raw"
python3 -I -c 'import time; print(time.time_ns() // 1000000)' >"$raw/t0"

# Session: the stub on tmux with KIT_TRACE. A subshell sets the variables
# for one call only: macOS sh keeps a variable that is set before a
# function call.
export AGENT_SIGNALS_RUN="$T/run1"
(KIT_TRACE=$raw; KIT_TRACE_CHECKS=; export KIT_TRACE KIT_TRACE_CHECKS
 kit session start s1 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
expect_code "session: start exits 0" 0 $?
kit session wait s1 'stub idle' 30 >"$T/o" 2>&1
expect_code "session: wait for idle" 0 $?
sdir=$T/run1/sessions/s1
agent_pid=$(awk -F '\t' '$1 == "s1" { print $4 }' "$raw/sessions.tsv")
if [ -n "$agent_pid" ] && [ "$(cat "$sdir/pid")" = "$agent_pid" ]; then
  pass "session: the pid file equals the AGENT_PID of sessions.tsv"
else
  fail "session: the pid file equals the AGENT_PID of sessions.tsv" "$(cat "$sdir/pid") / $agent_pid"
fi
# The pane pid is the agent pid: the gate loop ended with exec.
if [ -e "$(dirname "$(cat "$sdir/socket")")/gate" ]; then pass "session: the gate exists"; else fail "session: the gate exists" "no file"; fi
cp "$sdir/recorder.pid" "$T/s1.rec.pid" 2>/dev/null
# The recorder is in RUN/pids/, so the checks of the run and "stop --all"
# see it.
_rp=$(cat "$T/s1.rec.pid" 2>/dev/null)
if [ -n "$_rp" ] && [ "$(cut -f1 "$T/run1/pids/$_rp" 2>/dev/null)" = "recorder s1" ]; then
  pass "session: the recorder pid is in RUN/pids"
else
  fail "session: the recorder pid is in RUN/pids" "no file $T/run1/pids/$_rp"
fi
kit session stop s1 --keep >"$T/o" 2>&1
expect_code "session: stop --keep exits 0" 0 $?
rec_gone "$T/s1.rec.pid" "session: no recorder stays after stop"
if [ -n "$_rp" ] && [ ! -e "$T/run1/pids/$_rp" ]; then pass "session: stop removes the recorder pid file"; else fail "session: stop removes the recorder pid file" "file stays"; fi
if grep -q 'stub idle' "$raw/terminal.cast"; then pass "session: the cast holds stub idle"; else fail "session: the cast holds stub idle" "$(head -c 300 "$raw/terminal.cast")"; fi
# A second start of the same session (resume) continues the same file.
(KIT_TRACE=$raw; KIT_TRACE_CHECKS=terminal,network; export KIT_TRACE KIT_TRACE_CHECKS
 kit session start s1 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
expect_code "session: the second start exits 0" 0 $?
kit session wait s1 'stub idle' 30 >"$T/o" 2>&1
expect_code "session: the second wait for idle" 0 $?
cp "$sdir/recorder.pid" "$T/s1b.rec.pid" 2>/dev/null
kit session stop s1 >"$T/o" 2>&1
expect_code "session: the second stop exits 0" 0 $?
rec_gone "$T/s1b.rec.pid" "session: no recorder stays after the second stop"
n=$(grep -c '"version"' "$raw/terminal.cast")
if [ "$n" = 1 ]; then pass "session: one header line after a second start"; else fail "session: one header line after a second start" "$n headers"; fi
n=$(grep -c 'stub idle' "$raw/terminal.cast")
if [ "$n" -ge 2 ]; then pass "session: the second start adds events"; else fail "session: the second start adds events" "$n"; fi

# sock_gone NAME TEXT: a failed start leaves no socket folder.
sock_gone() {
  _s=$(cat "$T/run1/sessions/$1/socket" 2>/dev/null)
  if [ -n "$_s" ] && [ ! -e "$(dirname "$_s")" ]; then pass "$2"; else fail "$2" "${_s:-no socket file}"; fi
}

# The cast cannot be opened (a folder): the recorder is not ready, the
# start exits 1, and no pid of the run stays.
mkdir "$T/raw-bad"
cp "$raw/t0" "$T/raw-bad/t0"
mkdir "$T/raw-bad/terminal.cast"
(KIT_TRACE=$T/raw-bad; KIT_TRACE_CHECKS=; KIT_TRACE_GATE_TURNS=6; export KIT_TRACE KIT_TRACE_CHECKS KIT_TRACE_GATE_TURNS
 kit session start s7 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
expect_code "no recorder: start exits 1" 1 $?
expect_line "no recorder: the reason" 'the recorder did not start|the gate wait ended' "$T/o"
left=$(pids_run "$T/run1")
if [ -z "$left" ]; then pass "no recorder: no pid of the run stays"; else fail "no recorder: no pid of the run stays" "$left"; fi
sock_gone s7 "no recorder: no socket folder stays"

# The recorder fails after the start: a file size limit (ulimit -f) of the
# server lets the recorder open the cast and make "ready", but the first
# event is too large. The agent continues to run, and "stop" appends
# "terminal<tab>recorder-failed" to skipped.tsv. The stop runs with no
# KIT_TRACE.
mkdir -m 0700 "$T/raw-full"
cp "$raw/t0" "$T/raw-full/t0"
# The cast is filled to the limit, so the recorder writes no header.
pad='import sys
f = open(sys.argv[1], "ab", buffering=0)
try:
    while True:
        f.write(b"x" * 512)
except OSError:
    pass'
if (ulimit -f 64) 2>/dev/null; then
  (ulimit -f 64; python3 -I -c "$pad" "$T/raw-full/terminal.cast")
  (KIT_TRACE=$T/raw-full; KIT_TRACE_CHECKS=; export KIT_TRACE KIT_TRACE_CHECKS
   ulimit -f 64
   kit session start s8 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
  expect_code "recorder fails: start exits 0" 0 $?
  kit session wait s8 'stub idle' 30 >"$T/o" 2>&1
  expect_code "recorder fails: the agent runs" 0 $?
  _n=0
  while [ ! -e "$T/run1/sessions/s8/recorder-failed" ] && [ "$_n" -lt 100 ]; do
    sleep 0.05
    _n=$((_n + 1))
  done
  if [ -e "$T/run1/sessions/s8/recorder-failed" ]; then pass "recorder fails: the recorder-failed file"; else fail "recorder fails: the recorder-failed file" "no file"; fi
  cp "$T/run1/sessions/s8/recorder.pid" "$T/s8.rec.pid" 2>/dev/null
  # The stop runs with no KIT_TRACE: it reads the trace folder from the
  # state folder of the session.
  (unset KIT_TRACE
   kit session stop s8) >"$T/o" 2>&1
  expect_code "recorder fails: stop with no KIT_TRACE exits 0" 0 $?
  rec_gone "$T/s8.rec.pid" "recorder fails: no recorder stays after stop"
  if [ -f "$T/raw-full/skipped.tsv" ]; then
    expect_line "recorder fails: the skip line" '^terminal	recorder-failed$' "$T/raw-full/skipped.tsv"
  else
    fail "recorder fails: the skip line" "no skipped.tsv"
  fi
  left=$(pids_run "$T/run1")
  if [ -z "$left" ]; then pass "recorder fails: no pid of the run stays"; else fail "recorder fails: no pid of the run stays" "$left"; fi
else
  echo "skip: recorder fails: ulimit -f is not supported"
fi

# A run folder with a space in its path.
mkdir -m 700 "$T/run with space"
raws=$T/raw\ s
mkdir -m 0700 "$raws"
cp "$raw/t0" "$raws/t0"
(AGENT_SIGNALS_RUN="$T/run with space"; KIT_TRACE=$raws; KIT_TRACE_CHECKS=; export AGENT_SIGNALS_RUN KIT_TRACE KIT_TRACE_CHECKS
 kit session start s6 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
expect_code "space: start exits 0" 0 $?
(AGENT_SIGNALS_RUN="$T/run with space"; export AGENT_SIGNALS_RUN
 kit session wait s6 'stub idle' 30) >"$T/o" 2>&1
expect_code "space: the agent started and shows idle" 0 $?
sp_pid=$(cat "$T/run with space/sessions/s6/pid")
sp_want=$(awk -F '\t' '$1 == "s6" { print $4 }' "$raws/sessions.tsv")
if [ -n "$sp_pid" ] && [ "$sp_pid" = "$sp_want" ]; then pass "space: the pid matches"; else fail "space: the pid matches" "$sp_pid / $sp_want"; fi
(AGENT_SIGNALS_RUN="$T/run with space"; export AGENT_SIGNALS_RUN
 kit session stop s6) >"$T/o" 2>&1
expect_code "space: stop exits 0" 0 $?
if grep -q 'stub idle' "$raws/terminal.cast"; then pass "space: the cast holds stub idle"; else fail "space: the cast holds stub idle" "no text"; fi

# A run folder and a trace folder with a single quote, a "#" (a format of
# tmux) and a "$" in the path. The pipe-pane command quotes each path.
rq="$T/run it's #{S} \$HOME"
mkdir -m 700 "$rq"
rawq="$T/raw it's #S"
mkdir -m 0700 "$rawq"
cp "$raw/t0" "$rawq/t0"
(AGENT_SIGNALS_RUN=$rq; KIT_TRACE=$rawq; KIT_TRACE_CHECKS=; export AGENT_SIGNALS_RUN KIT_TRACE KIT_TRACE_CHECKS
 kit session start s9 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
expect_code "quote: start exits 0" 0 $?
(AGENT_SIGNALS_RUN=$rq; export AGENT_SIGNALS_RUN
 kit session wait s9 'stub idle' 30) >"$T/o" 2>&1
expect_code "quote: the agent started and shows idle" 0 $?
cp "$rq/sessions/s9/recorder.pid" "$T/s9.rec.pid" 2>/dev/null
(AGENT_SIGNALS_RUN=$rq; export AGENT_SIGNALS_RUN
 kit session stop s9) >"$T/o" 2>&1
expect_code "quote: stop exits 0" 0 $?
rec_gone "$T/s9.rec.pid" "quote: no recorder stays after stop"
if grep -q 'stub idle' "$rawq/terminal.cast" 2>/dev/null; then pass "quote: the cast holds stub idle"; else fail "quote: the cast holds stub idle" "no text"; fi
if [ -e "$rq/sessions/s9/ready" ]; then pass "quote: the recorder made the ready file"; else fail "quote: the recorder made the ready file" "no file"; fi

# KIT_TRACE_CHECKS=network: no cast and no gate wait.
rm -f "$raw/terminal.cast"
(KIT_TRACE=$raw; KIT_TRACE_CHECKS=network; export KIT_TRACE KIT_TRACE_CHECKS
 kit session start s2 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
expect_code "network only: start exits 0" 0 $?
kit session wait s2 'stub idle' 30 >"$T/o" 2>&1
expect_code "network only: wait for idle" 0 $?
sock=$(cat "$T/run1/sessions/s2/socket")
pane=$(tmux -S "$sock" display -p -t kit '#{pane_start_command}' 2>/dev/null)
kit session stop s2 >"$T/o" 2>&1
if [ ! -e "$raw/terminal.cast" ]; then pass "network only: no cast file"; else fail "network only: no cast file" "file exists"; fi
case $pane in
  *"set -C"*) fail "network only: no gate wait in the pane command" "$pane" ;;
  *) pass "network only: no gate wait in the pane command" ;;
esac

# A tmux wrapper: WRAP_MODE=fail makes pipe-pane fail. WRAP_MODE=slow
# starts pipe-pane only after the pane gave up at the gate (exit 125).
# WRAP_MODE=blind is the same, but tmux gives no exit status and accepts
# pipe-pane for the dead pane. This gives the failure of Probes run
# 51080754647 (ubuntu-22.04-arm), where "start" passed with no agent. A
# fixed delay of 1 s was not sufficient on ubuntu-slim: the pane was not
# always dead at that time, and the start gave a different reason.
real_tmux=$(command -v tmux)
mkdir "$T/wrap"
cat >"$T/wrap/tmux" <<WRAPEOF
#!/bin/sh
wsock=
[ "\$1" = -S ] && wsock=\$2
for a in "\$@"; do
  [ "\${WRAP_MODE:-}" = blind ] && [ "\$a" = '#{pane_dead_status}' ] && exit 0
  if [ "\$a" = pipe-pane ]; then
    [ "\${WRAP_MODE:-}" = fail ] && exit 1
    if [ "\${WRAP_MODE:-}" = blind ]; then
      ppid=\$("$real_tmux" -S "\$wsock" display -p -t kit '#{pane_pid}')
      i=0
      while kill -0 "\$ppid" 2>/dev/null && [ "\$i" -lt 600 ]; do
        sleep 0.05
        i=\$((i + 1))
      done
      for cmd in "\$@"; do :; done
      # The kit doubles each "#" for tmux.
      cmd=\$(printf '%s' "\$cmd" | sed 's/##/#/g')
      sh -c "\$cmd" </dev/null >/dev/null 2>&1 &
      exit 0
    fi
    if [ "\${WRAP_MODE:-}" = slow ]; then
      i=0
      while ds=\$("$real_tmux" -S "\$wsock" display -p -t kit '#{pane_dead_status}' 2>/dev/null)
        [ "\$ds" != 125 ] && [ "\$i" -lt 600 ]; do
        sleep 0.05
        i=\$((i + 1))
      done
    fi
    # WRAP_RC=FILE: write the exit code of pipe-pane to FILE.
    if [ -n "\${WRAP_RC:-}" ]; then
      "$real_tmux" "\$@"
      rc=\$?
      echo "\$rc" >"\$WRAP_RC"
      exit "\$rc"
    fi
  fi
done
exec "$real_tmux" "\$@"
WRAPEOF
chmod +x "$T/wrap/tmux"

# pipe-pane fails: the start exits 1, the server is stopped, no pid stays.
(PATH="$T/wrap:$PATH"; KIT_TRACE=$raw; KIT_TRACE_CHECKS=; WRAP_MODE=fail; export PATH KIT_TRACE KIT_TRACE_CHECKS WRAP_MODE
 kit session start s4 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
expect_code "pipe-pane fails: start exits 1" 1 $?
expect_line "pipe-pane fails: the reason" 'pipe-pane failed' "$T/o"
left=$(pids_run "$T/run1")
if [ -z "$left" ]; then pass "pipe-pane fails: no pid of the run stays"; else fail "pipe-pane fails: no pid of the run stays" "$left"; fi
sock_gone s4 "pipe-pane fails: no socket folder stays"

# pipe-pane fails with a fixture home: the fake model of the session stops
# too.
(PATH="$T/wrap:$PATH"; KIT_TRACE=$raw; KIT_TRACE_CHECKS=; WRAP_MODE=fail; export PATH KIT_TRACE KIT_TRACE_CHECKS WRAP_MODE
 kit session start s6 claude --via tmux --cmd "sh '$stub'" --home fixture) >"$T/o" 2>&1
expect_code "fixture, pipe-pane fails: start exits 1" 1 $?
left=$(pids_run "$T/run1")
if [ -z "$left" ]; then pass "fixture, pipe-pane fails: no pid of the run stays"; else fail "fixture, pipe-pane fails: no pid of the run stays" "$left"; fi
sock_gone s6 "fixture, pipe-pane fails: no socket folder stays"

# The gate wait ends before the recorder starts: the start exits 1.
(PATH="$T/wrap:$PATH"; KIT_TRACE=$raw; KIT_TRACE_CHECKS=; WRAP_MODE=slow; KIT_TRACE_GATE_TURNS=4; export PATH KIT_TRACE KIT_TRACE_CHECKS WRAP_MODE KIT_TRACE_GATE_TURNS
 kit session start s5 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
expect_code "gate timeout: start exits 1" 1 $?
# The pane takes the gate before it ends, so the reason is the same when
# tmux gives no exit status (Probes run 50969277761, ubuntu-slim).
expect_line "gate timeout: the reason" 'gate wait ended before the recorder started' "$T/o"
left=$(pids_run "$T/run1")
if [ -z "$left" ]; then pass "gate timeout: no pid of the run stays"; else fail "gate timeout: no pid of the run stays" "$left"; fi
sock_gone s5 "gate timeout: no socket folder stays"

# The same, but tmux says nothing about the dead pane. The start exits 1,
# because the pane took the gate.
(PATH="$T/wrap:$PATH"; KIT_TRACE=$raw; KIT_TRACE_CHECKS=; WRAP_MODE=blind; KIT_TRACE_GATE_TURNS=40; export PATH KIT_TRACE KIT_TRACE_CHECKS WRAP_MODE KIT_TRACE_GATE_TURNS
 kit session start s12 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
expect_code "gate timeout, no pane status: start exits 1" 1 $?
expect_line "gate timeout, no pane status: the reason" 'gate wait ended before the recorder started' "$T/o"
if [ ! -e "$T/run1/sessions/s12/pid" ]; then pass "gate timeout, no pane status: the agent did not run"; else fail "gate timeout, no pane status: the agent did not run" "a pid file exists"; fi
left=$(pids_run "$T/run1")
if [ -z "$left" ]; then pass "gate timeout, no pane status: no pid of the run stays"; else fail "gate timeout, no pane status: no pid of the run stays" "$left"; fi
sock_gone s12 "gate timeout, no pane status: no socket folder stays"

# The gate wait ends while pipe-pane works, but the recorder is slow to
# start: a python3 wrapper runs trace-cast.py only after the test makes
# the file "go", after the start ended. So the recorder cannot start in
# the wait, also on a slow machine. The start exits 1.
real_py=$(command -v python3)
mkdir "$T/slowpy"
cat >"$T/slowpy/python3" <<PYWEOF
#!/bin/sh
case "\$*" in
  *trace-cast.py*)
    i=0
    while [ ! -e '$T/slowpy/go' ] && [ "\$i" -lt 600 ]; do sleep 0.05; i=\$((i + 1)); done ;;
esac
exec "$real_py" "\$@"
PYWEOF
chmod +x "$T/slowpy/python3"
(PATH="$T/wrap:$T/slowpy:$PATH"; KIT_TRACE=$raw; KIT_TRACE_CHECKS=; KIT_TRACE_GATE_TURNS=4; WRAP_RC=$T/s10.rc; export PATH KIT_TRACE KIT_TRACE_CHECKS KIT_TRACE_GATE_TURNS WRAP_RC
 kit session start s10 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
expect_code "gate timeout, slow recorder: start exits 1" 1 $?
: >"$T/slowpy/go"
# "pipe-pane failed" is a correct reason only when pipe-pane failed.
why='gate wait ended before the recorder started'
[ "$(cat "$T/s10.rc" 2>/dev/null)" = 0 ] || why="$why|pipe-pane failed"
expect_line "gate timeout, slow recorder: the reason" "$why" "$T/o"
grep -Eq "$why" "$T/o" || sed 's/^/  /' "$T/o"
if [ ! -e "$T/run1/sessions/s10/pid" ]; then pass "gate timeout, slow recorder: the agent did not run"; else fail "gate timeout, slow recorder: the agent did not run" "a pid file exists"; fi
sock_gone s10 "gate timeout, slow recorder: no socket folder stays"
# The slow recorder starts after the start failed. It gets the end of its
# input and ends. On a slow machine the pane can give up at the gate
# before pipe-pane runs: then pipe-pane fails, and no recorder starts.
# WRAP_RC tells the two cases apart.
if [ "$(cat "$T/s10.rc" 2>/dev/null)" = 0 ]; then
  _n=0
  while [ ! -s "$T/run1/sessions/s10/recorder.pid" ] && [ "$_n" -lt 60 ]; do
    sleep 0.05
    _n=$((_n + 1))
  done
  if [ -s "$T/run1/sessions/s10/recorder.pid" ]; then pass "gate timeout, slow recorder: the recorder started late"; else fail "gate timeout, slow recorder: the recorder started late" "no recorder.pid"; fi
  _n=0
  while kill -0 "$(cat "$T/run1/sessions/s10/recorder.pid" 2>/dev/null)" 2>/dev/null && [ "$_n" -lt 60 ]; do
    sleep 0.05
    _n=$((_n + 1))
  done
  rec_gone "$T/run1/sessions/s10/recorder.pid" "gate timeout, slow recorder: the late recorder ends"
else
  echo "gate timeout, slow recorder: pipe-pane found the pane gone; no recorder starts"
fi
left=$(pids_run "$T/run1")
if [ -z "$left" ]; then pass "gate timeout, slow recorder: no pid of the run stays"; else fail "gate timeout, slow recorder: no pid of the run stays" "$left"; fi

# "kit session stop --all" stops the recorder by its pid in RUN/pids/.
(KIT_TRACE=$raw; KIT_TRACE_CHECKS=; export KIT_TRACE KIT_TRACE_CHECKS
 kit session start s11 stub --via tmux --cmd "sh '$stub'") >"$T/o" 2>&1
expect_code "stop --all: start exits 0" 0 $?
cp "$T/run1/sessions/s11/recorder.pid" "$T/s11.rec.pid" 2>/dev/null
kit session stop --all >"$T/o" 2>&1
expect_code "stop --all: exit 0" 0 $?
rec_gone "$T/s11.rec.pid" "stop --all: no recorder stays"
left=$(pids_run "$T/run1")
if [ -z "$left" ]; then pass "stop --all: no pid of the run stays"; else fail "stop --all: no pid of the run stays" "$left"; fi

# Step with the states: the first event comes before the idle state.
stub_set STUB_TRUST=yes
rm -f "$raw/terminal.cast" "$raw/states.tsv" "$raw/sessions.tsv"
(KIT_TRACE=$raw; KIT_TRACE_CHECKS=; export KIT_TRACE KIT_TRACE_CHECKS; kitx step "permission-claude@tmux") >"$T/step" 2>&1
expect_code "step: exits 0" 0 $?
t0=$(cat "$raw/t0")
idle=$(awk -F '\t' '$2 == "idle" { print $1; exit }' "$raw/states.tsv")
first=$(sed -n 2p "$raw/terminal.cast" | python3 -I -c 'import json,sys; print(json.loads(sys.stdin.read())[0])')
if [ -n "$idle" ] && [ -n "$first" ] && awk -v f="$first" -v i="$idle" -v t="$t0" 'BEGIN { exit !(f * 1000 < i - t) }'; then
  pass "step: the first event is before the idle state"
else
  fail "step: the first event is before the idle state" "first=$first idle=$idle t0=$t0"
fi

# pty: a skip line, no cast.
if have pty; then
  rm -f "$raw/terminal.cast" "$raw/skipped.tsv"
  (KIT_TRACE=$raw; KIT_TRACE_CHECKS=; export KIT_TRACE KIT_TRACE_CHECKS
   kit session start s3 stub --via pty --cmd "sh '$stub'") >"$T/o" 2>&1
  expect_code "pty: start exits 0" 0 $?
  kit session stop s3 >"$T/o" 2>&1
  expect_line "pty: the skip line" '^terminal	pty-not-yet$' "$raw/skipped.tsv"
  if [ ! -e "$raw/terminal.cast" ]; then pass "pty: no cast file"; else fail "pty: no cast file" "file exists"; fi
else
  echo "skip: pty: the backend tool is missing"
fi

# The scrub of a cast: trace-cast-scrub.py gives the scrub the text of each
# event, so that a path rule does not take an escape of the JSON line.
# Each output line must be valid JSON.
python3 -I -c '
import json, sys
lines = [
    {"version": 2, "width": 120, "height": 40, "timestamp": 1700000000},
    [0.1, "o", "Read \"/srv/work/proj/a.go\" ok"],
    [0.2, "o", "in /srv/x/y\u001b[0m ok\r\n"],
    [0.3, "o", "home /Users/alice/code/app/b.go\r\nnext\u0007 /work/shop/c.txt\tz"],
    [0.4, "o", "plain text, no path"],
    [0.5, "i", "\u001b[A"],
]
with open(sys.argv[1], "w", encoding="utf-8") as f:
    for x in lines:
        f.write(json.dumps(x, ensure_ascii=False) + "\n")
' "$T/raw.cast"
(
  SCRUB_HOME=/Users/alice SCRUB_USER=alice SCRUB_HOST=alice-box
  export SCRUB_HOME SCRUB_USER SCRUB_HOST
  python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$ROOT/tools/scrub.sh" "$T/raw.cast" "$T/clean.cast"
) >"$T/cs.log" 2>&1
expect_code "cast scrub: exit 0" 0 $?
if python3 -I -c '
import json, sys
rows = [json.loads(l) for l in open(sys.argv[1], encoding="utf-8")]
assert len(rows) == 6, len(rows)
assert rows[0] == {"version": 2, "width": 120, "height": 40, "timestamp": 1700000000}
assert all(isinstance(r, list) and len(r) == 3 for r in rows[1:])' "$T/clean.cast" 2>"$T/cs.err"; then
  pass "cast scrub: each line is valid JSON"
else
  fail "cast scrub: each line is valid JSON" "$(head -c 300 "$T/cs.err")"
fi
if python3 -I -c '
import json, sys
rows = [json.loads(l) for l in open(sys.argv[1], encoding="utf-8")]
t = [r[2] for r in rows[1:]]
assert t[0] == "Read \"/work/example\" ok", t[0]
assert t[1] == "in /work/example\u001b[0m ok\r\n", t[1]
assert t[2] == "home /work/example\r\nnext\u0007 /work/example\tz", t[2]
assert t[3] == "plain text, no path", t[3]
assert t[4] == "\u001b[A", t[4]
assert [r[:2] for r in rows[1:]] == [[0.1, "o"], [0.2, "o"], [0.3, "o"], [0.4, "o"], [0.5, "i"]]' "$T/clean.cast" 2>"$T/cs.err"; then
  pass "cast scrub: the paths are scrubbed, the escapes and the times stay"
else
  fail "cast scrub: the paths are scrubbed, the escapes and the times stay" "$(head -c 300 "$T/cs.err")"
fi
left=
for f in "$T"/.cast-scrub.*; do [ -e "$f" ] && left=1; done
if [ -n "$left" ]; then fail "cast scrub: no temp file stays" "a file stays"; else pass "cast scrub: no temp file stays"; fi
# A cut path "/…/TAIL" (--cut-name, --cut-end): in one event, split over
# two events, and with a color sequence inside. The cut paths that name
# no run folder and no session stay.
python3 -I -c '
import json, sys
lines = [
    {"version": 2, "width": 120, "height": 40, "timestamp": 1700000000},
    [0.1, "o", "cwd /…/agent-signals-run-x1/work/s1 ok"],
    [0.2, "o", "cwd /…/agent-signals-r"],
    [0.3, "o", "un-x2/work/s2 done"],
    [0.4, "o", "cwd /…/agent-signals-\u001b[1mrun-x3/s3\u001b[0m end"],
    [0.5, "o", "cwd /"],
    [0.6, "o", "…/agent-signals-run-x4/s4 z"],
    [0.7, "o", "keep /…/other/place q"],
    [0.8, "o", "sess /…/x/y/permission-claude-tmux w"],
]
with open(sys.argv[1], "w", encoding="utf-8") as f:
    for x in lines:
        f.write(json.dumps(x, ensure_ascii=False) + "\n")
' "$T/cut.cast"
printf '#!/bin/sh\ncat "$1"\n' >"$T/cat-scrub.sh"
python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/cat-scrub.sh" \
  --cut-name agent-signals-run- --cut-end permission-claude-tmux "$T/cut.cast" "$T/cut.out" >"$T/cut.err" 2>&1
expect_code "cut path: exit 0" 0 $?
if python3 -I -c '
import json, sys
rows = [json.loads(l) for l in open(sys.argv[1], encoding="utf-8")]
t = [r[2] for r in rows[1:]]
assert t[0] == "cwd /work/example/s1 ok", t[0]
assert t[1] + t[2] == "cwd /work/example/s2 done", (t[1], t[2])
assert t[3] == "cwd /work/example/s3\u001b[1m\u001b[0m end", t[3]
assert t[4] + t[5] == "cwd /work/example/s4 z", (t[4], t[5])
assert t[6] == "keep /…/other/place q", t[6]
assert t[7] == "sess /work/example/permission-claude-tmux w", t[7]
assert [r[0] for r in rows[1:]] == [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8]
assert "agent-signals-run" not in json.dumps(rows)' "$T/cut.out" 2>"$T/cut.err"; then
  pass "cut path: one event, two events and a color inside"
else
  fail "cut path: one event, two events and a color inside" "$(tail -n 1 "$T/cut.err")"
fi

# test_cast_scrub_split_path: a root that a control sequence splits. The
# scrub sees each part alone. The leak check reads the text with no
# control sequences (a), and the screen (b): the second cast draws
# "/var/lib/" first, and later puts the rest of the path after it with a
# cursor move. The bytes never hold the full path.
python3 -I -c '
import json, sys
h = {"version": 2, "width": 40, "height": 5, "timestamp": 1700000000}
casts = {
    "split-a": [[0.1, "o", "cwd /v\u001b[3;9Har/lib/example-sessions/w1 ok\r\n"]],
    "split-b": [
        [0.1, "o", "\u001b[1;1H/var/lib/other/w1"],
        [0.2, "o", "\u001b[2;1Hnext line"],
        [0.3, "o", "\u001b[1;10Hexample-sessions/w1"],
    ],
    "split-none": [
        [0.1, "o", "\u001b[1;1H/var/lib/other/w1"],
        [0.2, "o", "\u001b[2;10Hexample-sessions/w1"],
        [0.3, "o", "in /var/lib/example-sessions/w1 ok\r\n"],
    ],
}
for name, evs in casts.items():
    with open(sys.argv[1] + "/" + name + ".cast", "w", encoding="utf-8") as f:
        for x in [h] + evs:
            f.write(json.dumps(x, ensure_ascii=False) + "\n")
' "$T"
for c in split-a split-b split-none; do
  (
    SCRUB_HOME=/var/lib/example-sessions SCRUB_USER=alice SCRUB_HOST=alice-box
    export SCRUB_HOME SCRUB_USER SCRUB_HOST
    python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$ROOT/tools/scrub.sh" "$T/$c.cast" "$T/$c.out"
  ) >"$T/$c.log" 2>&1
  echo $? >"$T/$c.code"
done
expect_code "split path: a split in one event is refused" 1 "$(cat "$T/split-a.code")"
expect_line "split path: the refusal names the root, not the path" '^trace-cast-scrub: the home folder is in the cast after the scrub.*line 2' "$T/split-a.log"
expect_no_line "split path: the refusal does not print the path" 'example-sessions' "$T/split-a.log"
if [ ! -e "$T/split-a.out" ]; then pass "split path: no output after a refusal"; else fail "split path: no output after a refusal" "file exists"; fi
expect_code "split path: a path that only the screen shows is refused" 1 "$(cat "$T/split-b.code")"
expect_line "split path: the screen check names the event" '^trace-cast-scrub: the home folder is in the cast after the scrub.*line 4' "$T/split-b.log"
expect_code "split path: parts on two screen lines and a full path pass" 0 "$(cat "$T/split-none.code")"
expect_no_line "split path: the full path is scrubbed" 'example-sessions/w1 ok' "$T/split-none.out"

# The leak check: a root that is a replacement text of the scrub (CI sets
# AGENT_SIGNALS_WORK=/work/example), a short home inside a longer path or
# after a line end, the alternate screen, and zero-width characters.
python3 -I -c '
import json, sys
h = {"version": 2, "width": 40, "height": 5, "timestamp": 1700000000}
casts = {
    "rep-text": [[0.1, "o", "cwd /work/example/w1 ok\r\n"]],
    "short-home": [
        [0.1, "o", "a/x\r\nroot ok\r\n"],
        [0.2, "o", "see /opt/root and /x/root/y\r\n"],
    ],
    "alt-screen": [
        [0.1, "o", "\u001b[1;1H/var/lib/other"],
        [0.2, "o", "\u001b[?1049h\u001b[1;10Hexample-sessions/w1"],
    ],
    "zero-width": [[0.1, "o", "cwd /var/lib/​example-sessions/w1 ok\r\n"]],
}
for name, evs in casts.items():
    with open(sys.argv[1] + "/" + name + ".cast", "w", encoding="utf-8") as f:
        for x in [h] + evs:
            f.write(json.dumps(x, ensure_ascii=False) + "\n")
' "$T"
printf '#!/bin/sh\ncat "$1"\n' >"$T/cat-scrub2.sh"
(SCRUB_HOME=/var/lib/example-sessions SCRUB_EXTRA=/work/example && export SCRUB_HOME SCRUB_EXTRA &&
  python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/cat-scrub2.sh" "$T/rep-text.cast" "$T/rep-text.out") >"$T/rep-text.log" 2>&1
expect_code "leak check: a root that is the replacement text /work/example is not checked" 0 $?
(SCRUB_HOME=/root && export SCRUB_HOME && unset SCRUB_EXTRA &&
  python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/cat-scrub2.sh" "$T/short-home.cast" "$T/short-home.out") >"$T/short-home.log" 2>&1
expect_code "leak check: a short home in a longer path or after a line end is not a hit" 0 $?
(SCRUB_HOME=/var/lib/example-sessions && export SCRUB_HOME && unset SCRUB_EXTRA &&
  python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/cat-scrub2.sh" "$T/alt-screen.cast" "$T/alt-screen.out") >"$T/alt-screen.log" 2>&1
expect_code "leak check: a switch to the alternate screen clears the screen" 0 $?
(SCRUB_HOME=/var/lib/example-sessions && export SCRUB_HOME && unset SCRUB_EXTRA &&
  python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/cat-scrub2.sh" "$T/zero-width.cast" "$T/zero-width.out") >"$T/zero-width.log" 2>&1
expect_code "leak check: a zero-width character inside a root is a hit" 1 $?

# More leak check cases. WANT is 1 (refused) or 0 (passes). The home is
# /var/lib/example-sessions, the extra root is in the case.
python3 -I -c '
import json, sys
E = "\u001b"
h = {"version": 2, "width": 40, "height": 5, "timestamp": 1700000000}
casts = {
    # An OSC title, in one event and split over two events.
    "osc-one": [[0.1, "o", E + "]0;/var/lib/example-sessions" + "\u0007"]],
    "osc-two": [[0.1, "o", E + "]0;agent: /var/lib/"], [0.2, "o", "example-sessions/w1\u0007"]],
    "osc-link": [[0.1, "o", E + "]8;;file:///var/lib/example-sessions/a" + E + "\\\\x" + E + "]8;;" + E + "\\\\"]],
    "plain-two": [[0.1, "o", "cd /var/lib/"], [0.2, "o", "example-sessions/w1\r\n"]],
    # A color sequence that two events split, between two parts of a root.
    "csi-split": [[0.1, "o", "cd /var/lib/" + E + "["], [0.2, "o", "1mexample-sessions/w1\r\n"]],
    # A root below /work/example, split by a color sequence.
    "below-rep": [[0.1, "o", "cd /work/example/private-proj" + E + "[0m/x\r\n"], [0.2, "o", "cd /work/example/" + E + "[1mprivate-proj\r\n"]],
    # The main screen comes back after the alternate screen.
    "alt-back": [
        [0.1, "o", E + "[1;1H/var/lib/other"],
        [0.2, "o", E + "[?1049hfull screen app" + E + "[?1049l"],
        [0.3, "o", E + "[1;10Hexample-sessions/w1"],
    ],
    # CSI 3 J erases the scrollback, not the screen.
    "erase-3j": [
        [0.1, "o", E + "[1;1H/var/lib/other"],
        [0.2, "o", E + "[3J" + E + "[1;10Hexample-sessions/w1"],
    ],
    # A narrow write on the left half of a wide character: the right
    # half is blank on a terminal, so no root shows.
    "wide-half": [
        [0.1, "o", E + "[1;1H/var/lib/中"],
        [0.2, "o", E + "[1;10He" + E + "[1;12Hxample-sessions/w1"],
    ],
}
for name, evs in casts.items():
    with open(sys.argv[1] + "/" + name + ".cast", "w", encoding="utf-8") as f:
        for x in [h] + evs:
            f.write(json.dumps(x, ensure_ascii=False) + "\n")
' "$T"
for c in osc-one:1 osc-two:1 osc-link:1 plain-two:1 csi-split:1 below-rep:1 alt-back:1 erase-3j:1 wide-half:0; do
  name=${c%:*}
  want=${c#*:}
  (SCRUB_HOME=/var/lib/example-sessions SCRUB_EXTRA=/work/example/private-proj && export SCRUB_HOME SCRUB_EXTRA &&
    python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/cat-scrub2.sh" "$T/$name.cast" "$T/$name.out") >"$T/$name.log" 2>&1
  expect_code "leak check: $name" "$want" $?
done
expect_line "leak check: two events give the line of the first part" 'first at line 2' "$T/osc-two.log"

# The first root in the text names the line, also when the home root
# comes later.
python3 -I -c '
import json, sys
h = {"version": 2, "width": 40, "height": 5, "timestamp": 1700000000}
evs = [[0.1, "o", "x\r\n"], [0.2, "o", "a /work/example/private-proj b\r\n"], [0.3, "o", "c /var/lib/example-sessions d\r\n"]]
with open(sys.argv[1], "w", encoding="utf-8") as f:
    for x in [h] + evs:
        f.write(json.dumps(x, ensure_ascii=False) + "\n")
' "$T/order.cast"
(SCRUB_HOME=/var/lib/example-sessions SCRUB_EXTRA=/work/example/private-proj && export SCRUB_HOME SCRUB_EXTRA &&
  python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/cat-scrub2.sh" "$T/order.cast" "$T/order.out") >"$T/order.log" 2>&1
expect_line "leak check: the first root in the text names the line" '^trace-cast-scrub: a root of SCRUB_EXTRA .*first at line 3' "$T/order.log"

# Cases that only the screen model finds: check (a) sees
# "/var/lib/otherexample-sessions/w1", which is no root. The model must
# keep an open sequence ("ESC [1;" at the end of an event) for the next
# event, also after ESC c and after a resize. More cases: an OSC 7 file
# URL with a host, and the bodies of DCS and APC sequences. Note: the case
# plain-two above is a control. It was refused before the carry of an
# open sequence too.
python3 -I -c '
import json, sys
E = "\u001b"
h = {"version": 2, "width": 40, "height": 5, "timestamp": 1700000000}
casts = {
    "carry": [
        [0.1, "o", E + "[1;1H/var/lib/other/w1"],
        [0.2, "o", E + "[1;"],
        [0.3, "o", "10Hexample-sessions/w1"],
    ],
    "carry-reset": [
        [0.1, "o", E + "c/var/lib/other" + E + "[1;"],
        [0.2, "o", "10Hexample-sessions/w1"],
    ],
    "carry-resize": [
        [0.1, "o", "/var/lib/other" + E + "[1;"],
        [0.2, "r", "50x6"],
        [0.3, "o", "10Hexample-sessions/w1"],
    ],
    "osc7-host": [[0.1, "o", E + "]7;file://myhost/var/lib/"], [0.2, "o", "example-sessions/w1\u0007"]],
    "dcs-body": [[0.1, "o", E + "P1;/var/lib/"], [0.2, "o", "example-sessions/w1" + E + "\\\\"]],
    "apc-body": [[0.1, "o", E + "_G/var/lib/"], [0.2, "o", "example-sessions/w1" + E + "\\\\"]],
    # A body that starts with the root itself.
    "dcs-root": [[0.1, "o", E + "P/var/lib/example-sessions/w1" + E + "\\\\"]],
    "apc-root": [[0.1, "o", E + "_/var/lib/example-sessions" + E + "\\\\"]],
    "osc-line": [[0.1, "o", "x" + E + "]0;"], [0.2, "o", "​/var/lib/example-sessions\u0007"]],
}
for name, evs in casts.items():
    with open(sys.argv[1] + "/" + name + ".cast", "w", encoding="utf-8") as f:
        for x in [h] + evs:
            f.write(json.dumps(x, ensure_ascii=False) + "\n")
' "$T"
for c in carry carry-reset carry-resize osc7-host dcs-body apc-body dcs-root apc-root osc-line; do
  (SCRUB_HOME=/var/lib/example-sessions && export SCRUB_HOME && unset SCRUB_EXTRA &&
    python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/cat-scrub2.sh" "$T/$c.cast" "$T/$c.out") >"$T/$c.log" 2>&1
  expect_code "leak check: $c" 1 $?
done
expect_line "leak check: carry is found by the screen model (line 4)" 'first at line 4' "$T/carry.log"
expect_line "leak check: the line of a root in an OSC body after a zero-width character" 'first at line 3' "$T/osc-line.log"

# Open sequences over the limit of 4096 characters, a resize, and the
# order of hits in a body that check (a) reads two times.
python3 -I -c '
import json, sys
E = "\u001b"
casts = {
    # An APC longer than the limit, not ended in its event. The model
    # drops its body up to the terminator, so "myproject" goes after
    # "/private/".
    "long-apc": (40, [[0.1, "o", "/private/" + E + "_" + "a" * 4095], [0.2, "o", "abc" + E + "\\" + "myproject"]]),
    # A CSI sequence longer than the limit: the model cannot read it.
    "long-csi": (40, [[0.1, "o", E + "[" + "1;" * 2100], [0.2, "o", "5Hx"]]),
    # The main screen comes back after a resize: the cursor stays in it.
    "restore-clamp": (80, [[0.1, "o", E + "[24;1H" + E + "[?1049h"], [0.2, "r", "80x10"], [0.3, "o", E + "[?1049lX"]]),
    # Two roots in one APC body, each split by a zero-width character.
    "body-order": (40, [[0.1, "o", E + "_G/var/li​b/alpha"], [0.2, "o", " /var/li​b/bravo" + E + "\\\\"]]),
    # A resize cuts a line, and the rest is a root.
    "resize-cut": (40, [[0.1, "o", "/var/li" + E + "[1mb/privateX"], [0.2, "r", "16x24"]]),
}
for name, (w, evs) in casts.items():
    h = {"version": 2, "width": w, "height": 24, "timestamp": 1700000000}
    with open(sys.argv[1] + "/" + name + ".cast", "w", encoding="utf-8") as f:
        for x in [h] + evs:
            f.write(json.dumps(x, ensure_ascii=False) + "\n")
' "$T"
for c in long-apc:1 long-csi:1 restore-clamp:0 body-order:1 resize-cut:1; do
  name=${c%:*}
  want=${c#*:}
  (SCRUB_HOME=/var/lib/example-sessions SCRUB_EXTRA="/private/myproject
/var/lib/alpha
/var/lib/bravo
/var/lib/private" && export SCRUB_HOME SCRUB_EXTRA &&
    python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/cat-scrub2.sh" "$T/$name.cast" "$T/$name.out") >"$T/$name.log" 2>&1
  expect_code "leak check: $name" "$want" $?
done
expect_line "leak check: a long CSI sequence names the refusal" '^trace-cast-scrub: an open escape sequence is longer than 4096 characters.*line 2' "$T/long-csi.log"
expect_no_line "leak check: the restored cursor gives no error" 'Traceback' "$T/restore-clamp.log"
expect_line "leak check: the first hit in the raw text names the line" 'first at line 2' "$T/body-order.log"

# A Windows drive root matches as in tools/scrub.sh: each letter in either
# case, and each run of / and \ as one or more of them. A color sequence
# splits each root, so the scrub does not change it.
python3 -I -c '
import json, sys
E = "\u001b"
h = {"version": 2, "width": 60, "height": 5, "timestamp": 1700000000}
casts = {
    "win-lower": "see c:\\windows\\pri" + E + "[1mvate ok\r\n",
    "win-mixed": "see C:/Windows\\\\Pri" + E + "[0mvate ok\r\n",
    "win-exact": "see C:\\Windows\\Pri" + E + "[0mvate ok\r\n",
    "win-longer": "see c:\\windows\\pri" + E + "[0mvateX ok\r\n",
    # Only ASCII letters match in either case: "ß".upper() is "SS".
    "win-sharp": "see C:\\Windows\\StraSe ok\r\n",
    # A match that the left boundary rejects overlaps a valid match.
    "overlap": "x/private:/pri" + E + "[31mvate:/private\r\n",
}
for name, t in casts.items():
    with open(sys.argv[1] + "/" + name + ".cast", "w", encoding="utf-8") as f:
        for x in [h, [0.1, "o", t]]:
            f.write(json.dumps(x, ensure_ascii=False) + "\n")
' "$T"
for c in win-lower:1 win-mixed:1 win-exact:1 win-longer:0 win-sharp:0 overlap:1; do
  name=${c%:*}
  want=${c#*:}
  (SCRUB_HOME=/var/lib/example-sessions SCRUB_EXTRA='C:\Windows\Private
C:\Windows\Straße
/private:/private' && export SCRUB_HOME SCRUB_EXTRA &&
    python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/cat-scrub2.sh" "$T/$name.cast" "$T/$name.out") >"$T/$name.log" 2>&1
  expect_code "leak check: $name" "$want" $?
done

# The sequences of the terminal model (the module comment of
# trace-cast-scrub.py lists them). The home is /var/lib/private and the
# extra root is /var/lib/committee. Each case has a WANT:
#   refuse  the model does not model the sequence: the cast is refused,
#   model   the model moves the cells, and only the screen shows a root,
#   pass    the sequences do not move a cell, and the cast passes.
# A "Z" on line 6 keeps the two parts of a root apart in check (a).
python3 -I -c '
import json, sys
E = "\u001b"
C = E + "["
h = {"version": 2, "width": 40, "height": 6, "timestamp": 1700000000}
cases = {
    # The case of the review: IRM inserts "/var/lib/" before "private".
    "refuse-irm": ["private", C + "1;1H" + C + "4h/var/lib/" + C + "4l"],
    "refuse-mode-set": ["a" + C + "3h"],
    "refuse-decom": ["a" + C + "?6h"],
    "refuse-declrmm": ["a" + C + "?69h"],
    "refuse-deccolm-set": ["a" + C + "?3h"],
    "refuse-deccolm-reset": ["a" + C + "?3l"],
    "refuse-revwrap": ["a" + C + "?45h"],
    "refuse-revwrap-ext": ["a" + C + "?1045h"],
    "refuse-winops-8": ["a" + C + "8;24;80t"],
    "refuse-winops-4": ["a" + C + "4;400;600t"],
    "refuse-tbc": ["a" + C + "3g"],
    "refuse-ctc": ["a" + C + "2W"],
    "refuse-simd": ["a" + C + "1^"],
    "refuse-unknown-final": ["a" + C + "1N"],
    "refuse-sl": ["a" + C + "1 @"],
    "refuse-sr": ["a" + C + "1 A"],
    "refuse-decic": ["a" + C + "1\u0027}"],
    "refuse-decdc": ["a" + C + "1\u0027~"],
    "refuse-decfra": ["a" + C + "69;1;1;1;5$x"],
    "refuse-deccra": ["a" + C + "1;1;1;1;1;2;1;1$v"],
    "refuse-decstr": ["a" + C + "!p"],
    "refuse-bad-params": ["a" + C + "1;?2h"],
    "refuse-hts": ["a" + E + "H"],
    "refuse-decbi": ["a" + E + "6"],
    "refuse-decfi": ["a" + E + "9"],
    "refuse-c1": ["a\u009b1mb"],
    # Three cases of the review: protected cells, a restored mode, and a
    # repeat count past the screen.
    "refuse-decsca": [C + "1\"q/var/lib/" + C + "0\"q" + C + "?2JX" + C + "1;10Hprivate"],
    "refuse-xtrestore": [C + "2;10Hprivate", C + "?7s" + C + "?7l" + C + "?7r" + C + "1;40HX/var/lib/"],
    "refuse-rep-long": ["e" + C + "242b" + C + "s" + C + "6;14Hprivate" + C + "u /var/lib/"],
    # A restored cursor with a deferred wrap: xterm and tmux differ.
    "refuse-wrap-esc8": ["x" * 40 + E + "7" + C + "6;1H" + E + "8/var/lib/Z" + C + "Dprivate"],
    "refuse-wrap-scorc": ["x" * 40 + C + "s" + C + "6;1H" + C + "u/var/lib/Z" + C + "Dprivate"],
    "refuse-wrap-1048": ["x" * 40 + C + "?1048h" + C + "6;1H" + C + "?1048l/var/lib/Z" + C + "Dprivate"],
    "refuse-wrap-1049": ["x" * 40 + C + "?1049h" + C + "6;1H" + C + "?1049l/var/lib/Z" + C + "Dprivate"],
    "refuse-wrap-47": [C + "1;25H/var/lib/privatX" + C + "?47h" + C + "1;40HZ" + C + "?47le"],
    "refuse-wrap-1047": [C + "1;25H/var/lib/privatX" + C + "?1047h" + C + "1;40HZ" + C + "?1047le"],
    "refuse-decaln": [E + "#8/var/lib/PRIVAT"],
    "refuse-double-width": ["a" + E + "#6"],
    "refuse-esc-unknown": ["a" + E + "l"],
    "refuse-c1-in-long-string": [E + "_" + "q" * 4095, "\u009c/var/lib/other"],
    "refuse-sixel": ["a" + E + "P0;1q#0~" + E + "\\"],
    "refuse-kitty-image": ["a" + E + "_Ga=T,f=100;AAAA" + E + "\\"],
    "refuse-long-kitty-image": [E + "_Gf=100;" + "A" * 5000, "AA" + E + "\\"],
    "refuse-iterm-image": ["a" + E + "]1337;File=inline=1:AAAA\u0007"],
    "refuse-sized-text": ["a" + E + "]66;s=2;b\u0007"],
    "pass-strings": [
        E + "]0;t\u0007" + E + "]11;?" + E + "\\" + E + "]1337;SetMark\u0007" + E + "]8;;\u0007" + E + "P+q544e" + E + "\\"
        + E + "P$qm" + E + "\\" + E + "_Gi=31,s=1,v=1,a=q,t=d,f=24;AAAA" + E + "\\" + E + "_Ga=d" + E + "\\"
        + E + "]66;w=1; " + E + "\\" + E + "=" + E + ">" + E + ")0" + E + "%G ok\r\n"
    ],
    "refuse-can": ["a" + E + "]0;b\u0018c"],
    "refuse-sub": ["a" + E + "]0;b\u001ac"],
    # More cells than the limit of 10000 for one count.
    "refuse-rep-limit": [["r", "200x60"], "e" + C + "11000b"],
    # A saved column after the last column of a smaller screen is not a
    # deferred wrap: "e" goes on the last column.
    "model-saved-resize": [C + "1;5H/var/lib/privatX" + C + "1;38H" + E + "7", ["r", "20x6"], E + "8e"],
    # An ESC ends a long OSC, also when it starts no ST.
    "model-long-osc-esc": [E + "]" + "q" * 4095, C + "1;1H/var/lib/private" + E + "\\"],
    "model-long-apc-esc": [E + "_" + "q" * 4095, C + "1;1H/var/lib/private" + E + "\\"],
    "model-long-osc-split": [E + "]" + "q" * 4095, "q" + E, "[1;1H/var/lib/private" + E + "\\"],
    "model-ich": [C + "1;1H/var/lib/rivate", C + "1;10H" + C + "1@p"],
    "model-dch": [C + "1;1H/var/lib/pXrivate", C + "1;11H" + C + "1P"],
    "model-ech": [C + "1;1H/var/lib/privateX", C + "1;17H" + C + "1X"],
    "model-il": [C + "1;1H/var/lib/", C + "1;1H" + C + "1L" + C + "6;1HZ" + C + "2;10Hprivate"],
    "model-dl": [C + "2;1H/var/lib/", C + "1;1H" + C + "1M" + C + "6;1HZ" + C + "1;10Hprivate"],
    "model-su": [C + "2;1H/var/lib/", C + "1S" + C + "6;1HZ" + C + "1;10Hprivate"],
    "model-sd": [C + "1;1H/var/lib/", C + "1T" + C + "6;1HZ" + C + "2;10Hprivate"],
    "model-region": [C + "3;1H/var/lib/", C + "2;4r" + C + "4;1H\n" + C + "6;1HZ" + C + "2;10Hprivate"],
    "model-rep": [C + "1;1H/var/lib/com" + C + "bitte" + C + "b"],
    "model-cht": [C + "1;1H/var/lib" + C + "6;1HZ" + C + "1;1H" + C + "I/private"],
    "model-cbt": [C + "1;1H/var/lib" + C + "6;1HZ" + C + "1;12H" + C + "Z/private"],
    "model-hpb": [C + "1;1H/var/lib" + C + "6;1HZ" + C + "1;20H" + C + "11j/private"],
    "model-vpb": [C + "1;1H/var/lib" + C + "6;1HZ" + C + "3;9H" + C + "2k/private"],
    "model-lnm": [C + "2;1H/var/lib/" + C + "20h" + C + "6;1HZ" + C + "1;5H\n" + C + "9Cprivate"],
    # No auto wrap: "X" goes on the last column, and "e" replaces it.
    "model-autowrap-off": [C + "?7l" + C + "1;25H/var/lib/privatX", "e"],
    "model-1048": [C + "1;1H/var/lib/" + C + "?1048h" + C + "6;1HZ" + C + "?1048lprivate"],
    "model-decsel": [C + "1;1H/var/lib/privateX", C + "1;17H" + C + "?0K"],
    "pass-harmless": [
        C + "1mhi" + C + "0m" + C + "?25l" + C + "?2004h" + C + "?2026h" + C + "2 q" + C + ">1u" + C + "0\"q" + C + "?7s"
        + C + "22;0t" + C + "6n" + C + "c" + C + "?2026$p" + C + "4l" + C + "12h" + C + "?1h" + C + "?25h"
        + E + "(B" + E + "7" + E + "8 ok\r\n"
    ],
}
for name, texts in cases.items():
    with open(sys.argv[1] + "/" + name + ".cast", "w", encoding="utf-8") as f:
        f.write(json.dumps(h) + "\n")
        for i, t in enumerate(texts):
            code, text = t if isinstance(t, list) else ("o", t)
            f.write(json.dumps([0.1 * (i + 1), code, text], ensure_ascii=False) + "\n")
    print(name)
' "$T" >"$T/seq-cases"
while read -r name; do
  (SCRUB_HOME=/var/lib/private SCRUB_EXTRA=/var/lib/committee && export SCRUB_HOME SCRUB_EXTRA &&
    python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/cat-scrub2.sh" "$T/$name.cast" "$T/$name.out") >"$T/$name.log" 2>&1
  code=$?
  case $name in
    refuse-*)
      expect_code "sequence: $name is refused" 1 "$code"
      expect_line "sequence: $name names the sequence" '^trace-cast-scrub: the cast has a control sequence that the check does not model' "$T/$name.log"
      ;;
    model-*)
      expect_code "sequence: $name shows the root" 1 "$code"
      expect_line "sequence: $name is a root on the screen" 'is in the cast after the scrub' "$T/$name.log"
      ;;
    pass-*) expect_code "sequence: $name passes" 0 "$code" ;;
  esac
done <"$T/seq-cases"

# A scrub that fails gives exit 1 and no output file.
printf '#!/bin/sh\nexit 1\n' >"$T/bad-scrub.sh"
python3 -I "$ROOT/probes/agent/trace-cast-scrub.py" --scrub "$T/bad-scrub.sh" "$T/raw.cast" "$T/bad.cast" >/dev/null 2>&1
expect_code "cast scrub: a failed scrub gives exit 1" 1 $?
if [ ! -e "$T/bad.cast" ]; then pass "cast scrub: no output after a failed scrub"; else fail "cast scrub: no output after a failed scrub" "file exists"; fi

done_tests
