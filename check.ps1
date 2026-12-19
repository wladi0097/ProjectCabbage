# Warning + test gate. Run after every feature: .\check.ps1
# Exit 0 = clean. Anything else = broken; read the output, don't trust the
# printed summary (gdUnit4 prints "PASSED" in its Statistics line even when a
# test failed -- the exit code is the only truth).
# Run one suite only: .\check.ps1 tests/entities/cabbage/cabbage_test.gd
# Compile + warnings only, no tests: .\check.ps1 -WarningsOnly
# Update $Godot when we move to 4.8.
param([string]$Only = "tests", [switch]$WarningsOnly)
$Godot = "C:\Users\wladi\Desktop\Godot_v4.7.2-stable_win64.exe"

Set-Location $PSScriptRoot
# Tests never see the player's real save: user:// (%APPDATA%\ProjectCabbage) points at a fresh
# temp folder for this run, and APPDATA is put back afterwards (finally runs on exit too).
$realAppData = $env:APPDATA
$run = Join-Path $env:TEMP "project_cabbage_$PID"
$testAppData = "${run}_test_appdata"
Remove-Item -Recurse -Force $testAppData -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $testAppData | Out-Null
$env:APPDATA = $testAppData
try {

    # GDScript warnings only reach stdout while a debugger is attached (-d). The script
    # reloads every project script; any WARNING whose "at:" is our code fails the check.
    # A script that fails to parse drops -d into the debug> prompt, which re-breaks forever
    # on empty stdin; the first "Debugger Break" kills the process we started and fails.
    # $w.Handle is read so ExitCode survives the process exiting without -Wait.
    $warnLog = "${run}_warnings.log"
    $noInput = "${run}_no_input.txt"
    New-Item -ItemType File -Force $noInput | Out-Null
    $warnArgs = @(
        "--headless", "--path", $PSScriptRoot, "-d", "--log-file", $warnLog,
        "-s", "tests/warning_check.gd"
    )
    $w = Start-Process -FilePath $Godot -ArgumentList $warnArgs -NoNewWindow -PassThru `
        -RedirectStandardInput $noInput -RedirectStandardOutput "$warnLog.out"
    $null = $w.Handle
    while (!$w.WaitForExit(250)) {
        if (Select-String -Path "$warnLog.out" -Pattern "Debugger Break" -Quiet) {
            Stop-Process -Id $w.Id -Force
            $w.WaitForExit()
            Write-Output "Script error stopped the warning check:"
            Select-String -Path "$warnLog.out" -Pattern "^Debugger Break, Reason: (.*)|^\*Frame 0 - (.*)" |
                ForEach-Object { "  " + ($_.Matches[0].Groups[1..2] | Where-Object Success).Value } |
                Select-Object -Unique -First 20
            exit 2
        }
    }
    if ($w.ExitCode -ne 0) { Write-Output "Warning check did not run (exit $($w.ExitCode))"; exit 2 }
    $lines = @(Get-Content $warnLog)
    $warnings = @()
    for ($i = 0; $i -lt $lines.Count - 1; $i++) {
        if ($lines[$i] -like "WARNING:*" -and $lines[$i + 1] -match "\((res://[^)]+)\)") {
            $at = $Matches[1]
            if ($at -notlike "res://addons/*") {
                $warnings += "$at  $($lines[$i].Substring(9))"
            }
        }
    }
    if ($warnings.Count -gt 0) {
        Write-Output "GDScript warnings in our code:"
        $warnings | Sort-Object -Unique | ForEach-Object { Write-Output "  $_" }
        exit 2
    }
    if ($WarningsOnly) { Write-Output "No warnings."; exit 0 }

    # Start-Process, not '&': the Godot exe is a GUI-subsystem binary, so PowerShell does
    # not wait on it and $LASTEXITCODE stays 0 even when tests fail.
    # --ignoreHeadlessMode: gdUnit4 aborts headless (103) because InputEvents don't
    # fire there. Our tests never use input, so the check is irrelevant.
    $godotArgs = @(
        "--headless", "--path", $PSScriptRoot,
        "-s", "addons/gdUnit4/bin/GdUnitCmdTool.gd",
        "--add", $Only, "--continue", "--ignoreHeadlessMode"
    )
    if ($Only -ne "tests") {
        $p = Start-Process -FilePath $Godot -ArgumentList $godotArgs -NoNewWindow -Wait -PassThru
        exit $p.ExitCode
    }

    # Full run: gdUnit4 has no parallel runner, so the suites are split over $Shards Godot
    # processes (biggest files first, each to the lightest shard). Each shard gets its own
    # user:// and report folder (reports/check_shard_N) and log; any shard failing fails the check.
    # ponytail: file size stands in for run time; balance by measured suite times if shards drift apart.
    $Shards = [Math]::Max(1, [Math]::Min(4, [Environment]::ProcessorCount - 2))
    $bins = @(for ($i = 0; $i -lt $Shards; $i++) { , [System.Collections.ArrayList]@() })
    $load = New-Object long[] $Shards
    Get-ChildItem -Recurse -Path tests -Filter *_test.gd | Sort-Object Length -Descending | ForEach-Object {
        $i = 0
        for ($j = 1; $j -lt $Shards; $j++) { if ($load[$j] -lt $load[$i]) { $i = $j } }
        $load[$i] += $_.Length
        [void]$bins[$i].Add("res://" + ($_.FullName.Substring($PSScriptRoot.Length + 1) -replace "\\", "/"))
    }
    $procs = @()
    for ($i = 0; $i -lt $Shards; $i++) {
        $env:APPDATA = "${run}_shard${i}_appdata"
        New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
        $shardArgs = @("--headless", "--path", $PSScriptRoot, "-s", "addons/gdUnit4/bin/GdUnitCmdTool.gd",
            "--continue", "--ignoreHeadlessMode", "-rd", "reports/check_shard_$i", "-rc", "1")
        foreach ($suite in $bins[$i]) { $shardArgs += @("-a", $suite) }
        $sp = Start-Process -FilePath $Godot -ArgumentList $shardArgs -NoNewWindow -PassThru `
            -RedirectStandardOutput "${run}_shard$i.log" -RedirectStandardError "${run}_shard$i.err"
        $null = $sp.Handle
        $procs += $sp
    }
    $env:APPDATA = $testAppData
    $worst = 0
    for ($i = 0; $i -lt $Shards; $i++) {
        $procs[$i].WaitForExit()
        $code = $procs[$i].ExitCode
        $log = (Get-Content "${run}_shard$i.log" -Raw) -replace "\x1b\[[0-9;]*m", ""
        $summary = ($log -split "`n" | Where-Object { $_ -match "Overall Summary" } | Select-Object -Last 1)
        Write-Output "Shard $i ($($bins[$i].Count) suites): exit $code  $summary"
        if ($code -ne 0) {
            if ($worst -eq 0) { $worst = $code }
            $log -split "`n" | Where-Object { $_ -match "FAILED|SCRIPT ERROR" } | Select-Object -First 30 |
                ForEach-Object { Write-Output "  $($_.Trim())" }
            Copy-Item "${run}_shard$i.log" "reports/check_shard_$i.log" -Force
            Write-Output "  full log: reports/check_shard_$i.log"
        }
    }
    exit $worst
} finally {
    $env:APPDATA = $realAppData
    Remove-Item -Recurse -Force "${run}_*" -ErrorAction SilentlyContinue
}
