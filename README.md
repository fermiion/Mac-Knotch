# Mac Knotch for Windows

**Version 2.4.2 · Build 22 · Windows x64 preview**

[Download Mac-Knotch.exe](https://raw.githubusercontent.com/fermiion/Mac-Knotch/01baa5480664541e328107af6cd9d655b6ab14a7/Mac-Knotch.exe) · [Source for this build](https://github.com/fermiion/Mac-Knotch/tree/118ae6eef80222cf06203b7860d77c1bf80b4f48/Windows) · [Windows checks](https://github.com/fermiion/Mac-Knotch/actions/runs/51477979223)

Build 22 brings the shelf and its contents into sync as they bounce. On Build 21 or later, choose **General → Check for Updates** and approve the restart. For older versions, quit Mac Knotch and open the latest EXE from a writable folder.

Mac Knotch verifies a signed update manifest and checks each download. The standalone EXE has no Windows publisher signature, so Windows may show an unknown publisher warning. To check your first download, run `Get-FileHash .\Mac-Knotch.exe -Algorithm SHA256` in PowerShell from the download folder and compare the result with this digest.

    153302ad0fa0a6fe65dc98870062ee3cf722e8b5f6e53c1273560c655c8164b5

See [third-party notices](notices/) for .NET, NAudio, QRCoder and ZXing.Net.
