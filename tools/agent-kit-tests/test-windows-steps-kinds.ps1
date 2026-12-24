# The kinds and the failures of the session steps on Windows (no dialog,
# new-chat, interrupt, a busy screen, a clock gap), on the first backend.
# windows-steps-lib.ps1 has the setup.
. (Join-Path $env:ROOT 'tools/agent-kit-tests/windows-steps-lib.ps1')

try {
    if ($have.Count -gt 0) {
        $b = $have[0]
        # test_no_dialog_is_not_a_failure. The windows column gives Tab as
        # the send key, so the stub gets no Enter and draws no dialog.
        Expect-Kit "${b}: the no-dialog step exits 0" 0 'step' "nodialog-claude@$b"
        Expect-Line "${b}: the no-dialog step prints ok no-dialog" "^step: nodialog-claude@$b ok no-dialog$" $out
        $f = Get-StepFile "*-nodialog-claude@$b.txt"
        Expect-Line "${b}: no-dialog keeps the last screen" '^### screen last$' $f
        Expect-Line "${b}: the send key is Tab" '^send key: Tab$' $f
        $log = @(Get-ChildItem -Path (Join-Path $h '.claude\projects') -Recurse -Filter 'keys.jsonl' -File | Sort-Object LastWriteTimeUtc | Select-Object -Last 1)[0].FullName
        $keyLines = @((Get-Text $log) -split '\r?\n' | Where-Object { $_ })
        if ($keyLines -contains 'key Tab' -and $keyLines -notcontains 'key Enter') { Pass "${b}: the stub got Tab, not Enter" } else { Fail "${b}: the stub got Tab, not Enter" ($keyLines -join ',') }

        # A prompt that starts with "/" gets Enter, also with send=Tab.
        Expect-Kit "${b}: the new-chat step exits 0" 0 'step' "newchat-claude@$b"
        $f = Get-StepFile "*-newchat-claude@$b.txt"
        Expect-Line "${b}: a slash prompt gets Enter" '^send key: Enter$' $f
        Expect-Line "${b}: the new-chat step keeps the after screen" '^### screen after$' $f

        # The prompt text stays on the screen: no new chat.
        Expect-Kit "${b}: new-chat with the prompt on the screen fails" 1 'step' "stays-claude@$b"
        Expect-Line "${b}: the reason is prompt-on-screen" "^step: stays-claude@$b fail prompt-on-screen$" $out

        # no-dialog is only for permission.
        Expect-Kit "${b}: interrupt with no busy screen fails" 1 'step' "nobusy-claude@$b"
        Expect-Line "${b}: the reason is no-busy" "^step: nobusy-claude@$b fail no-busy$" $out

        # Answer text with no busy line, as Codex 0.167.2 drew it on a real
        # model: the screen changes show the busy turn.
        Expect-Kit "${b}: interrupt of a stream exits 0" 0 'step' "stream-claude@$b"
        $f = Get-StepFile "*-stream-claude@$b.txt"
        Expect-Line "${b}: the screen changes saw the stream" 'busy: seen by screen changes$' $f
        if ($f -and -not (Select-String -LiteralPath $f -Pattern 'busy: seen by' -Quiet)) {
            Get-Content -LiteralPath $f | Select-Object -Last 60 | ForEach-Object { "  | $_" }
        }
        Expect-Line "${b}: Escape ended the stream" '^interrupted$' $f

        # A line with no wait_regex is not measured.
        Expect-Kit "${b}: a line with no wait_regex skips" 3 'step' "unmeasured-claude@$b"
        Expect-Line "${b}: the reason is unmeasured" "^step: unmeasured-claude@$b skip unmeasured$" $out

        # The agent writes no file: the step is ok, and says so.
        Expect-Kit "${b}: a step with no records exits 0" 0 'step' "norecords-agy@$b"
        # In Windows PowerShell 5.1, the watch sees one file of about 1.5 MB
        # below a scope folder. The stub does not write it. The path is
        # masked, so the file is not identified. So this case holds only in
        # PowerShell 7.
        if ($PSVersionTable.PSVersion.Major -ge 6) {
            Expect-Line "${b}: the reason is no-records" "^step: norecords-agy@$b ok no-records$" $out
        } else {
            Expect-Line "${b}: the step with one changed file is ok" "^step: norecords-agy@$b ok$" $out
        }

        # The agent ends in the step.
        $killPs1 = Join-Path $T 'kill.ps1'
        New-TextFile $killPs1 (@(
                '$end = (Get-Date).AddSeconds(60)'
                '$f = $null'
                'while (-not $f -and (Get-Date) -lt $end) {'
                "  `$f = @(Get-ChildItem -Path '$run\sessions\st-*\pid' -File -ErrorAction SilentlyContinue | Where-Object { -not (Test-Path -LiteralPath (Join-Path `$_.DirectoryName 'stopped')) }) | Select-Object -First 1"
                '  Start-Sleep -Milliseconds 300'
                '}'
                'Start-Sleep -Seconds 4'
                'if ($f) { Stop-Process -Id ([int](Get-Content -LiteralPath $f.FullName)) -Force }'
            ) -join "`r`n")
        $killer = Start-Process -FilePath $Exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$killPs1`"") -WindowStyle Hidden -PassThru
        Expect-Kit "${b}: a step whose agent ends fails" 1 'step' "ended-claude@$b"
        Expect-Line "${b}: the reason is agent-ended" "^step: ended-claude@$b fail agent-ended$" $out
        Stop-Process -Id $killer.Id -Force -ErrorAction SilentlyContinue

        # The cases below use a watch of 4 s, as test-steps.sh does. A step
        # takes about 45 s on the slow runners, so only the cases that need
        # session-step.ps1 run as a step. The other cases run the guided
        # watch alone, as test-steps.sh does.
        $env:AGENT_SIGNALS_WATCH = '4'

        # Invoke-Jump STEP JUMP AT NAME WANT: the step with a fake jump of
        # the wall clock (AGENT_SIGNALS_CLOCK_JUMP and _AT), as when the
        # machine sleeps.
        function Invoke-Jump([string]$Step, [string]$Jump, [string]$At, [string]$Name, [int]$Want) {
            $env:AGENT_SIGNALS_CLOCK_JUMP = $Jump
            if ($At) { $env:AGENT_SIGNALS_CLOCK_JUMP_AT = $At } else { Remove-Item Env:\AGENT_SIGNALS_CLOCK_JUMP_AT -ErrorAction SilentlyContinue }
            try { Expect-Kit "${b}: ${Name}: the step exits $Want" $Want 'step' "$Step@$b" }
            finally { Remove-Item Env:\AGENT_SIGNALS_CLOCK_JUMP, Env:\AGENT_SIGNALS_CLOCK_JUMP_AT -ErrorAction SilentlyContinue }
        }

        # test_busy_at_end: no dialog, but the last screen shows the busy
        # text. The agent still works, so the step is not ok no-dialog. The
        # step also has a bad jump value (9x) for the end of the watch. The
        # kit ignores it, so the result is not clock-gap.
        Invoke-Jump 'busyend-claude' '9x' 'end' 'busy at end' 1
        Expect-Line "${b}: busy at end: the step is fail busy-at-end" "^step: busyend-claude@$b fail busy-at-end$" $out
        $f = Get-StepFile "*-busyend-claude@$b.txt"
        Expect-Line "${b}: busy at end: the file has the result" '^result: fail busy-at-end$' $f
        Expect-Line "${b}: busy at end: the file keeps the last screen" '^### screen last$' $f
        Expect-Line "${b}: busy at end: the last screen shows the busy text" 'esc to interrupt' $f
        Expect-NoLine "${b}: busy at end: the step has no error" '^t=\S+ error: ' $f
        Expect-NoLine "${b}: bad jump: the kit ignores it" '^clock gap: ' $f
        # On a failure, show the result and the log of the step, so that the
        # CI log tells why.
        if (-not (Select-String -LiteralPath $f -Pattern '^result: fail busy-at-end$' -Quiet)) { Show-StepLog $f }

        # test_busy_slow_read: each screen read of the busy check starts 2 s
        # later. Conpty reads on windows-11-arm took more than 2 s (Probes
        # run 50523523556). The busy line moves, so the step is still
        # busy-at-end.
        $env:AGENT_SIGNALS_SLOW_READ = '2000'
        try { Expect-Kit "${b}: slow read: the step exits 1" 1 'step' "busyend-claude@$b" }
        finally { Remove-Item Env:\AGENT_SIGNALS_SLOW_READ -ErrorAction SilentlyContinue }
        Expect-Line "${b}: slow read: the step is fail busy-at-end" "^step: busyend-claude@$b fail busy-at-end$" $out
        $f = Get-StepFile "*-busyend-claude@$b.txt"
        Expect-Line "${b}: slow read: the log names 2 screen changes" 'the agent is busy \(the screen changed 2 times\)$' $f
        if (-not (Select-String -LiteralPath $f -Pattern '^result: fail busy-at-end$' -Quiet)) { Show-StepLog $f }

        # test_stale_busy_line: no dialog, and the last screen shows the
        # busy text, but the screen does not change. That is a stale line,
        # as agy 1.5.30 left under conpty on windows-11-arm (Scenarios run
        # 49413524250): the step is ok no-dialog.
        Expect-Kit "${b}: stale busy line: the step exits 0" 0 'step' "stalebusy-claude@$b"
        Expect-Line "${b}: stale busy line: the step is ok no-dialog" "^step: stalebusy-claude@$b ok no-dialog$" $out
        $f = Get-StepFile "*-stalebusy-claude@$b.txt"
        Expect-Line "${b}: stale busy line: the log names the stale line" 'the screen did not change in 5 s: a stale line$' $f
        if (-not (Select-String -LiteralPath $f -Pattern '^result: ok no-dialog$' -Quiet)) { Show-StepLog $f }

        # test_clock_gap: the first turn of the watch at 2 s of counted time
        # takes 600 s more wall time. The step fails with clock-gap and
        # gives the size. The rule is for each turn, so the position of the
        # jump does not change the code path: no case for a late jump.
        Invoke-Jump 'permission-claude' '600' '' 'clock gap' 1
        $f = Get-StepFile "*-permission-claude@$b.txt"
        Expect-Line "${b}: clock gap: the step is fail clock-gap" "^step: permission-claude@$b fail clock-gap$" $out
        # This case failed at random on windows-11-arm with another reason.
        # Print the result and the log of the step when it fails.
        if (-not (Select-String -LiteralPath $out -Pattern 'fail clock-gap$' -Quiet)) {
            Get-Content -LiteralPath $out | Select-Object -Last 3 | ForEach-Object { "  | $_" }
            if ($f) { Get-Content -LiteralPath $f | Select-String -Pattern '^t=' | Select-Object -Last 15 | ForEach-Object { "  log| $_" } }
        }
        Expect-Line "${b}: clock gap: the file has the result" '^result: fail clock-gap$' $f
        Expect-Line "${b}: clock gap: the file gives the size" '^clock gap: a turn of the watch took [0-9]+ s of wall time, at 2 s of counted time \(the guided watch\)$' $f
        Expect-Line "${b}: clock gap: the guided step has the gap line" '^watch: clock gap of [0-9]+ s: ' $f
        $g = 0
        $gm = Select-String -LiteralPath $f -Pattern '^watch: clock gap of ([0-9]+) s: ' | Select-Object -First 1
        if ($gm) { $g = [int]$gm.Matches[0].Groups[1].Value }
        if ($g -ge 600) { Pass "${b}: clock gap: the size holds the jump" } else { Fail "${b}: clock gap: the size holds the jump" "$g" }

        # test_clock_gap_at_the_end: the wait of the step for the end of the
        # watch takes 100 s more wall time.
        Invoke-Jump 'permission-claude' '100' 'end' 'end gap' 1
        $f = Get-StepFile "*-permission-claude@$b.txt"
        Expect-Line "${b}: end gap: the step is fail clock-gap" "^step: permission-claude@$b fail clock-gap$" $out
        Expect-Line "${b}: end gap: the file gives the size" '^clock gap: a turn of the wait for the end of the watch took [0-9]+ s of wall time \(the end of the watch\)$' $f
        Expect-NoLine "${b}: end gap: the watch saw no gap" '^watch: clock gap' $f
        # This case failed on windows-11-arm with no clock-gap result: show
        # the result and the log of the step then.
        if (-not (Select-String -LiteralPath $f -Pattern '^result: fail clock-gap$' -Quiet)) { Show-StepLog $f }

        # Invoke-Watch NAME JUMP AT: the guided watch alone (probes\run.ps1)
        # for 4 s on the other stub, with a fake jump of the wall clock. The
        # console is in $T\NAME.log, the file in $T\NAME.txt. The watch
        # ends before the function returns.
        $otherPids = Join-Path $T 'other.pids'
        New-TextFile $otherPids "$($other.Id)`n"
        function Invoke-Watch([string]$Name, [string]$Jump, [string]$At) {
            $env:AGENT_SIGNALS_CLOCK_JUMP = $Jump
            $env:AGENT_SIGNALS_CLOCK_JUMP_AT = $At
            $ErrorActionPreference = 'Continue'
            $c = -1
            try {
                & $Exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $env:ROOT 'probes\run.ps1') -Guided permission claude -Wait 4 -PidsFile $otherPids -StateHome $h -Out (Join-Path $T "$Name.txt") *> (Join-Path $T "$Name.log")
                $c = $LASTEXITCODE
            } finally { Remove-Item Env:\AGENT_SIGNALS_CLOCK_JUMP, Env:\AGENT_SIGNALS_CLOCK_JUMP_AT -ErrorAction SilentlyContinue }
            Expect-Code "${b}: ${Name}: the watch exits 0" 0 $c
            if ($c -ne 0) { Get-Content -LiteralPath (Join-Path $T "$Name.log") -ErrorAction SilentlyContinue | Write-Output }
        }

        # test_clock_gap_in_the_snapshot: the "after" snapshot of the watch
        # takes 100 s more wall time. The step reads this "kit: clock gap"
        # line as it reads the line of test_clock_gap.
        Invoke-Watch 'snapshot' '100' 'snapshot'
        Expect-Line "${b}: snapshot gap: the watch prints the gap" '^kit: clock gap: the after snapshot of the watch took [0-9]+ s of wall time, at [0-9]+ s of counted time$' (Join-Path $T 'snapshot.log')
        Expect-Line "${b}: snapshot gap: the file has the gap line" '^watch: clock gap of [0-9]+ s: ' (Join-Path $T 'snapshot.txt')

        # test_slow_machine: each turn takes 2 s more (fake wall time). The
        # machine is slow, but has no gap.
        Invoke-Watch 'slow' '2' 'each'
        Expect-NoLine "${b}: slow machine: no gap line" 'clock gap' (Join-Path $T 'slow.log')
        Expect-NoLine "${b}: slow machine: no gap in the file" '^watch: clock gap' (Join-Path $T 'slow.txt')
        Expect-Line "${b}: slow machine: the watch ran to its end" '^### 1\. ' (Join-Path $T 'slow.txt')
        $env:AGENT_SIGNALS_WATCH = '8'
    }

    Test-AfterSteps
} catch {
    Fail 'the step cases' "$_"
    $null = Invoke-Kit 'session' 'stop' '--all'
}
Complete-Steps
