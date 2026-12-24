# Runs the tests of the agent kit on Windows: each file
# tools/agent-kit-tests/test-*.ps1, in the PowerShell that runs this file.
# A test file writes "pass: <name>" or "fail: <name>: <reason>" for each
# case and exits 1 when a case fails.
# KIT_TEST_JOBS=N runs N files at the same time (1 to 9, the default is 1).
# The slowest files start first. The output of a file comes in one piece, when
# the file ends. Some files run alone, after the other files:
# - test-windows-real-session.ps1 counts all agents of the machine.
# - test-windows-run.ps1 and test-windows-doctor.ps1 find a run through the
#   pointer file in the kit folder. "kit start" of another file changes it.
# Run: pwsh -NoProfile -File tools/test-agent-kit.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$exe = (Get-Process -Id $PID).Path
$env:ROOT = $root
$jobs = if ($env:KIT_TEST_JOBS) { $env:KIT_TEST_JOBS } else { '1' }
if ($jobs -notmatch '^[1-9]$') { Write-Output "bad KIT_TEST_JOBS: $jobs"; exit 2 }
$jobs = [int]$jobs
$slow = @('test-windows-steps-watch.ps1', 'test-windows-steps-kinds.ps1', 'test-windows-session.ps1', 'test-windows-steps.ps1')
$alone = @('test-windows-run.ps1', 'test-windows-doctor.ps1', 'test-windows-real-session.ps1')
$files = @(Get-ChildItem -Path (Join-Path $root 'tools/agent-kit-tests') -Filter 'test-*.ps1')
$first = @(foreach ($n in $slow) { $files | Where-Object { $_.Name -eq $n } })
$rest = @($files | Where-Object { $_.Name -notin $slow -and $_.Name -notin $alone })
$last = @($files | Where-Object { $_.Name -in $alone })
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('kit-runner-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
$failed = @()

# Start-TestFile FILE: start the file. Its output goes to two files.
function Start-TestFile($File) {
    $o = Join-Path $tmp "$($File.Name).out"
    $e = Join-Path $tmp "$($File.Name).err"
    $p = Start-Process -FilePath $exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$($File.FullName)`"") `
        -NoNewWindow -PassThru -RedirectStandardOutput $o -RedirectStandardError $e
    # With no read of Handle, ExitCode stays empty after the end.
    $null = $p.Handle
    return @{ Name = $File.Name; Process = $p; Out = $o; Err = $e; Start = Get-Date }
}
# Show-TestFile RUN: print the output of a file that ended.
function Show-TestFile($Run) {
    Write-Output "== $($Run.Name) ($([int]((Get-Date) - $Run.Start).TotalSeconds) s)"
    foreach ($f in $Run.Out, $Run.Err) { Get-Content -LiteralPath $f -ErrorAction SilentlyContinue }
}

$running = @()
try {
    foreach ($turn in 'together', 'alone') {
        $queue = @(if ($turn -eq 'alone') { $last } else { $first + $rest })
        if ($turn -eq 'alone') { $jobs = 1 }
        while ($queue.Count -gt 0 -or $running.Count -gt 0) {
            while ($queue.Count -gt 0 -and $running.Count -lt $jobs) {
                $running += Start-TestFile $queue[0]
                $queue = @($queue | Select-Object -Skip 1)
            }
            Start-Sleep -Milliseconds 200
            # Read HasExited one time for each file: a file can end at any time.
            $ended = @()
            $still = @()
            foreach ($r in $running) { if ($r.Process.HasExited) { $ended += $r } else { $still += $r } }
            $running = $still
            foreach ($r in $ended) {
                # HasExited can be true before the last output is in the file.
                $r.Process.WaitForExit()
                Show-TestFile $r
                if ($r.Process.ExitCode -ne 0) { $failed += $r.Name }
            }
        }
    }
} finally {
    foreach ($r in $running) { Stop-Process -Id $r.Process.Id -Force -ErrorAction SilentlyContinue }
    Remove-Item -Recurse -Force -LiteralPath $tmp -ErrorAction SilentlyContinue
}
foreach ($n in $failed) { Write-Output "failed: $n" }
if ($failed.Count -gt 0) { exit 1 }
exit 0
