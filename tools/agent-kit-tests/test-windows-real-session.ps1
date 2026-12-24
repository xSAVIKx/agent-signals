# kit step real-session-*@operator on Windows. windows-steps-lib.ps1 has the
# setup. The step counts each agent of the machine that started after the
# ask, so tools/test-agent-kit.ps1 runs this file alone.
. (Join-Path $env:ROOT 'tools/agent-kit-tests/windows-steps-lib.ps1')
$late = $null
$late2 = $null
try {
    # test_real_session_asks_first.
    Expect-Kit 'real-session asks first' 4 'step' 'real-session-claude@operator'
    Expect-Line 'real-session prints operator' '^step: real-session-claude@operator operator ask$' $out
    $f = Get-StepFile '*-real-session-claude@operator.txt'
    Expect-Line 'real-session has an operator line' '^operator: start claude in a real terminal app' $f
    Expect-Line 'real-session names --ready' '^operator: .*kit step real-session-claude@operator --ready$' $f

    # A stub that started before the ask does not count.
    Expect-Kit 'real-session --ready leaves a stub from before the ask' 4 'step' 'real-session-claude@operator' '--ready'
    Expect-Line 'the reason is no-session' '^step: real-session-claude@operator operator no-session$' $out

    # test_real_session_ready: an orchestrator named claude runs the kit,
    # and starts a stub below it. The watch counts only the late stub.
    Start-Sleep -Seconds 1
    $late = Start-Stub
    Start-Sleep -Seconds 2
    New-TextFile (Join-Path $h ".claude\sessions\$($late.Id).json") "{`"sessionId`":`"$sid`",`"status`":`"busy`"}"
    $orch = Join-Path $T 'orch\claude.ps1'
    $orchOut = Join-Path $T 'orch.out'
    New-TextFile $orch (@(
            '$ErrorActionPreference = ''Continue'''
            "`$kid = Start-Process -FilePath '$Exe' -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', '`"$bin\claude.ps1`"') -WindowStyle Hidden -PassThru"
            'Start-Sleep -Seconds 2'
            "& '$Exe' -NoProfile -ExecutionPolicy Bypass -File '$KitPs1' step real-session-claude@operator --ready *> '$orchOut'"
            '$code = $LASTEXITCODE'
            'Stop-Process -Id $kid.Id -Force -ErrorAction SilentlyContinue'
            'exit $code'
        ) -join "`r`n")
    $ErrorActionPreference = 'Continue'
    & $Exe -NoProfile -ExecutionPolicy Bypass -File $orch *> $out
    $c = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    Get-Content -LiteralPath $orchOut -ErrorAction SilentlyContinue | Add-Content -LiteralPath $out
    Expect-Code 'real-session --ready exits 0' 0 $c
    if ($c -ne 0) { Show-Out }
    Expect-Line 'real-session --ready prints ok' '^step: real-session-claude@operator ok$' $out
    $f = Get-StepFile '*-real-session-claude@operator.txt'
    Expect-Line 'real-session --ready counts one process' '^processes: claude=1$' $f
    Expect-Line 'real-session --ready counts the late stub' "^claude pid=$($late.Id) " $f
    Expect-NoLine 'real-session --ready leaves the stub from before' "^claude pid=$($other.Id) " $f
    Expect-Line 'real-session reads the transcript of the pid file' 'type=counted' $f
    Expect-NoLine 'real-session reads only from the start length' 'type=old' $f
    Expect-NoLine 'real-session does not read another project' 'type=other' $f
    $starts = @(Select-String -LiteralPath $f -Pattern '^kit: watch starts, 8 s$').Count
    if ($starts -ge 2) { Pass 'real-session prints the watch start line' } else { Fail 'real-session prints the watch start line' "$starts lines" }

    # Two sessions: the kit cannot know the session of the operator.
    $late2 = Start-Stub
    Start-Sleep -Seconds 2
    $c2 = Invoke-Kit 'step' 'real-session-claude@operator' '--ready'
    Expect-Code 'real-session --ready refuses two sessions' 4 $c2
    if ($c2 -ne 4) {
        # This case failed at random on windows-2025 and windows-2022: the
        # watch counted one session. Show the stubs and the processes that
        # the step file names.
        Show-Out
        "  | stubs: late=$($late.Id) exited=$($late.HasExited) late2=$($late2.Id) exited=$($late2.HasExited)"
        $f2 = Get-StepFile '*-real-session-claude@operator.txt'
        if ($f2) {
            @(Get-Content -LiteralPath $f2 -ErrorAction SilentlyContinue) |
                Where-Object { $_ -match '^(processes|claude pid=|watch:|kit:)' } |
                ForEach-Object { "  | $_" }
        }
    }
    Expect-Line 'the reason is many-sessions' '^step: real-session-claude@operator operator many-sessions$' $out

    Test-AfterSteps
} catch {
    Fail 'the step cases' "$_"
    $null = Invoke-Kit 'session' 'stop' '--all'
}
Complete-Steps $late $late2
