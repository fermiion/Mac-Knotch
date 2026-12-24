# Mac Knotch for Windows

**Version 2.4.2 · Build 23 · Windows x64 preview**

[Download Mac-Knotch.exe](https://raw.githubusercontent.com/fermiion/Mac-Knotch/cda39dd4ab0bd2c7b39e5d322b51758f7c155f1c/Mac-Knotch.exe) · [Source for this build](https://github.com/fermiion/Mac-Knotch/tree/2bf58dff878d1e70e938f48ba4f8d21eb36f50d3/Windows) · [Windows checks](https://github.com/fermiion/Mac-Knotch/actions/runs/51669800249)

Build 23 installs Mac Knotch for your Windows account. Search for **Mac Knotch** in Start to launch it. To uninstall, quit the app and go to **Settings → Apps → Installed apps**. Your library stays on your PC.

On Build 21 or later, choose **General → Check for Updates** and approve the restart. For older versions, quit Mac Knotch and open the latest EXE once.

Mac Knotch verifies a signed update manifest and checks each download. The standalone EXE has no Windows publisher signature, so Windows may show an unknown publisher warning. To check your first download, run `Get-FileHash .\Mac-Knotch.exe -Algorithm SHA256` in PowerShell from the download folder and compare the result with this digest.

    7628995d69527c2d294387fd08422b3df25e82abac0c8a1d5f084d7e663aeacc

See [third-party notices](notices/) for .NET, NAudio, QRCoder and ZXing.Net.
