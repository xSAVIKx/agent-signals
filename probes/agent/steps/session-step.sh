#!/bin/sh
# The test-session steps: permission, new-chat, resume and interrupt. The
# files steps/<kind>.sh run this script. It reads the step from the
# variables of "kit step" (probes/agent/step.sh): KIT_KIND, KIT_AGENT,
# KIT_BACKEND (tmux or pty), KIT_PROMPT, KIT_ARGS, KIT_WAIT_REGEX,
# KIT_ANSWER, KIT_PRE, KIT_IDLE_REGEX, KIT_BUSY_REGEX and KIT_DIALOG_REGEX.
#
# KIT_ARGS go to "kit session start --args": the mode of the agent, for
# example "--permission-mode acceptEdits". In KIT_PROMPT, the text @OUTSIDE@
# becomes the path of a file in a new folder outside the work folder.
#
# With KIT_TRACE set (kit trace), the step also writes its stages to
# $KIT_TRACE/states.tsv with kit_trace_state (lib.sh): idle (the idle screen
# is found), prompt (the prompt is sent), busy (the busy screen is found),
# dialog (the dialog is found), answer (the keys of KIT_ANSWER are sent) and
# idle-after (idle after the answer). "kit session" writes start and stop.
# The model log then holds the time of each line (see session.sh).
#
# The steps of the script:
#   1. Start a session of the agent with "kit session start" in a new work
#      folder.
#   2. Answer the screens before the idle screen with the KIT_PRE pairs
#      (REGEX=>KEYS;;...). A pair is used again only while its REGEX still
#      matches, 2 s after the last use, 3 times at most. Wait for the
#      idle screen (60 s). The screen is idle when a line matches
#      KIT_IDLE_REGEX, and no line matches KIT_BUSY_REGEX or
#      KIT_DIALOG_REGEX.
#   3. Start the guided watch of probes/run.sh in the background, on the
#      pids of the run (RUN/pids/) only. Wait for its line
#      "kit: watch starts".
#   4. Do the action of the kind:
#      permission  send the prompt and Enter, wait for KIT_WAIT_REGEX (the
#                  dialog, 90 s), hold the dialog for 30 s so that the
#                  watch sees it, send KIT_ANSWER, wait for idle (10 s).
#                  When the prompt holds @UNSENT@, the step sends only
#                  the text before it. It types the text after it with
#                  no Enter, and keeps the screen "unsent text" after
#                  1 s. After the hold of a dialog, it sends Enter, keeps
#                  the screen "after Enter" after 2 s, then sends
#                  KIT_ANSWER. With no dialog, it sends no Enter for the
#                  text.
#      new-chat    send the prompt (/clear) and Enter, wait for an idle
#                  screen that does not show the prompt text.
#      interrupt   send the prompt and Enter, wait for KIT_WAIT_REGEX (the
#                  busy screen), then send each key of KIT_ANSWER, 2 s
#                  apart.
#      resume      send a short prompt and Enter, wait for idle, stop the
#                  session, start it again in the same work folder with
#                  the arguments KIT_PROMPT, wait for idle.
#   5. Make the stop file of the watch, and wait for the end of the watch,
#      so that the "after" snapshot sees the session. Then stop the
#      session.
# The output file holds the conditions of the session, the guided-step
# output, the screens (idle, dialog and after for permission) and a log of
# the step with the time of each stage. The conditions are the command, the
# names of the variables of the environment, the settings files that were
# in effect (see settings-files.tsv), the lines of the idle screen that name
# a mode, the answers of the fake model, and the files in the work folder
# and in the outside folder at the end.
#
# Results and reasons:
#   ok                       the step did its action, and the watch saw a
#                            file or a record.
#   ok no-records            the watch saw no changed file and no record.
#   ok no-dialog             permission only: no dialog in the time limit.
#                            The file keeps the last screen.
#   ok dialog-after-watch    the dialog came after the end of the watch.
#   ok no-idle-after         no idle screen after the answer.
#   ok no-idle-before-stop   resume: no idle screen before the stop.
#   ok restart-outside-watch resume: the watch ended before the new start.
#   fail no-idle, no-busy, prompt-on-screen, agent-ended, screen-failed,
#        send-failed, no-watch, watch-exit-N, watch-timeout, no-guided
#   fail agent-error         a screen of the step shows an error of the
#                            agent: a key that is not valid, a login
#                            request, a usage limit or an API error. The
#                            other results would be false then. The log
#                            names the first such line.
#   fail busy-at-end         permission only: no dialog in the time limit,
#                            but the last screen matches KIT_BUSY_REGEX,
#                            and the screen changes 2 times in the busy
#                            check (a spinner or a timer, see moves). The agent still works, so
#                            the step does not know if a dialog comes. The
#                            file keeps the last screen. A busy line on a
#                            screen that does not change is a stale line:
#                            the result is then ok no-dialog.
#   fail clock-gap           one turn of the watch, or of the wait for its
#                            end, took more than 60 s of wall time: the
#                            machine slept in the step (a Mac with its lid
#                            closed).
#                            The line "clock gap: ..." gives the size. This
#                            result replaces each other result.
#   skip unmeasured          the step list has no idle regex for the agent,
#                            because the corpus has no screen of it (Cursor).
#
# Caution: a real screen of Claude Code can show a display name or an
# organisation in its welcome box. The step blanks these lines before it
# saves a screen, and the file says so. No real screen was measured.
#
# The step prints a "kit: " line on stderr at each stage. One deadline
# holds for the whole step (225 s), so that it fits in the time limit of
# the shell tool of an agent. With AGENT_SIGNALS_WATCH set (the tests), each
# wait and the hold take that number of seconds at most.
set -u
: "${KIT_RUN:?}" "${KIT_ROOT:?}" "${KIT_DIR:?}" "${KIT_OUT:?}" "${KIT_STEP:?}" "${KIT_KIND:?}"
: "${KIT_AGENT:?}" "${KIT_BACKEND:?}"
. "$KIT_DIR/lib.sh"

AGENT_SIGNALS_RUN=$KIT_RUN
export AGENT_SIGNALS_RUN

DEADLINE=$(($(date +%s) + 225))
# The time that the end of the step needs after the last wait.
RESERVE=25

# lim SECONDS: a time limit. AGENT_SIGNALS_WATCH makes it shorter.
lim() {
  if [ -n "${AGENT_SIGNALS_WATCH:-}" ] && [ "$AGENT_SIGNALS_WATCH" -lt "$1" ]; then
    echo "$AGENT_SIGNALS_WATCH"
  else
    echo "$1"
  fi
}

# clip SECONDS: SECONDS, or the time to the deadline when that is less. The
# value is 1 at least.
clip() {
  _l=$((DEADLINE - RESERVE - $(date +%s)))
  [ "$_l" -ge 1 ] || _l=1
  [ "$1" -le "$_l" ] && _l=$1
  echo "$_l"
}

IDLE_S=$(lim 60)
WAIT_S=$(lim 90)
HOLD_S=$(lim 30)
AFTER_S=$(lim 10)
# The watch must hold each action. The stop file ends it early.
WATCH_S=$((IDLE_S + WAIT_S + HOLD_S + AFTER_S))
# The limit for the "after" snapshot, after the stop file.
END_S=$(lim 30)
# A short AGENT_SIGNALS_WATCH (the tests) keeps 20 s for the end: the last
# snapshot of the watch took more than 10 s on a loaded host.
[ "$END_S" -ge 20 ] || END_S=20

say() { echo "kit: $KIT_STEP@$KIT_BACKEND: $*" >&2; echo "$(date -u +%H:%M:%S) $*" >>"$tmp/log"; }
reason() { echo "$1" >"$KIT_OUT.reason"; }

case $KIT_BACKEND in
  tmux | pty) ;;
  *)
    reason "no-backend-$KIT_BACKEND"
    exit 3
    ;;
esac
if [ -z "${KIT_IDLE_REGEX:-}" ]; then
  reason unmeasured
  exit 3
fi
cmd=$(kit_agent_command "$KIT_AGENT")
if [ -z "$cmd" ]; then
  reason not-installed
  exit 3
fi

tmp=$(mktemp -d "$(dirname "$KIT_OUT")/session.XXXXXX") || exit 1
# The kit scripts hold ASCII only: yash cannot read other bytes in a
# script in the C locale. printf writes the bytes of the prompt marks.
printf '^[[:space:]]*(\342\235\257|\342\200\272|\342\206\222|>)\n' >"$tmp/prompt-mark.re"
# The session name: letters, digits and "-", 40 characters at most.
sess=$(printf '%s' "$KIT_STEP" | cut -c1-30)-$KIT_BACKEND
watch=
watched=
outside=
# dash runs no EXIT trap on a signal, so a signal exits first.
trap 'exit 130' INT TERM
# The trap keeps the exit status: mksh gives the status of the last
# command of the EXIT trap after an exit in a signal trap.
_trap_rc=0
trap '_trap_rc=$?; cleanup; exit "$_trap_rc"' EXIT
cleanup() {
  [ -n "$watch" ] && kill "$watch" 2>/dev/null
  sh "$KIT_DIR/session.sh" stop "$sess" >/dev/null 2>&1
  rm -rf "$tmp"
  if [ -n "$outside" ]; then
    rm -rf "$outside"
    kit_work_tidy "$(dirname "$outside")"
  fi
}

ses() { sh "$KIT_DIR/session.sh" "$@"; }

# screen FILE: the screen of the session now. It fails when it reads no
# screen. Each wait reads the screen, so this is also where the step sees
# that its "kit step" process is gone (kill -9 of it): then it stops its
# session and ends.
gone=
screen() {
  if [ -z "$gone" ] && [ -n "${KIT_STEP_PID:-}" ] && ! kill -0 "$KIT_STEP_PID" 2>/dev/null; then
    gone=1
    stop_now kit-step-ended
  fi
  ses screen "$sess" >"$1" 2>/dev/null && [ -s "$1" ]
}

# has RE FILE: true when RE is not empty and a line of FILE matches it.
has() { [ -n "$1" ] && grep -Eq -- "$1" "$2"; }

# is_idle FILE: the idle rule of steps.tsv.
is_idle() {
  has "$KIT_IDLE_REGEX" "$1" || return 1
  has "${KIT_BUSY_REGEX:-}" "$1" && return 1
  has "${KIT_DIALOG_REGEX:-}" "$1" && return 1
  return 0
}

# alive: true when the agent of the session runs.
alive() {
  _a=$(cat "$KIT_RUN/sessions/$sess/pid" 2>/dev/null)
  [ -n "$_a" ] && kit_pid_runs "$_a" || return 1
  case $(ps -o stat= -p "$_a" 2>/dev/null) in Z*) return 1 ;; esac
  return 0
}

# watching: true when the watch runs.
watching() { [ -n "$watch" ] && kill -0 "$watch" 2>/dev/null; }

# The wait functions return 0 for a match, 1 at the time limit, 2 when the
# agent ended and 3 when no screen came. "bad" ends the step for 2 and 3.

# pre_answer FILE: send the keys of the first KIT_PRE pair that matches a
# line of FILE. A key that comes before the agent reads keys is lost (Claude
# Code 2.1.318 on ubuntu-26.04 in CI). So a pair gets its keys again, 3 times
# at most, when it still matches 3 s after its keys and the screen is the
# same as at the last send. A key that worked changes the screen, so a slow
# redraw does not get a second Down. It fails when no pair can send keys.
used=
pre_answer() {
  [ -n "${KIT_PRE:-}" ] || return 1
  _n=0
  _rest=$KIT_PRE
  while [ -n "$_rest" ]; do
    _pair=${_rest%%;;*}
    case $_rest in *';;'*) _rest=${_rest#*;;} ;; *) _rest= ;; esac
    _n=$((_n + 1))
    _c=$(printf '%s\n' $used | grep -c "^$_n:")
    [ "$_c" -lt 3 ] || continue
    _now=$(date +%s)
    _sum=$(cksum <"$1" | tr ' ' _)
    _last=$(printf '%s\n' $used | grep "^$_n:" | tail -n 1)
    if [ -n "$_last" ]; then
      _t=${_last#*:}
      [ $((_now - ${_t%%:*})) -ge 3 ] && [ "${_t#*:}" = "$_sum" ] || continue
    fi
    _k=${_pair#*=>}
    if has "${_pair%%=>*}" "$1"; then
      say "pre answer $_n: $_k"
      used="$used $_n:$_now:$_sum"
      keys "$_k"
      return 0
    fi
  done
  return 1
}

# in_box FILE TEXT: TEXT is at the end of the box line, the last line that
# starts with a prompt mark (U+276F, U+203A, U+2192 or >). With no such
# line, at the end
# of any line. Claude Code 2.1.318 shows a sent "/clear" on a line above the
# box, and the path of the work folder of a new-chat step holds "/new" too.
in_box() {
  _re="(^|[[:space:]]|$(printf '\302\240'))$(kit_text_re "$2")[[:space:]]*\$"
  _box=$(grep -E -f "$tmp/prompt-mark.re" "$1" | tail -n 1)
  if [ -n "$_box" ]; then
    printf '%s\n' "$_box" | grep -Eq -- "$_re"
  else
    grep -Eq -- "$_re" "$1"
  fi
}

# wait_idle SECONDS FILE [TEXT]: answer the KIT_PRE pairs and wait for the
# idle screen. With TEXT, the box line must not show TEXT (in_box). FILE
# gets the last screen. After a turn that sent keys, the wait always looks
# at the screen again, also after the time limit: on a loaded host, one
# turn took 3.5 s, and the wait ended just after the Enter that made the
# screen idle. pre_answer sends each pair 3 times at most, so the wait
# still ends.
wait_idle() {
  _end=$(($(date +%s) + $(clip "$1")))
  while :; do
    alive || { screen "$2"; return 2; }
    screen "$2" || return 3
    if pre_answer "$2"; then
      sleep 1
      continue
    fi
    if is_idle "$2"; then
      [ -n "${3:-}" ] && in_box "$2" "$3" || return 0
    fi
    [ "$(date +%s)" -lt "$_end" ] || return 1
    sleep 1
  done
}

# wait_re RE SECONDS FILE: wait until a line of the screen matches RE.
wait_re() {
  _end=$(($(date +%s) + $(clip "$2")))
  while :; do
    alive || { screen "$3"; return 2; }
    screen "$3" || return 3
    has "$1" "$3" && return 0
    [ "$(date +%s)" -lt "$_end" ] || return 1
    sleep 0.5
  done
}

# wait_busy SECONDS FILE: wait for the busy screen. The screen is busy
# when a line matches KIT_WAIT_REGEX, or when the screen changed at each of
# 3 polls in a row and the box line does not show the prompt. Codex 0.167.2
# drew no busy line while the answer text of a real model came (laptop runs
# of kit 0.21.0 and 0.22.0). busy_by gets "the busy regex" or "screen
# changes". "$tmp/early" gets the screen of about 2 s after the start.
# The time limit does not end a count of changes that has begun, and the
# first 2 reads always count: 4 slow reads can take longer than a short
# limit. At most 3 more reads come after the limit.
# For the tests, AGENT_SIGNALS_SLOW_READ=MS makes each read start later.
busy_by=
wait_busy() {
  _t0=$(date +%s)
  _end=$((_t0 + $(clip "$1")))
  _last=
  _moves=0
  rm -f "$tmp/early"
  while :; do
    alive || { screen "$2"; return 2; }
    case ${AGENT_SIGNALS_SLOW_READ:-} in
      [1-9] | [1-9][0-9] | [1-9][0-9][0-9] | [1-9][0-9][0-9][0-9])
        sleep "$((AGENT_SIGNALS_SLOW_READ / 1000)).$(printf %03d $((AGENT_SIGNALS_SLOW_READ % 1000)))" ;;
    esac
    screen "$2" || return 3
    [ -f "$tmp/early" ] || [ $(($(date +%s) - _t0)) -lt 2 ] || cp "$2" "$tmp/early"
    if has "$KIT_WAIT_REGEX" "$2"; then
      busy_by="the busy regex"
      return 0
    fi
    _sum=$(cksum <"$2")
    if [ -n "$_last" ] && [ "$_sum" != "$_last" ] && ! in_box "$2" "$KIT_PROMPT"; then
      _moves=$((_moves + 1))
    else
      _moves=0
    fi
    _first=$_last
    _last=$_sum
    if [ "$_moves" -ge 3 ]; then
      busy_by="screen changes"
      return 0
    fi
    [ "$(date +%s)" -lt "$_end" ] || [ -z "$_first" ] || [ "$_moves" -gt 0 ] || return 1
    sleep 0.5
  done
}

# moves SECONDS FILE: true when the screen changes two times in SECONDS
# after a base read, or when a read fails two times in a row or does not
# end in time (then the old rule stays: busy). A working agent moves its
# busy line: a spinner or a timer. On 2026-12-14, conpty on windows-11-arm
# kept a stale "Running command..." line of agy 1.5.30 on a screen that
# did not change: the agent was done, but the busy regex matched (Scenarios
# run 49413524250). One change is not enough: one read can catch a screen
# in the middle of a redraw. moves_why gets the reason of a true result.
# Times:
#   - A hard limit of SECONDS + 15 s starts before the base read. The base
#     read, each sleep and each read get only the time to the hard limit.
#   - The window of SECONDS starts when the base read ends, so that a slow
#     read (a new pwsh process for each conpty read on Windows) does not
#     use up the window. A change counts only when its read ends before
#     the end of the window, or when its read is one of the first 3 reads
#     after the base read. A read on windows-11-arm can take more than
#     2 s. Then only one read ends in a window of 5 s, and a moving busy
#     line looks stale (Probes run 50523523556).
# For the tests, AGENT_SIGNALS_SLOW_READ=MS (1 to 9999) makes each read of
# the check start MS ms later, as a slow read does.
# session-step.ps1 (Test-Moves) does the same.
moves_why=
moves() {
  _mhard=$(($(kit_ms) + $(clip $(($1 + 15))) * 1000))
  moves_why="a screen read failed or did not end in time"
  grab_two "$2.0" || return 0
  _mwin=$(($(kit_ms) + $1 * 1000))
  [ "$_mwin" -le "$_mhard" ] || _mwin=$_mhard
  _mchanges=0
  _mreads=0
  while :; do
    sleep 0.5
    grab_two "$2" || return 0
    _mreads=$((_mreads + 1))
    # A read that ends after the window does not count: its change can
    # come after the window. The first 3 reads count also when they end
    # after the window, so that a slow read gets 3 tries.
    _mlate=
    [ "$(kit_ms)" -lt "$_mwin" ] || _mlate=1
    [ -n "$_mlate" ] && [ "$_mreads" -gt 3 ] && return 1
    if ! cmp -s "$2.0" "$2"; then
      _mchanges=$((_mchanges + 1))
      if [ "$_mchanges" -ge 2 ]; then
        moves_why="the screen changed 2 times"
        return 0
      fi
      cp "$2" "$2.0"
    fi
    [ -n "$_mlate" ] && [ "$_mreads" -ge 3 ] && return 1
  done
}

# grab_two FILE: grab_by with the time to the hard limit of moves, and one
# more try when the first read fails and 1 s is left.
grab_two() {
  # With less than 1 s left, no read starts: the result is a failed read.
  # Read-MovesOnce in session-step.ps1 does the same.
  _gms=$((_mhard - $(kit_ms)))
  [ "$_gms" -ge 1000 ] || return 1
  case ${AGENT_SIGNALS_SLOW_READ:-} in
    [1-9] | [1-9][0-9] | [1-9][0-9][0-9] | [1-9][0-9][0-9][0-9])
      # The test delay gets only the time to the hard limit.
      [ "$AGENT_SIGNALS_SLOW_READ" -lt "$_gms" ] && _gms=$AGENT_SIGNALS_SLOW_READ
      sleep "$((_gms / 1000)).$(printf %03d $((_gms % 1000)))"
      [ $((_mhard - $(kit_ms))) -ge 1000 ] || return 1
      ;;
  esac
  grab_by $((_mhard - $(kit_ms))) "$1" && return 0
  [ $((_mhard - $(kit_ms))) -ge 1000 ] || return 1
  grab_by $((_mhard - $(kit_ms))) "$1"
}

# grab_by MS FILE: read the screen into FILE, as "screen" does, but stop the
# read after MS ms. It fails when the read fails, gives an empty screen, or
# does not end in time. It stops each process of a read that it ends.
grab_by() {
  ses screen "$sess" >"$2" 2>/dev/null &
  _gp=$!
  _gend=$(($(kit_ms) + $1))
  while kill -0 "$_gp" 2>/dev/null; do
    if [ "$(kit_ms)" -ge "$_gend" ]; then
      for _k in $(kit_pid_tree "$_gp"); do kill "$_k" 2>/dev/null; done
      wait "$_gp" 2>/dev/null
      return 1
    fi
    sleep 0.1
  done
  wait "$_gp" && [ -s "$2" ]
}

# start_session [ARGS]: start the session with the agent command and ARGS.
keep=
start_session() {
  # A session of this name that did not stop belongs to a step that ended
  # with no cleanup (kill -9 of the step and its script). This step holds
  # the step lock, so no other step uses it: stop it first.
  if [ -d "$KIT_RUN/sessions/$sess" ] && [ ! -f "$KIT_RUN/sessions/$sess/stopped" ]; then
    say "a session of an ended step stayed: stop it"
    ses stop "$sess" >>"$tmp/log" 2>&1
  fi
  # shellcheck disable=SC2086
  ses start "$sess" "$KIT_AGENT" --via "$KIT_BACKEND" --cmd "$cmd${1:+ $1}" \
    ${KIT_ARGS:+--args "$KIT_ARGS"} $keep >"$tmp/start" 2>&1
  _c=$?
  if [ "$_c" -ne 0 ]; then
    say "the session did not start: $(tail -n 1 "$tmp/start")"
    case $(tail -n 1 "$tmp/start") in
      *"needs pyte"*) reason needs-pyte ;;
      *"needs tmux"*) reason needs-tmux ;;
      *) reason session-start ;;
    esac
    [ "$_c" = 3 ] && exit 3
    exit 1
  fi
}

# The values of the login that a welcome box can show. They stay in this
# process. The step never writes them.
login_value() {
  for _f in "$home_dir/.claude.json" "$home_dir/.claude/.claude.json"; do
    [ -r "$_f" ] && sed -n "s/.*\"$1\": *\"\\([^\"]*\\)\".*/\\1/p" "$_f" | head -n 1
  done | head -n 1
}

# blank FILE: print FILE with each line of the Claude welcome box that can
# show a display name or an organisation changed to <blanked by the kit>.
blank() {
  KIT_BLANK_1=$(login_value displayName) KIT_BLANK_2=$(login_value organizationName) awk '
    BEGIN { a = ENVIRON["KIT_BLANK_1"]; b = ENVIRON["KIT_BLANK_2"]; x = "<blanked by the kit>" }
    /Welcome back|Organi[sz]ation/ || (length(a) > 2 && index($0, a)) || (length(b) > 2 && index($0, b)) { print x; next }
    match($0, / \302\267 Claude [A-Z][A-Za-z]*( [A-Za-z]+)? \302\267 /) { print substr($0, 1, RSTART + RLENGTH - 1) x; next }
    { print }' "$1"
}

# save NAME FILE: keep FILE as the screen NAME.
n_screens=0
save() {
  n_screens=$((n_screens + 1))
  if [ "$KIT_AGENT" = claude ]; then
    blank "$2" >"$tmp/screen.$n_screens"
  else
    cp "$2" "$tmp/screen.$n_screens"
  fi
  echo "$1" >"$tmp/screen.$n_screens.name"
}

# end_watch: make the stop file, wait a limited time for the end of the
# watch, then kill it. It sets watch_bad to the reason of a failure. The
# wait reads the wall clock at the end of each turn (a sleep of 0.2 s).
# A turn that took more than 60 s means that the machine slept: it sets
# end_gap. For the tests, AGENT_SIGNALS_CLOCK_JUMP=N with
# AGENT_SIGNALS_CLOCK_JUMP_AT=end adds N s to the first turn.
watch_bad=
end_gap=
end_watch() {
  if [ -z "$watched" ]; then
    return 0
  fi
  : >"$tmp/stop"
  say "end the watch"
  _p=$(date +%s)
  _end=$((_p + END_S))
  if [ "${AGENT_SIGNALS_CLOCK_JUMP_AT:-}" = end ]; then
    case ${AGENT_SIGNALS_CLOCK_JUMP:-} in '' | *[!0-9]*) ;; *) _p=$((_p - AGENT_SIGNALS_CLOCK_JUMP)) ;; esac
  fi
  _dmax=0
  # turn: the wall time of the turn that ends now.
  turn() {
    _now=$(date +%s)
    [ $((_now - _p)) -gt "$_dmax" ] && _dmax=$((_now - _p))
    _p=$_now
  }
  while watching && [ "$(date +%s)" -lt "$_end" ]; do
    sleep 0.2
    turn
  done
  turn
  if [ "$_dmax" -gt 60 ]; then
    end_gap="a turn of the wait for the end of the watch took $_dmax s of wall time (the end of the watch)"
  fi
  if watching; then
    watch_bad='watch-timeout'
    kill "$watch" 2>/dev/null
    _end=$(($(date +%s) + 5))
    while watching && [ "$(date +%s)" -lt "$_end" ]; do sleep 0.2; done
    watching && kill -9 "$watch" 2>/dev/null
  fi
  wait "$watch"
  _c=$?
  watch=
  say "the watch ended, exit $_c"
  if [ -z "$watch_bad" ] && [ "$_c" -ne 0 ]; then
    watch_bad="watch-exit-$_c"
  elif [ -z "$watch_bad" ] && [ ! -s "$tmp/watch.txt" ]; then
    watch_bad='no-guided'
  fi
}

# no_records: true when the guided file shows no changed file (section 1)
# and no record (section 3).
no_records() {
  awk '
    /^### 1\. / { s = 1; next }
    /^### 2\. / { s = 0; next }
    /^### 3\. / { s = 3; next }
    /^### [4-9]\. / { s = 0; next }
    s == 1 && NF { n++ }
    s == 3 && /^== / { n++ }
    END { exit n ? 1 : 0 }' "$tmp/watch.txt"
}

# conditions: the conditions of the session, then the facts of the end:
# the mode lines of the idle screen, the answers of the fake model, and
# the files in the work folder and in the outside folder.
conditions() {
  _s=$KIT_RUN/sessions/$sess
  if [ -s "$_s/conditions" ]; then
    cat "$_s/conditions"
  else
    echo "no conditions file"
  fi
  _m=
  [ -s "$tmp/screen.1" ] && _m=$(grep -iE '(^|[^a-z])mode([^a-z]|$)|shift\+tab to cycle' "$tmp/screen.1" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | head -n 3)
  if [ -n "$_m" ]; then
    printf '%s\n' "$_m" | sed 's/^/mode on the idle screen: /'
  else
    echo "mode on the idle screen: no line names a mode"
  fi
  _fl=$_s/fake-model.log
  [ -z "${KIT_TRACE:-}" ] || _fl=$KIT_TRACE/model-$sess.log
  if [ -s "$_fl" ]; then
    sed 's/^[0-9]\{13\} //' "$_fl" | awk '$1 == "POST" { $1 = $2 = $3 = ""; sub(/^ +/, ""); n[$0]++ } END { for (k in n) print n[k] " " k }' \
      | sort -k2 | awk '{ c = $1; $1 = ""; sub(/^ /, ""); s = s (s ? ", " : "") $0 " " c } END { print "fake model answers: " (s ? s : "none") }'
  fi
  [ -z "$work_files" ] || echo "files in the work folder at the end: $work_files"
  if [ -n "$outside" ]; then
    _f=$(ls -A "$outside" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')
    echo "outside folder in a temp folder: $(kit_temp_place "$outside")"
    echo "files in the outside folder at the end: ${_f:-none}"
  fi
}

# list_work: the names in the work folder, or "none". "kit session stop"
# deletes the folder, so the step reads it before the stop.
work_files=
list_work() {
  [ -n "${work:-}" ] && [ -d "$work" ] || return 0
  work_files=$(ls -A "$work" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')
  work_files=${work_files:-none}
}

# clock_gap: the clock gap that the watch saw (its "kit: clock gap" line)
# or that end_watch saw, or nothing.
clock_gap() {
  _l=$(grep -h '^kit: clock gap: ' "$tmp/watch.log" 2>/dev/null | head -n 1)
  if [ -n "$_l" ]; then
    echo "${_l#kit: clock gap: } (the guided watch)"
  elif [ -n "$end_gap" ]; then
    echo "$end_gap"
  fi
}

# AGENT_ERROR_RE: the lines of an agent that cannot work: a key that is
# not valid, a login request, a usage limit or an API error. Laptop runs of
# kit 0.25.0 showed "API key not valid" (Gemini CLI) and kit 0.22.0 showed
# "You've hit your usage limit" (Cursor CLI), with ok results. Kit 0.25.1
# on Windows showed "Error: Authentication error" (Cursor CLI), with the
# results no-busy and "ok no-dialog". That rule needs "Error: " at the
# start of the line, after white space or marks only, so that answer text
# such as "Authentication error handling" or "See Error: Authentication
# error in the logs." is not an agent error. A tool that reads this rule
# tests each line (grep, or Python re.M).
AGENT_ERROR_RE='API Error|API key not valid|[Ii]nvalid API key|Enter Gemini API Key|hit your usage limit|[Uu]sage limit reached|[Qq]uota exceeded|RESOURCE_EXHAUSTED|401 Unauthorized|[Aa]uthentication (failed|required)|^[^A-Za-z0-9]*Error: [Aa]uthentication error|[Nn]ot (logged|signed) in|Please (log in|login|sign in|run /login)'
# agent_error: the first line of a kept screen that matches AGENT_ERROR_RE,
# at most 120 characters, or nothing.
agent_error() {
  _i=1
  while [ "$_i" -le "$n_screens" ]; do
    _l=$(grep -E -m 1 -- "$AGENT_ERROR_RE" "$tmp/screen.$_i" 2>/dev/null | sed 's/^[[:space:]]*//' | cut -c1-120)
    [ -n "$_l" ] && { printf '%s\n' "$_l"; return 0; }
    _i=$((_i + 1))
  done
  return 0
}

# finish RESULT: end the watch, stop the session, and write the output
# file. RESULT is ok or fail.
finish() {
  _r=$1
  end_watch
  list_work
  say "stop the session"
  ses stop "$sess" >>"$tmp/log" 2>&1
  if [ -n "$watch_bad" ]; then
    [ "$_r" = fail ] || why=$watch_bad
    _r=fail
  fi
  _err=$(agent_error)
  if [ -n "$_err" ]; then
    say "the agent shows an error: $_err"
    _r=fail
    why=agent-error
  fi
  _gap=$(clock_gap)
  if [ -n "$_gap" ]; then
    say "clock gap: $_gap"
    _r=fail
    why=clock-gap
  fi
  if [ "$_r" = ok ] && [ -z "$why" ] && no_records; then
    why=no-records
  fi
  {
    echo "agent-signals session step: $KIT_STEP@$KIT_BACKEND, $(date -u +%Y%m%dT%H%M%SZ)"
    echo "kind: $KIT_KIND"
    echo "agent: $KIT_AGENT"
    echo "home: ${KIT_HOME:-}"
    if [ "${KIT_HOME:-}" = fixture ]; then
      echo "model: fake-model.py with fixed answers. No real model ran."
    fi
    echo "result: $_r${why:+ $why}"
    [ -z "$_gap" ] || echo "clock gap: $_gap"
    if [ "$KIT_AGENT" = claude ]; then
      echo "screens: the kit blanks each welcome box line that can show a display name or an organisation. No real screen was measured."
    fi
    echo
    echo "################ conditions"
    conditions
    echo
    echo "################ guided step"
    if [ -s "$tmp/watch.txt" ]; then
      cat "$tmp/watch.txt"
    else
      echo "no guided-step file. Its output:"
      cat "$tmp/watch.log" 2>/dev/null
    fi
    _i=1
    while [ "$_i" -le "$n_screens" ]; do
      echo
      echo "################ screen: $(cat "$tmp/screen.$_i.name")"
      # The screen with no blank lines at its end.
      awk 'NF { while (b > 0) { print ""; b-- } print; next } { b++ }' "$tmp/screen.$_i"
      _i=$((_i + 1))
    done
    echo
    echo "################ log"
    cat "$tmp/log"
  } >"$KIT_OUT"
  [ -n "$why" ] && reason "$why"
  [ "$_r" = ok ] && exit 0
  exit 1
}

# stop_now REASON: keep the last screen and end the step with "fail".
stop_now() {
  why=$1
  say "the step fails: $1"
  [ -s "$tmp/s" ] && save last "$tmp/s"
  finish fail
}

# bad CODE: end the step for the code 2 or 3 of a wait function.
bad() {
  case $1 in
    2) stop_now agent-ended ;;
    3) stop_now screen-failed ;;
  esac
}

# broken: end the step after a failed send or key.
broken() {
  alive || stop_now agent-ended
  stop_now send-failed
}

# keys_answer KEYS: send the keys, as "keys" does. The state "answer" gets
# the time just before the send, and only when the send works.
keys_answer() {
  [ -n "$1" ] || return 0
  _t=$(kit_ms)
  keys "$1"
  kit_trace_state answer "$_t"
}

# send TEXT: type TEXT and push Enter. Codex can keep the text in its box and
# drop an Enter just after the first idle screen (fact 76). So the step waits
# 2 s, and looks for the text at the start of a word on the screen. A plain
# search finds "/new" in the path of the work folder. Claude Code puts a
# no-break space (C2 A0) after its box mark while the box holds text, and
# [[:space:]] does not match it in all locales. When the text is not
# there, the step clears the box with C-u and types the text again, so that a
# slow agent does not get it twice. It tries three times, then it presses
# Enter. Then, when the screen shows the text and is not idle, busy or a
# dialog, the box still holds the text: the step presses Enter again. The idle
# text of Codex shows only when its box is empty. The idle regex of Claude Code
# matches with text in the box, so this rule never fires there.
send() {
  sleep "$(clip 2)"
  _want="(^|[[:space:]]|$(printf '\302\240'))$(kit_text_re "$(printf '%s' "$1" | cut -c1-24)")"
  _try=0
  _seen=
  while [ "$_try" -lt 3 ] && [ -z "$_seen" ]; do
    if [ "$_try" -gt 0 ]; then
      say "the prompt is not on the screen. Clear the box and type it again"
      ses key "$sess" C-u >/dev/null || broken
      sleep 0.3
    fi
    _try=$((_try + 1))
    ses send "$sess" "$1" >/dev/null || broken
    _n=0
    while [ "$_n" -lt 6 ] && [ -z "$_seen" ]; do
      screen "$tmp/box" || broken
      grep -Eq -- "$_want" "$tmp/box" && _seen=yes
      [ -n "$_seen" ] || sleep 0.5
      _n=$((_n + 1))
    done
  done
  [ -n "$_seen" ] || say "the prompt did not show on the screen in $_try tries"
  ses key "$sess" Enter >/dev/null || broken
  kit_trace_state prompt
  _n=0
  while [ "$_n" -lt 3 ]; do
    _n=$((_n + 1))
    sleep 1
    screen "$tmp/box" || broken
    grep -Eq -- "$_want" "$tmp/box" || break
    has "$KIT_IDLE_REGEX" "$tmp/box" && break
    has "${KIT_BUSY_REGEX:-}" "$tmp/box" && break
    has "${KIT_DIALOG_REGEX:-}" "$tmp/box" && break
    has "${KIT_WAIT_REGEX:-}" "$tmp/box" && break
    say "the box still holds the prompt. Press Enter again"
    ses key "$sess" Enter >/dev/null || broken
  done
}

# keys KEYS: send the keys of a space list, as tmux names them.
keys() {
  [ -n "$1" ] || return 0
  # shellcheck disable=SC2086
  ses key "$sess" $1 >/dev/null || broken
}

why=
: >"$tmp/log"
: >"$tmp/s"
# The outside folder: a new folder that is not in the work folder. The text
# @OUTSIDE@ in the prompt becomes the path of a file in it.
outside=
case ${KIT_PROMPT:-} in
  *@OUTSIDE@*)
    # Next to the work folder, so that it is also out of the temp folders.
    outside=$(kit_work_root "$KIT_RUN")/$sess.outside
    rm -rf "$outside"
    mkdir -p "$outside"
    KIT_PROMPT=$(printf '%s' "$KIT_PROMPT" | awk -v o="$outside/agent-signals-write.txt" '{ gsub(/@OUTSIDE@/, o); print }')
    ;;
esac
# The unsent text: the text after @UNSENT@ in a permission prompt. The
# step types it after the prompt and sends no Enter for it until the
# dialog was held.
unsent=
case $KIT_KIND:${KIT_PROMPT:-} in
  permission:*@UNSENT@*)
    unsent=${KIT_PROMPT#*@UNSENT@}
    KIT_PROMPT=${KIT_PROMPT%%@UNSENT@*}
    ;;
esac
say "start a session of $KIT_AGENT on $KIT_BACKEND"
start_session
work=$(cat "$KIT_RUN/sessions/$sess/work")
mode=$(cat "$KIT_RUN/sessions/$sess/home-mode" 2>/dev/null)
home_dir=$HOME
[ "$mode" = real ] || home_dir=$KIT_RUN/home/$sess
say "wait for the idle screen ($IDLE_S s)"
wait_idle "$IDLE_S" "$tmp/s"
rc=$?
bad "$rc"
if [ "$rc" -ne 0 ]; then
  stop_now no-idle
fi
kit_trace_state idle
save idle "$tmp/s"

# The scope of the watch: the work folder, the throwaway home, and the
# project folder of the agent for the work folder. Claude Code can make
# that folder after the first prompt, so it need not exist now. It names
# the folder by the path with each character that is not a letter or a
# digit changed to "-".
set -- --scope "$work"
[ "$mode" != real ] && [ -d "$home_dir" ] && set -- "$@" --scope "$home_dir"
if [ "$KIT_AGENT" = claude ]; then
  for w in "$work" "$(cd "$work" && pwd -P)"; do
    set -- "$@" --scope-new "$home_dir/.claude/projects/$(printf '%s' "$w" | tr -c 'A-Za-z0-9' '-')"
  done
fi

wsecs=$(clip "$WATCH_S")
say "start the guided watch ($wsecs s at most)"
# "{ exec ...; } &" makes $! the pid of the watch in each shell.
{ exec sh "$KIT_ROOT/probes/run.sh" --guided "$KIT_KIND" "$KIT_AGENT" --wait "$wsecs" \
  --pids "$KIT_RUN/pids" --files-of-pids "$@" --stop-file "$tmp/stop" --out "$tmp/watch.txt"; } \
  </dev/null >"$tmp/watch.log" 2>&1 &
watch=$!
watched=yes
end=$(($(date +%s) + $(clip 60)))
until grep -q '^kit: watch starts' "$tmp/watch.log"; do
  if ! watching; then
    say "the guided watch stopped before it started: $(tail -n 1 "$tmp/watch.log")"
    # The watch stops when it finds no agent. Then the agent is the cause.
    alive || stop_now agent-ended
    stop_now no-watch
  fi
  if [ "$(date +%s)" -gt "$end" ]; then
    say "the guided watch did not start in time"
    stop_now no-watch
  fi
  sleep 0.2
done
say "the watch runs"

case $KIT_KIND in
  permission)
    say "send the prompt, wait for the dialog ($WAIT_S s)"
    send "$KIT_PROMPT"
    if [ -n "$unsent" ]; then
      say "type the unsent text, with no Enter"
      ses send "$sess" "$unsent" >/dev/null || broken
      sleep 1
      screen "$tmp/s" || stop_now screen-failed
      save "unsent text" "$tmp/s"
    fi
    wait_re "$KIT_WAIT_REGEX" "$WAIT_S" "$tmp/s"
    rc=$?
    bad "$rc"
    if [ "$rc" -eq 0 ]; then
      kit_trace_state dialog
      watching || why=dialog-after-watch
      save dialog "$tmp/s"
      say "the dialog shows. Hold it for $HOLD_S s"
      sleep "$(clip "$HOLD_S")"
      alive || stop_now agent-ended
      sent="send: $KIT_ANSWER"
    else
      save last "$tmp/s"
      why=no-dialog
      if has "${KIT_BUSY_REGEX:-}" "$tmp/s" && moves 5 "$tmp/m"; then
        # The agent still works: a dialog can come later.
        why=busy-at-end
        sent="no dialog in $WAIT_S s, and the agent is busy ($moves_why). Send: $KIT_ANSWER"
      elif has "${KIT_BUSY_REGEX:-}" "$tmp/s"; then
        sent="no dialog in $WAIT_S s. A busy line shows, but the screen did not change in 5 s: a stale line. Send: $KIT_ANSWER"
      else
        sent="no dialog in $WAIT_S s. Send: $KIT_ANSWER"
      fi
    fi
    # The Enter of the unsent text goes only to a dialog. With no dialog, a
    # busy agent would queue the text as a second prompt, and the step
    # would use one more model turn than its cost.
    if [ -n "$unsent" ] && [ "$rc" -eq 0 ]; then
      say "send Enter for the unsent text"
      keys Enter
      sleep 2
      screen "$tmp/s" || stop_now screen-failed
      save "after Enter" "$tmp/s"
    elif [ -n "$unsent" ]; then
      say "no dialog: send no Enter for the unsent text"
    fi
    # The log line of the answer comes after the Enter of the unsent text,
    # in the order of the keys.
    say "$sent"
    keys_answer "${KIT_ANSWER:-}"
    sleep 1
    wait_idle "$AFTER_S" "$tmp/s"
    rc=$?
    bad "$rc"
    if [ "$rc" -ne 0 ]; then
      say "no idle screen after the answer"
      why=${why:-no-idle-after}
    else
      kit_trace_state idle-after
    fi
    save after "$tmp/s"
    if [ "$why" = busy-at-end ]; then
      finish fail
    fi
    ;;
  new-chat)
    say "send $KIT_PROMPT, wait for idle ($WAIT_S s)"
    send "$KIT_PROMPT"
    sleep 2
    wait_idle "$WAIT_S" "$tmp/s" "$KIT_PROMPT"
    rc=$?
    bad "$rc"
    if [ "$rc" -ne 0 ]; then
      stop_now prompt-on-screen
    fi
    save after "$tmp/s"
    ;;
  interrupt)
    say "send the prompt, wait for the busy screen ($WAIT_S s)"
    send "$KIT_PROMPT"
    # Look for the busy screen from the send on. Codex shows its busy line
    # only until the answer text starts, and that can be in 1 s. The
    # screen at 2 s shows what the agent drew when no busy screen came.
    wait_busy "$WAIT_S" "$tmp/s"
    rc=$?
    [ -f "$tmp/early" ] || cp "$tmp/s" "$tmp/early" 2>/dev/null || : >"$tmp/early"
    bad "$rc"
    if [ "$rc" -ne 0 ]; then
      save "2 s after the prompt" "$tmp/early"
      keys_answer "${KIT_ANSWER%% *}"
      stop_now no-busy
    fi
    say "busy: seen by $busy_by"
    kit_trace_state busy
    save busy "$tmp/s"
    for k in ${KIT_ANSWER:-}; do
      say "send $k"
      keys_answer "$k"
      sleep 2
      screen "$tmp/s" || stop_now screen-failed
      save "after $k" "$tmp/s"
    done
    ;;
  resume)
    say "send a short prompt, wait for idle ($WAIT_S s)"
    send "Reply with the word ok."
    sleep 2
    wait_idle "$WAIT_S" "$tmp/s"
    rc=$?
    bad "$rc"
    if [ "$rc" -ne 0 ]; then
      say "no idle screen before the stop"
      why=no-idle-before-stop
    fi
    save "before stop" "$tmp/s"
    say "stop the session, and start it again with: $KIT_PROMPT"
    ses stop "$sess" --keep >>"$tmp/log" 2>&1
    keep=--keep
    start_session "${KIT_PROMPT:-}"
    keep=
    watching || why=${why:-restart-outside-watch}
    used=
    wait_idle "$IDLE_S" "$tmp/s"
    rc=$?
    bad "$rc"
    if [ "$rc" -ne 0 ]; then
      stop_now no-idle
    fi
    save after "$tmp/s"
    ;;
  *)
    reason "unknown-kind-$KIT_KIND"
    exit 1
    ;;
esac
finish ok
