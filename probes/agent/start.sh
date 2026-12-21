#!/bin/sh
# kit start [--home real|throwaway|fixture] [--unattended] [--skip-agent AGENT]...
#   [--out DIR]: make a new run folder
# DIR/agent-signals-run-<os>-<time>/ with mode 0700, write its path to
# DIR/.agent-signals-run and KIT_ROOT/.agent-signals-run, and print
# "run: <path>" as the last line. With no --out, DIR is the current
# folder. When the current folder cannot hold a run (for example, it is
# in a git work tree), DIR is the folder that holds the kit folder. When
# that folder also cannot hold it, the command refuses. The later commands
# find the run from AGENT_SIGNALS_RUN or the file .agent-signals-run.
#
# It refuses (exit 2) a DIR that does not belong to the user, that other
# accounts can write to, or that is in ~/.claude, ~/.codex, ~/.gemini,
# ~/.cursor or a git work tree.
#
# The run folder holds manifest.tsv. Its first lines are the facts of the
# run, one "meta<tab>KEY<tab>VALUE" line each: kit, os, os_version, cpu,
# home, machine, unattended, orchestrator, start, and on macOS in an
# unattended run awake (kit_awake in lib.sh: caffeinate, or why the kit
# cannot use it). The machine is "ci" on a GitHub Actions runner
# (GITHUB_ACTIONS=true), else "real".
# With --unattended, no person
# watches the run: "kit plan" and "kit step" skip each step that needs the
# operator or the screen of the operator, with the reason "unattended".
# Each --skip-agent AGENT adds the line "meta<tab>skip_agent<tab>AGENT".
# Then "kit plan" and "kit step" skip each step of that agent, with the
# reason "by-operator". The operator names these agents in the answer to
# the pre-run checklist. An agent that the kit does not know is bad use
# (exit 2). "kit step" adds the step lines, and "kit edit" the
# edit lines. The manifest never holds the host name, the account name or
# the home folder.
set -u
. "$(dirname "$0")/lib.sh"

home=real
out=
unattended=no
skipped=
while [ "$#" -gt 0 ]; do
  case $1 in
    --home | --out)
      [ "$#" -ge 2 ] || kit_die "$KIT_USAGE" "$1 needs a value"
      [ "$1" = --home ] && home=$2 || out=$2
      shift 2
      ;;
    --unattended)
      unattended=yes
      shift
      ;;
    --skip-agent)
      [ "$#" -ge 2 ] || kit_die "$KIT_USAGE" "$1 needs an agent name"
      why=$(kit_skip_agent_problem "$2")
      [ -z "$why" ] || kit_die "$KIT_USAGE" "$why"
      case " $skipped " in *" $2 "*) ;; *) skipped="${skipped:+$skipped }$2" ;; esac
      shift 2
      ;;
    *) kit_die "$KIT_USAGE" "usage: kit start [--home real|throwaway|fixture] [--unattended] [--skip-agent AGENT]... [--out DIR]" ;;
  esac
done
case $home in real | throwaway | fixture) ;; *) kit_die "$KIT_USAGE" "--home needs real, throwaway or fixture" ;; esac
if [ -n "$out" ]; then
  why=$(kit_dir_problem "$out")
  [ -z "$why" ] || kit_die "$KIT_USAGE" "cannot use the folder $out: $why"
else
  # No --out: the current folder, else the folder that holds the kit.
  why=$(kit_dir_problem .)
  out=.
  if [ -n "$why" ]; then
    why2=$(kit_dir_problem "$KIT_ROOT/..")
    [ -z "$why2" ] || kit_die "$KIT_USAGE" "cannot use the current folder ($why) or the folder of the kit ($why2). Give a folder with --out DIR"
    out=$KIT_ROOT/..
  fi
fi

dir=$(cd "$out" && pwd -P)
os=$(kit_os)
run=$dir/agent-signals-run-$os-$(date -u +%Y%m%dT%H%M%SZ)
# A home that is not real needs a work root out of the real home (kit_in_home
# in lib.sh). Refuse before the run folder exists.
if [ "$home" != real ] && kit_in_home "$(kit_work_root "$run")"; then
  kit_die "$KIT_USAGE" "the work folders would be in the real home ($(kit_work_root "$run")), and the home is $home. Set AGENT_SIGNALS_WORK to a folder out of the home and out of the temp folders, or give --out out of the temp folders"
fi
umask 077
mkdir "$run" 2>/dev/null || kit_die "$KIT_FAIL" "cannot make the run folder $run"
chmod 700 "$run"
{
  printf 'meta\tkit\t%s\n' "$(kit_version)"
  printf 'meta\tos\t%s\n' "$os"
  printf 'meta\tos_version\t%s\n' "$(kit_os_version | tr '\t' ' ')"
  printf 'meta\tcpu\t%s\n' "$(kit_cpu)"
  printf 'meta\thome\t%s\n' "$home"
  if [ "${GITHUB_ACTIONS:-}" = true ]; then printf 'meta\tmachine\tci\n'; else printf 'meta\tmachine\treal\n'; fi
  printf 'meta\tunattended\t%s\n' "$unattended"
  printf 'meta\torchestrator\t%s\n' "$(kit_orchestrator)"
  printf 'meta\tstart\t%s\n' "$(kit_now)"
  awake=$(kit_awake "$os" "$unattended")
  [ -z "$awake" ] || printf 'meta\tawake\t%s\n' "$awake"
  for a in $skipped; do printf 'meta\tskip_agent\t%s\n' "$a"; done
} >"$run/manifest.tsv"
kit_json "$run"
kit_summary "$run"
echo "$run" >"$dir/.agent-signals-run"
# Also in the folder of the kit, so that a command in another folder finds
# the run.
[ "$dir" = "$(cd "$KIT_ROOT" && pwd -P)" ] || echo "$run" >"$KIT_ROOT/.agent-signals-run" 2>/dev/null || true
echo "run: $run"
