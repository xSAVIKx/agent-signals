# The kinds and the failures of the session steps on Windows (no dialog,
# new-chat, interrupt, an agent that ends), on the first backend.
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
    }

    Test-AfterSteps
} catch {
    Fail 'the step cases' "$_"
    $null = Invoke-Kit 'session' 'stop' '--all'
}
Complete-Steps
