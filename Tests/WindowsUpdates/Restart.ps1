$ErrorActionPreference = 'Stop'
$testDir = Join-Path $env:RUNNER_TEMP ("Mac Knotch " + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $testDir | Out-Null
$base = 'Fixture' + [guid]::NewGuid().ToString('N')
$target = Join-Path $testDir "$base.exe"
$payload = (Resolve-Path dist/Mac-Knotch.exe).Path
Copy-Item updater-tests/Checks.exe $target
$expected = (Get-FileHash $payload).Hash
try {
    $old = Start-Process $target -ArgumentList "--handoff `"$payload`"" -PassThru
    if (!$old.WaitForExit(60000) -or $old.ExitCode -ne 0) { throw 'Failed to prepare update' }
    for ($i = 0; $i -lt 90; $i++) {
        Start-Sleep -Milliseconds 600
        $new = Get-Process -Name $base -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $target }
        if ($new -and $new.MainWindowHandle -ne 0 -and !(Get-ChildItem $testDir -Filter '*.bak' -Force)) {
            if ((Get-FileHash $target).Hash -ne $expected) { throw 'Unexpected installed bytes' }
            Write-Host 'PASS Packaged app restarted at original path and acknowledged startup'
            return
        }
    }
    throw 'Timed out waiting for a verified WPF restart'
} finally {
    Get-Process -Name $base -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $target } | Stop-Process -Force
}
