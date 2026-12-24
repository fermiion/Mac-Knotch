# Mac Knotch

Mac Knotch puts music controls, a file tray, timers and live activities at the top of your screen. Hover over the notch or floating island to open the shelf. Move away to close it.

**Version 2.4.2** · macOS Build 22 · Windows Build 23 · [Version history](Docs/Releases.md#mac-knotch-242)

[Download for macOS (.dmg)](https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/Mac-Knotch.dmg) · [Download for Windows (.exe)](https://raw.githubusercontent.com/fermiion/Mac-Knotch/windows-dist/Mac-Knotch.exe)

Already using Mac Knotch? Choose **General → Check for Updates**. See [Updates](#updates) for platform-specific steps.

## Windows Build 23

Search for **Mac Knotch** in Start after installing or updating. The app now installs for your Windows account and appears in **Settings → Apps → Installed apps**. You can delete the original download once the Start shortcut works. Uninstalling keeps your library.

## Build 22 on both platforms

Artwork, titles, playback controls and the shortcut bar now bounce with the shelf as it opens and closes. Move the pointer back mid-animation to reverse it. Your motion settings stay the same.

## Windows updates

Choose **General → Check for Updates** and approve the restart. Mac Knotch verifies the signed update details and download, saves your library and restarts. The first update from a portable copy moves you to the installed app and keeps your sign-in preference. If the new app fails to launch, the updater attempts to restore the previous copy.

**Coming from Windows Build 20 or earlier?** Quit the old copy and [download the latest Windows build](https://raw.githubusercontent.com/fermiion/Mac-Knotch/windows-dist/Mac-Knotch.exe) once. Open it once to install for your account. Future updates install in the app.

## Build 20 on both platforms

- The shelf rebounds more visibly as it opens and closes. If you move the pointer back halfway through, the motion reverses smoothly. Your existing settings stay the same.
- When music and a timer are active together, a rounded square to the left of the collapsed shelf shows the album art. Click it to open **Now Playing**.
- The extra square hides while you adjust volume and returns if both activities are still running.

## Get started

| Platform | Requirements | Setup and support |
| --- | --- | --- |
| macOS | Apple Silicon, macOS 14 or later | [Mac guide](Docs/Guide.md) · [Release notes](Docs/Releases.md#mac-knotch-242) |
| Windows preview | x64, Windows 10 version 2004 or later, including Windows 11 | [Windows guide](Windows/README.md) · [Download checksum](https://github.com/fermiion/Mac-Knotch/tree/windows-dist) |

**On a Mac**, open the disk image, drag **Mac Knotch** to **Applications**, eject the disk image and launch the app from Applications. The app is locally signed and has no Apple notarization, so macOS may warn you or block launch.

**On Windows**, download `Mac-Knotch.exe` and open it to install Mac Knotch. The executable includes its .NET runtime. Windows may show an unknown publisher warning because the preview is unsigned. [Check the file against the published SHA-256](Windows/README.md#install-and-update) before opening it.

Choose **Test notch** in the dashboard to see the shelf. Move the pointer away to collapse it, then hover at the top center of the screen to bring it back. Closing the dashboard leaves the shelf running. Choose **Quit Mac Knotch** to exit.

## Everyday controls

| Task | On macOS and Windows |
| --- | --- |
| Control playback | Start a song in a supported player. Open the shelf to pause, skip or seek. Click the list beside **Previous** for **Up Next**. |
| Move files between apps | Drop files onto **File Tray**. Each page holds two rows of five. Drag a file out when you need it. Removing a tray entry leaves the original in place. |
| Adjust volume | Open **Widgets → Audio**. Drag the slider or click the speaker to mute and unmute. |
| Start a focus session | Choose **Start** in **Live Activities**. The timer stays visible when the shelf closes. |
| Find a recent copy | Enable **Clipboard** history, then click a saved item to copy it again. |
| Customize the shelf | Choose up to four **Home widgets**. Use **General** to adjust hover timing, motion and display settings. |

Click the Mac Knotch icon in the **Mac menu bar** or **Windows notification area** to open **Command Center**. Switch between your tool grid and system activity, or use **…** for Launcher, audio and app commands.

### Music and YouTube

For a local queue, choose **+** in the player to add tracks. Click an upcoming title to play it. For streaming playback, the active player determines which controls and track details are available. Some services share only the current song.

For YouTube, keep the playing tab visible, expand the playlist and choose **Up Next → Read YouTube playlist**. On Mac, allow [Accessibility access](Docs/Guide.md#using-the-shelf) when prompted. On Windows, the [playlist reader](Windows/README.md#music-and-volume) looks for consecutive numbered links in the browser. Hidden links can leave the list empty, and shuffle or autoplay can change the order.

## Updates

Choose **General → Check for Updates** on either platform.

- **macOS** — Build 16 and later can download, verify and install updates in the app. For an earlier build, quit and replace the app in Applications once using the current disk image. See the [Mac update guide](Docs/Guide.md#software-updates) or [older releases](https://github.com/fermiion/Mac-Knotch/releases).
- **Windows** — Starting with Build 21, updates install in place after you confirm. Optional daily checks ask before restarting. See [Windows update instructions](Windows/README.md#updating-windows) and [how to publish signed updates](Docs/Updates.md#windows-updates).

## Privacy

Clipboard history starts off. When enabled, it keeps copies in memory unless you choose encrypted storage. Exclusions can miss sensitive content, so pause collection before copying secrets. Notes and files saved to a tray have separate storage. See [Mac storage and permissions](Docs/Guide.md#storage-and-permissions) and [Windows local data](Windows/README.md#local-data).

## Build and test

Run the commands from the repository root.

<details>
<summary><strong>macOS</strong> · Swift, Apple Silicon and Xcode Command Line Tools</summary>

```sh
./build.sh
open "build.noindex/Mac Knotch.app"
```

The first build downloads [Sparkle](https://sparkle-project.org/) 2.11.0 and checks its SHA-256 digest. Later builds use the cached archive. To run the lifecycle checks with simulated playback and export preview frames, use

```sh
CHECK_LIFECYCLE=1 RENDER_MOTION=1 ./build.sh test "$PWD/build.noindex/previews"
```

[Swift source](Sources/) · [Build 22 test results](Docs/Verification.md#build-22) · [Publishing Mac updates](Docs/Updates.md)

</details>

<details>
<summary><strong>Windows</strong> · C#, WPF and the .NET 10 SDK</summary>

```powershell
dotnet restore Windows/MacKnotch.csproj --locked-mode
dotnet publish Windows/MacKnotch.csproj -c Release --no-restore -o dist
```

The build creates `dist\Mac-Knotch.exe`. The [Windows test instructions](Windows/README.md#build-and-test) cover running the packaged app with an isolated library and sample tracks.

[Windows source](Windows/) · [Build 23 test results](Docs/Verification.md#windows-build-23) · [Windows build and test runs](https://github.com/fermiion/Mac-Knotch/actions/workflows/windows.yml)

</details>

## Credits

Mac playback uses [MediaRemote Adapter 0.9.1](Vendor/MediaRemoteAdapter/SOURCE.md), distributed under the [BSD 3-Clause license](Vendor/MediaRemoteAdapter/LICENSE). It relies on a private macOS media interface that may change with system updates. The Windows build includes .NET, NAudio, QRCoder and ZXing.Net. See the [Windows third-party notices](https://github.com/fermiion/Mac-Knotch/tree/windows-dist/notices).

Mac Knotch is an independent project inspired by [Droppy](https://getdroppy.app/).
