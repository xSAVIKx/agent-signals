# The shared setup of the tests of the session steps on Windows
# (test-windows-steps*.ps1 and test-windows-real-session.ps1), with the stub
# agent as a fake "claude" on PATH (a claude.ps1 that runs
# tools/testdata/agent-kit/stub-agent.ps1). It starts a run, a stub that the
# kit must not count ($other) and a writer of transcript lines.
#
# A backend whose tool is missing prints "skip: <backend>: <reason>". When
# KIT_TEST_SESSIONS is "required", a missing tool is a failure instead.
. (Join-Path $env:ROOT 'tools/agent-kit-tests/lib.ps1')
. (Join-Path $env:ROOT 'probes/agent/lib.ps1')
$out = Join-Path $T 'out'
$data = Join-Path $env:ROOT 'tools/testdata/agent-kit'
function New-TextFile([string]$File, [string]$Text) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $File) | Out-Null
    [IO.File]::WriteAllText($File, $Text)
}
function Get-Text([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return '' }
    return [IO.File]::ReadAllText($Path)
}
function Show-Out { Get-Content -LiteralPath $out -ErrorAction SilentlyContinue | ForEach-Object { "  | $_" } }
function Expect-Kit([string]$Name, [int]$Want) {
    $c = Invoke-Kit @args
    Expect-Code $Name $Want $c
    if ($c -ne $Want) { Show-Out }
}
# Show-StepLog FILE: the result line and the log section of a step file.
function Show-StepLog([string]$File) {
    $in = $false
    foreach ($l in @(Get-Content -LiteralPath $File -ErrorAction SilentlyContinue)) {
        if ($l -match '^### ') { $in = ($l -eq '### log') }
        if ($in -or $l -match '^(result|clock gap): ') { "  | $l" }
    }
}
function Expect-NoLine([string]$Name, [string]$Pattern, [string]$File) {
    if (Select-String -LiteralPath $File -Pattern $Pattern -Quiet) { Fail $Name "a line matches: $Pattern" } else { Pass $Name }
}
# Get-StepFile FILTER: the newest step file of the run with this name.
function Get-StepFile([string]$Filter) {
    return @(Get-ChildItem -LiteralPath $run -Filter $Filter -File | Sort-Object Name | Select-Object -Last 1)[0].FullName
}
# Start-Stub: a stub claude in its own console. The guided watch counts a
# session only when a console host runs below it, so wait for the conhost
# of the stub: 15 s at most (a slow runner needed more than 2 s).
function Start-Stub {
    $p = Start-Process -FilePath $Exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$bin\claude.ps1`"") -WindowStyle Hidden -PassThru
    $end = (Get-Date).AddSeconds(15)
    while ((Get-Date) -lt $end) {
        $h = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($p.Id)" -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -in @('conhost.exe', 'OpenConsole.exe') })
        if ($h.Count -gt 0) { break }
        Start-Sleep -Milliseconds 200
    }
    return $p
}

# A fake home: the session uses the home of the run ("real"), so the stub
# writes its key log in the Claude project folder of its work folder.
$h = Join-Path $T 'home'
New-Item -ItemType Directory -Force -Path $h | Out-Null
$env:USERPROFILE = $h

# The fake claude: a script file, so that the guided watch counts its
# PowerShell process as claude.
$bin = Join-Path $T 'bin'
$stub = Join-Path $data 'stub-agent.ps1'
New-TextFile (Join-Path $bin 'claude.ps1') (@(
        '$key = (Get-Location).Path -replace ''[^A-Za-z0-9]'', ''-'''
        '$d = Join-Path $env:USERPROFILE ".claude\projects\$key"'
        'New-Item -ItemType Directory -Force -Path $d | Out-Null'
        '$env:STUB_LOG = Join-Path $d ''keys.jsonl'''
        "& '$stub'"
    ) -join "`r`n")
# A fake agy writes no file, so its step has no records.
New-TextFile (Join-Path $bin 'agy.ps1') "& '$stub'`r`n"
$env:PATH = "$bin;$env:PATH"

# The step list of the test, with the columns of probes/agent/steps.tsv.
$steps = Join-Path $T 'steps.tsv'
$idle = "-`t^stub idle`$`t-`t^Do you want to create"
$head = "name`tkind`tagent`tbackends`tos`tneeds`tcost`tpre`tidle_regex`tbusy_regex`tdialog_regex`tprompt`twait_regex`tanswer`twindows`tmeasures`tfacts"
$common = "claude`tconpty,psmux`twindows`tlogin`tturns:1`t$idle"
New-TextFile $steps ((@(
            $head
            "permission-claude`tpermission`t$common`twrite`tDo you want to create`tEscape`t-`tthe permission dialog`t-"
            "nodialog-claude`tpermission`t$common`twrite`tDo you want to create`tEscape`tsend=Tab`tno dialog: Tab does not send`t-"
            "newchat-claude`tnew-chat`t$common`t/clear`t^stub idle`$`t-`tsend=Tab`ta slash prompt gets Enter`t-"
            "stays-claude`tnew-chat`t$common`thello`t^stub idle`$`t-`tsend=Tab`tthe prompt stays on the screen`t-"
            "nobusy-claude`tinterrupt`t$common`twrite`tno-such-text`tEscape C-c`t-`tno busy screen`t-"
            "stream-claude`tinterrupt`t$common`tstream`tno-such-text`tEscape`t-`tanswer text with no busy line`t-"
            "unmeasured-claude`tnew-chat`t$common`t/new-chat`t-`t-`t-`tno wait_regex`t-"
            "ended-claude`tpermission`t$common`tnothing`tno-such-text`tEscape`t-`tthe agent ends`t-"
            "norecords-agy`tpermission`t$($common -replace '^claude', 'agy')`twrite`tDo you want to create`tEscape`t-`tno file changes`t-"
            "busyend-claude`tpermission`tclaude`tconpty,psmux`twindows`tlogin`tturns:1`t-`t^stub idle`$`tesc to interrupt`t^Do you want to create`tbusy`tDo you want to create`tEscape`t-`tthe agent is busy at the end`t-"
            "stalebusy-claude`tpermission`tclaude`tconpty,psmux`twindows`tlogin`tturns:1`t-`t^stub idle`$`tesc to interrupt`t^Do you want to create`tstale`tDo you want to create`tEscape`t-`ta stale busy line at the end`t-"
            "real-session-claude`treal-session`tclaude`toperator`twindows`toperator`tnone`t-`t-`t-`t-`t-`t-`t-`t-`tthe real session`t-"
        ) -join "`n") + "`n")
$env:KIT_STEPS = $steps
$env:AGENT_SIGNALS_WATCH = '8'

Remove-Item Env:\AGENT_SIGNALS_RUN -ErrorAction SilentlyContinue
$runs = Join-Path $T 'runs'
Expect-Kit 'start a run' 0 'start' '--out' $runs
$run = @(Get-ChildItem -LiteralPath $runs -Directory)[0].FullName
$env:AGENT_SIGNALS_RUN = $run

function Test-Conpty {
    $c = @()
    if ($env:AGENT_SIGNALS_PYTHON) { $c += $env:AGENT_SIGNALS_PYTHON }
    $g = Get-Command python -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($g -and $g.Source -notmatch '\\WindowsApps\\') { $c += $g.Source }
    foreach ($py in $c) {
        $ErrorActionPreference = 'Continue'
        & $py -c 'import winpty, pyte, wcwidth, psutil' 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return '' }
    }
    return 'needs a Python with pywinpty, pyte, wcwidth and psutil'
}
function Test-Psmux {
    if (Get-Command psmux -CommandType Application -ErrorAction SilentlyContinue) { return '' }
    return 'needs psmux on PATH'
}
$have = @()
foreach ($b in 'conpty', 'psmux') {
    $why = if ($b -eq 'conpty') { Test-Conpty } else { Test-Psmux }
    if ($why) {
        if ($env:KIT_TEST_SESSIONS -eq 'required') { Fail "$b backend" $why } else { Write-Output "skip: ${b}: $why" }
    } else { $have += $b }
}

# Get-LivePids: the pids of the session folders of the run that still run,
# with the start time of the pids file.
function Get-LivePids {
    $live = @()
    foreach ($f in @(Get-ChildItem -Path (Join-Path $run 'sessions\*\pids') -File -ErrorAction SilentlyContinue)) {
        foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
            $id = [int](($line -split ' ')[0])
            $want = ($line -split "`t")[-1].Trim()
            $p = Get-Process -Id $id -ErrorAction SilentlyContinue
            if ($p -and [string]$p.StartTime.ToUniversalTime().Ticks -eq $want) { $live += $id }
        }
    }
    return $live
}

# A transcript of another project gets new lines in each watch, and so
# does the transcript of the real session. The first must not show.
$sid = '0123abcd-4567-89ab-cdef-0123456789ab'
$otherLog = Join-Path $h '.claude\projects\-other-project\other.jsonl'
$realLog = Join-Path $h ".claude\projects\-real-project\$sid.jsonl"
New-TextFile $otherLog "{`"type`":`"other`"}`n"
New-TextFile $realLog "{`"type`":`"old`"}`n"
$writerPs1 = Join-Path $T 'writer.ps1'
New-TextFile $writerPs1 (@(
        'while ($true) {'
        "  [IO.File]::AppendAllText('$otherLog', '{`"type`":`"other`"}' + `"``n`")"
        "  [IO.File]::AppendAllText('$realLog', '{`"type`":`"counted`"}' + `"``n`")"
        '  Start-Sleep -Milliseconds 700'
        '}'
    ) -join "`r`n")
$writer = Start-Process -FilePath $Exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$writerPs1`"") -WindowStyle Hidden -PassThru

# A stub that the kit does not start, and that starts before the ask of
# the real session. No step may count it or stop it.
$other = Start-Stub
Start-Sleep -Seconds 2

# Test-AfterSteps: the last cases of each file.
function Test-AfterSteps {
    # test_stop_ends_only_the_pids: a stop --all after the steps leaves
    # the stubs that the kit did not start.
    Expect-Kit 'stop --all after the steps' 0 'session' 'stop' '--all'
    Start-Sleep -Milliseconds 500
    if (Get-Process -Id $other.Id -ErrorAction SilentlyContinue) { Pass 'stop --all leaves a stub that the kit did not start' } else { Fail 'stop --all leaves a stub that the kit did not start' 'it stopped' }

    # kit check passes: no pid of pids\ runs, and the scrub ran.
    Expect-Kit 'check passes after the steps' 0 'check'
}
# Complete-Steps PROCESS...: stop these processes, the other stub and the
# writer, and end the test.
function Complete-Steps {
    foreach ($p in @($args) + @($other, $writer)) {
        if ($p) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
    }
    Complete-Tests
}
