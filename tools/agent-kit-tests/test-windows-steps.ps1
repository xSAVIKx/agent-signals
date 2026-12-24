# The session steps on Windows: kit plan, and kit step permission-* on each
# backend. windows-steps-lib.ps1 has the setup.
. (Join-Path $env:ROOT 'tools/agent-kit-tests/windows-steps-lib.ps1')

# The lines of a Claude welcome box that can show a name are blank.
$dot = [string][char]0x00B7
$box = "| Welcome back alice`n| Example Org Ltd`n| Opus $dot Claude Max $dot bob`nidle`n| Do you want to proceed?`n"
$clean = Clear-KitWelcomeBox $box @('Example Org')
if ($clean -notmatch 'alice|Example Org|bob') { Pass 'the welcome box lines are blank' } else { Fail 'the welcome box lines are blank' $clean }
if ($clean -match 'Claude Max' -and $clean -match '(?m)^idle$' -and $clean -match 'Do you want to proceed') { Pass 'the other lines stay' } else { Fail 'the other lines stay' $clean }

# kit plan lists the session steps of the backends that this machine has.
Expect-Kit 'plan exits 0' 0 'plan'
foreach ($b in $have) {
    Expect-Line "plan lists the permission step on $b" "^step: permission-claude@$b needs=login cost=turns:1 measures=the permission dialog$" $out
}
Expect-Line 'plan lists the real session' '^step: real-session-claude@operator needs=operator cost=none measures=the real session$' $out

try {
    foreach ($b in $have) {
        # test_permission_step: ok, three screens, and only the session pids.
        Expect-Kit "${b}: the permission step exits 0" 0 'step' "permission-claude@$b"
        Expect-Line "${b}: the permission step prints ok" "^step: permission-claude@$b ok$" $out
        $f = Get-StepFile "*-permission-claude@$b.txt"
        foreach ($s in 'idle', 'dialog', 'after') { Expect-Line "${b}: the step file has the $s screen" "^### screen $s$" $f }
        Expect-Line "${b}: the dialog screen shows the dialog" '^Do you want to create agent-signals-test\.txt\?$' $f
        Expect-Line "${b}: the step file has the guided watch" '^### guided watch$' $f
        Expect-Line "${b}: the watch covers the wait and the hold" '^kit: watch starts, 24 s$' $f
        Expect-Line "${b}: the step holds the answer" '^t=\S+ the dialog shows\. Hold it for 8 s$' $f
        Expect-Line "${b}: the watch counts only the session pids" '^processes: claude=1$' $f
        Expect-NoLine "${b}: the watch does not count the other stub" "pid=$($other.Id) " $f
        Expect-Line "${b}: the watch reads the new JSONL lines" '^== ~\\\.claude\\projects\\<key>\\<file>\.jsonl \(bytes 0 -> \d+, \d+ new lines\)$' $f
        Expect-Line "${b}: the changed file has a masked path" '^claude \d+ ~\\\.claude\\projects\\<key>\\<file>\.jsonl$' $f
        Expect-NoLine "${b}: the file stem does not show" 'keys\.jsonl' $f
        Expect-NoLine "${b}: another project does not show" 'type=other' $f
        Expect-NoLine "${b}: one transcript shows" 'type=counted' $f
        Expect-Line "${b}: the step stops the session" '^t=\S+ stop: exit 0$' $f
        # The stop file ends the watch, and the last snapshot sees the agent.
        $seen = @(Select-String -LiteralPath $f -Pattern '^claude pid=').Count
        if ($seen -ge 2) { Pass "${b}: the last snapshot sees the session" } else { Fail "${b}: the last snapshot sees the session" "$seen lines" }
        Expect-Line "${b}: the step ends the watch before the stop" '^t=\S+ end the watch$' $f
        Expect-NoLine "${b}: the watch saw no clock gap" '^watch: clock gap' $f
        Expect-NoLine "${b}: the step has no clock gap" 'clock-gap' $out
        $live = @(Get-LivePids)
        if ($live.Count -eq 0) { Pass "${b}: no session pid runs after the step" } else { Fail "${b}: no session pid runs after the step" ($live -join ' ') }
        if (Get-Process -Id $other.Id -ErrorAction SilentlyContinue) { Pass "${b}: the step leaves the other stub" } else { Fail "${b}: the step leaves the other stub" 'it stopped' }
    }

    Test-AfterSteps
} catch {
    Fail 'the step cases' "$_"
    $null = Invoke-Kit 'session' 'stop' '--all'
}
Complete-Steps
