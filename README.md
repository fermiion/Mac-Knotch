# Mac Knotch for Windows

**Version 2.4.2 · Build 21 · Windows x64 preview**

[Download Mac-Knotch.exe](https://raw.githubusercontent.com/fermiion/Mac-Knotch/8d363aac26ac5ec5aa832eae89a52ede4665b159/Mac-Knotch.exe) · [Source for this build](https://github.com/fermiion/Mac-Knotch/tree/e17cdd096b21dfe1263c1566108454beb7ad103a/Windows) · [Windows checks](https://github.com/fermiion/Mac-Knotch/actions/runs/51474901206)

Build 21 adds in-app updates. Save the standalone EXE in a writable folder. Quit any older copy and launch this one. For future builds, choose **General → Check for Updates** and approve the download and restart.

Mac Knotch verifies a signed update manifest and checks each download. The standalone EXE has no Windows publisher signature, so Windows may show an unknown publisher warning. To check your first download, run `Get-FileHash .\Mac-Knotch.exe -Algorithm SHA256` in PowerShell from the download folder and compare the result with this digest.

    b11b5b95baa387a394059d89a0df01c70a0c4aa91295df6c8556c1fc74b27898

See [third-party notices](notices/) for .NET, NAudio, QRCoder and ZXing.Net.
