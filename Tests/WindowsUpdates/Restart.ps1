$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') {
    throw 'Run the installation test on a fresh GitHub-hosted Windows runner only.'
}
$testDir = Join-Path $env:RUNNER_TEMP ("Mac Knotch " + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $testDir | Out-Null
$target = Join-Path $testDir 'Portable app.exe'
$payload = (Resolve-Path dist/Mac-Knotch.exe).Path
$installed = Join-Path $env:LOCALAPPDATA 'Programs\Mac Knotch\Mac-Knotch.exe'
$shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'Mac Knotch.lnk'
$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\MacKnotch'
$run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
if ((Test-Path $installed) -or (Test-Path $shortcut) -or (Test-Path $key) -or
    (Get-ItemProperty -Path $run -Name 'Mac Knotch' -ErrorAction SilentlyContinue)) {
    throw 'The test requires a clean user profile.'
}
$library = Join-Path $env:LOCALAPPDATA 'Mac Knotch'
New-Item -ItemType Directory -Path $library -Force | Out-Null
$marker = Join-Path $library 'preserve.txt'
Set-Content -LiteralPath $marker -Value 'keep me'
Copy-Item updater-tests/Checks.exe $target
$expected = (Get-FileHash $payload).Hash

function Get-InstalledKnotch {
    Get-Process -Name 'Mac-Knotch' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $installed }
}
function Wait-KnotchDashboard {
    for ($i = 0; $i -lt 90; $i++) {
        Start-Sleep -Milliseconds 500
        $app = Get-InstalledKnotch
        if ($app -and $app.MainWindowHandle -ne 0 -and !(Get-ChildItem $testDir -Filter '*.bak' -Force)) {
            if ((Get-FileHash $installed).Hash -ne $expected) { throw 'Unexpected installed bytes' }
            return $app
        }
    }
    throw 'Timed out waiting for Mac Knotch to start'
}
function Assert-KnotchRegistration {
    $entry = Get-ItemProperty -LiteralPath $key
    $version = [Diagnostics.FileVersionInfo]::GetVersionInfo($payload).FileVersion
    if ($entry.DisplayName -ne 'Mac Knotch' -or $entry.DisplayVersion -ne $version -or
        $entry.UninstallString -ne ('"' + $installed + '" --uninstall')) { throw 'Incorrect Installed apps entry' }
    if (!(Test-Path $shortcut)) { throw 'Start shortcut missing' }
    $link = (New-Object -ComObject WScript.Shell).CreateShortcut($shortcut)
    if ($link.TargetPath -ne $installed -or $link.Arguments) { throw 'Incorrect Start shortcut' }
}
function Remove-KnotchFixture {
    $remove = Start-Process -FilePath $installed -ArgumentList '--uninstall' -PassThru
    if (!$remove.WaitForExit(20000) -or $remove.ExitCode -ne 0) { throw 'Uninstall failed' }
    for ($i = 0; $i -lt 40 -and (Test-Path $installed); $i++) { Start-Sleep -Milliseconds 500 }
    if ((Test-Path $installed) -or (Test-Path $key) -or (Test-Path $shortcut) -or
        (Get-ItemProperty -Path $run -Name 'Mac Knotch' -ErrorAction SilentlyContinue) -or
        !(Test-Path $marker)) { throw 'Uninstall cleanup or data retention failed' }
}
try {
    if (!(Test-Path $run)) { New-Item -Path $run | Out-Null }
    Set-ItemProperty -Path $run -Name 'Mac Knotch' -Value ('"' + $target + '" --background')
    $old = Start-Process $target -ArgumentList "--handoff `"$payload`"" -PassThru
    if (!$old.WaitForExit(60000) -or $old.ExitCode -ne 0) { throw 'Failed to prepare update' }
    $app = Wait-KnotchDashboard
    Assert-KnotchRegistration
    if ((Get-FileHash $target).Hash -ne $expected) { throw 'Unexpected portable update bytes' }
    if ((Get-ItemPropertyValue $run 'Mac Knotch') -ne ('"' + $installed + '" --background')) { throw 'Login path not migrated' }
    Write-Host 'PASS Portable update migrated, registered and acknowledged startup'
    Stop-Process -InputObject $app -Force
    if (!$app.WaitForExit(10000)) { throw 'Fixture did not stop' }
    Remove-Item -LiteralPath $target
    Start-Process -FilePath $shortcut
    $app = Wait-KnotchDashboard
    Assert-KnotchRegistration
    Write-Host 'PASS Start shortcut works without original download'
    Stop-Process -InputObject $app -Force
    if (!$app.WaitForExit(10000)) { throw 'Fixture did not stop' }
    Remove-KnotchFixture
    $setup = Start-Process $payload -PassThru
    if (!$setup.WaitForExit(30000) -or $setup.ExitCode -ne 0) { throw 'Fresh installation failed' }
    $app = Wait-KnotchDashboard
    Assert-KnotchRegistration
    Stop-Process -InputObject $app -Force
    if (!$app.WaitForExit(10000)) { throw 'Fixture did not stop' }
    Remove-KnotchFixture
    Write-Host 'PASS Fresh install and uninstall preserve library and remove app registration'
} finally {
    Get-InstalledKnotch | Stop-Process -Force
}
