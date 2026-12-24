# Mac Knotch for Windows

**Version 2.4.2 · Build 23 · Windows preview**

[Download Mac-Knotch.exe](https://raw.githubusercontent.com/fermiion/Mac-Knotch/windows-dist/Mac-Knotch.exe) · [Verify the download](https://github.com/fermiion/Mac-Knotch/tree/windows-dist) · [Full project overview](../README.md)

## Install and update

Mac Knotch runs on x64 PCs with Windows 10 version 2004 (build 19041) or later, including Windows 11. The standalone executable includes the .NET runtime.

1. Download `Mac-Knotch.exe`. For a published build, run `Get-FileHash .\Mac-Knotch.exe -Algorithm SHA256` in PowerShell in the download folder and compare it with the [published checksum](https://github.com/fermiion/Mac-Knotch/blob/windows-dist/SHA256SUMS). Windows may show an unknown publisher warning because the preview is unsigned.
2. Quit any older copy from its notification area menu, then open the downloaded EXE. Starting with Build 23, it installs for your account in `%LOCALAPPDATA%\Programs\Mac Knotch`. No administrator password is required.
3. Open **Start** and search for **Mac Knotch**. The shortcut opens the installed copy, so you can delete the original download once installation finishes. Choose **Test notch** to open the shelf.

Windows also lists **Mac Knotch** under **Settings → Apps → Installed apps** (**Apps & features** on Windows 10). To uninstall, quit the app from the notification area and select **Uninstall** there. Your library in `%LOCALAPPDATA%\Mac Knotch` is kept separately.

### Updating Windows

**Build 21 and later** · Choose **General → Check for Updates**. Approve the download and restart when you’re ready. Mac Knotch checks the signed update details and file checksum, saves your library, replaces the app at its current location and restarts. If the new app fails to launch, the updater attempts to restore the previous version. **Check daily for updates** is optional and still asks before installing.

Finish any voice memo first. The restart stops active timers and local playback. The first update from a portable build installs the app in your account and keeps your existing sign-in preference. If the old copy is in a read-only folder, use a fresh download instead.

**Build 20 and earlier** · The old updater opens a browser. Download and open the latest build once. Use the new Start menu shortcut instead of any old shortcuts to the downloaded file.

## Use the shelf

Hover at the top center of the screen or choose **Open shelf**. Right-click the shelf to pin it. In **General**, choose the notch or floating island, adjust the hover delay and animation speed, and choose whether to show the shelf on every display.

Click the Mac Knotch icon in the taskbar notification area to open **Command Center**. Right-click it for app commands. Closing the dashboard leaves the shelf running. Choose **Quit Mac Knotch** to exit.

### Music and volume

Play a track in a player or browser that shares a Windows media session. Click the list icon beside **Previous** to open **Up Next**.

- **Local files** — Click **+** to add songs. Select a queued title to play it. For timed lyrics, place a matching `.lrc` file beside the track. Choose **Use Windows** in the full player to switch back to system playback.
- **YouTube** — Keep the playing tab visible, expand the playlist and choose **Read YouTube playlist**. Mac Knotch uses Windows UI Automation to match the current title and consecutive numbered links in the browser. This happens locally. If the browser hides the links, the list may be empty. Shuffle and autoplay can change the order.
- **Other players** — The player determines which controls, artwork and track details it shares. A player may share the current song without its queue.

Choose **Widgets → Audio** to adjust the default output volume. Click the speaker to mute or unmute.

### Files and tools

Drop files or text onto **File Tray**. Each page holds ten items. Scroll or use the arrows to change pages. Drag a file out to copy it, double-click to reveal it in Explorer, or right-click to pin, preview, convert or remove it. Available actions depend on the file type. Removing a tray entry leaves the original file in place.

**Media & tools** includes Notes, Tasks, Pomodoro, Voice Memo and other utilities. Camera, Calculator and screen capture open Windows apps. For screen recording, select video mode in Snipping Tool on a supported Windows version. Calendar shows dates only. The preview uses translucent Windows panels and omits AirDrop, background removal and clipboard tags.

### Keyboard shortcuts

Turn on **Shortcuts → Enable global shortcuts** to use these combinations.

| Action | Shortcut |
| --- | --- |
| Launcher | Ctrl + Alt + Space |
| Clipboard | Ctrl + Alt + V |
| Shelf | Ctrl + Alt + N |
| Floating Tray | Ctrl + Alt + B |
| Command Center | Ctrl + Alt + C |

## Local data

Mac Knotch stores settings, notes, tasks, tray paths and generated files in `%LOCALAPPDATA%\Mac Knotch`. Notes and generated files are ordinary local files. Voice Memo uses the default microphone when you start recording.

Clipboard history starts off. If enabled, it keeps up to 30 items in memory. Optional persistence uses Windows Data Protection to encrypt history for the current account. App exclusions and confidential clipboard markers can miss sensitive content. Pause collection before copying secrets.

## Build and test

Install the .NET 10 SDK and run these commands in PowerShell from the repository root.

```powershell
dotnet restore Windows/MacKnotch.csproj --locked-mode
dotnet publish Windows/MacKnotch.csproj -c Release --no-restore -o dist
$app = Start-Process .\dist\Mac-Knotch.exe -ArgumentList '--self-test' -PassThru -Wait
if ($app.ExitCode -ne 0) { throw "Windows checks failed" }
Get-Content .\smoke-results\checks.txt
```

The [Windows workflow](https://github.com/fermiion/Mac-Knotch/actions/workflows/windows.yml) runs the packaged app with an isolated library and sample tracks. It checks shelf animation, tray paging, image conversion, encrypted clipboard storage, playlist matching and Command Center actions. Live streaming sessions, microphone and speaker hardware, multiple displays and pointer responsiveness need hands-on testing.

The app uses WPF, Windows Forms, Windows media and OCR APIs, NAudio, ZXing.Net and QRCoder. See the [distribution notices](https://github.com/fermiion/Mac-Knotch/tree/windows-dist/notices).
