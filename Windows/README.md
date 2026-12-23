# Mac Knotch for Windows

[Download Mac-Knotch.exe for x64](https://raw.githubusercontent.com/fermiion/Mac-Knotch/windows-dist/Mac-Knotch.exe) · [SHA-256 and build details](https://github.com/fermiion/Mac-Knotch/tree/windows-dist) · [Windows tests](https://github.com/fermiion/Mac-Knotch/actions/workflows/windows.yml)

**2.4.2 · Build 18 · Windows preview** targets 64-bit Windows 10 version 2004 (build 19041) and later, including Windows 11. The executable includes its .NET runtime. Save it in a permanent folder and double-click it. This build is unsigned. Windows may warn about an unknown publisher. Check the download against the published SHA-256 before running it.

![Windows dashboard showing playback, focus timer and shelf settings with sample data](../Docs/Windows/dashboard.png)

## Using the shelf

- Move the pointer to the top center of your display or click **Open shelf**. Right-click the shelf to pin it. Use **General** to choose the floating island, hover timing, motion and monitors.
- Click the notification-area icon to open **Command Center**. Right-click the icon for the full menu. Closing the dashboard keeps Mac Knotch running. Choose **Quit Mac Knotch** to exit.
- Drag files or text onto **File Tray**. Scroll or use the arrows to page through ten items at a time. Drag a file out to copy it. Double-click to reveal it in Explorer. Right-click for pins, supported previews, image conversion and removal. Removing a reference leaves the original file in place.
- In **Shortcuts**, turn on Ctrl+Alt with Space for Launcher, V for Clipboard, N for the shelf, B for Floating Tray or C for Command Center.
- Choose **General → Check for Updates** to check the Windows version. To update, quit the app and replace the executable in the same folder. Automatic checks are optional. Installation is manual.

<details>
<summary><strong>See the Windows shelf and audio controls</strong></summary>

![Two rows of sample files on the Windows shelf](../Docs/Windows/FileTray.png)
![Widgets on the Windows shelf](../Docs/Windows/Widgets.png)
<img src="../Docs/Windows/audio.png" width="312" alt="Windows volume slider and mute button">

</details>

## Music

Windows media sessions provide title, artwork and playback controls when the player supports them. Use the list icon for **Up Next**. Choose **+** to add local tracks, or **Use Windows** to return to system playback. A matching `.lrc` file beside a local track supplies timed lyrics.

For YouTube, keep the playing tab visible with its playlist expanded and click **Read YouTube playlist**. This asks Windows UI Automation for accessible links in a matching YouTube browser window. The app matches the current title and consecutive playlist positions. It does not send your browser activity to a server. Results depend on which links the browser exposes. Shuffle and autoplay can change the order. Other streaming queues may be unavailable.

![Up Next on the Windows shelf with sample tracks](../Docs/Windows/queue.png)

## Windows differences

This is a native Windows implementation with a translucent shelf and Windows controls. Apple Liquid Glass, AirDrop, Finder integrations and Sparkle are macOS-specific. Camera, Calculator, screenshots and recording open Windows tools. For recording, select the video mode in Snipping Tool on a supported Windows version. Calendar shows dates only. The Windows preview also lacks background removal, clipboard tags and some Mac file actions.

## Data and permissions

Settings, notes, tasks, tray paths and generated files are stored under `%LOCALAPPDATA%\Mac Knotch`. Tray files and notes are ordinary local files. Clipboard collection starts off. If enabled, it keeps up to 30 items in memory. Optional persistence encrypts the history for the current Windows account using Windows Data Protection. App exclusions and confidential clipboard markers are best effort. Pause collection before copying secrets. Voice Memo uses the default microphone when you start recording.

## Build and test

With the .NET 10 SDK installed, run these commands from the repository root in PowerShell.

```powershell
dotnet restore Windows/MacKnotch.csproj --locked-mode
dotnet publish Windows/MacKnotch.csproj -c Release --no-restore -o dist
$app = Start-Process .\dist\Mac-Knotch.exe -ArgumentList '--self-test' -PassThru -Wait
if ($app.ExitCode -ne 0) { throw "Windows checks failed" }
Get-Content .\smoke-results\checks.txt
```

The Windows workflow runs the packaged executable with an isolated library and sample tracks. It checks the dashboard, shelf, tray, image conversion, encrypted clipboard round trip, playlist matching and Command Center actions. It also opens the tool panels and saves screenshots. It does not verify real streaming sessions, microphone or speaker hardware, multi-monitor placement or the feel of pointer gestures.

The app uses WPF, Windows Forms, Windows media and OCR APIs, NAudio, ZXing.Net and QRCoder. See the [distribution notices](https://github.com/fermiion/Mac-Knotch/tree/windows-dist/notices).
