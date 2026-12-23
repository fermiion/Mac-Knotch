<h1 align="center"><img src="Artwork/Mac%20Knotch%20Logo.png" width="64" align="middle" alt=""> Mac Knotch</h1>

<p align="center">Hover at the top of your screen to control music, drop files, or start a focus timer.</p>

<p align="center">
  <strong><a href="https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/Mac-Knotch.dmg">Download for macOS (.dmg)</a></strong>
  &nbsp; · &nbsp;
  <strong><a href="https://raw.githubusercontent.com/fermiion/Mac-Knotch/windows-dist/Mac-Knotch.exe">Download for Windows (.exe)</a></strong>
</p>

<p align="center">2.4.2 · Build 18 &nbsp; · &nbsp; Apple Silicon &nbsp; · &nbsp; Windows x64 preview</p>

<img src="Docs/Mac%20Knotch%202.4.2/Preview.gif" width="100%" alt="Mac Knotch on macOS opens Up Next, switches to File Tray, closes, then shows Command Center and the volume slider.">

<p align="center"><em>The demo and screenshots show the macOS app with sample songs and files.</em></p>

## Get started

| Platform | Requirements | Setup and support |
| --- | --- | --- |
| macOS | Apple Silicon, macOS 14 or later | [Mac guide](Docs/Guide.md) · [Release notes](Docs/Releases.md#mac-knotch-242) |
| Windows preview | x64, Windows 10 version 2004 or later, including Windows 11 | [Windows guide](Windows/README.md) · [Download checksum](https://github.com/fermiion/Mac-Knotch/tree/windows-dist) |

**On a Mac**, open the disk image, drag **Mac Knotch** to **Applications**, eject the disk image and launch the app from Applications. The app is locally signed and has no Apple notarization, so macOS may warn you or block launch.

**On Windows**, save `Mac-Knotch.exe` in a folder where you want to keep it. The executable includes its .NET runtime. Windows may show an unknown publisher warning because the preview is unsigned. [Check the file against the published SHA-256](Windows/README.md#install-and-update) before opening it.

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

## macOS gallery

Click any screenshot to view it at full size. The Windows preview uses its own translucent panels and Windows controls. Liquid Glass is available on macOS 26 and later.

### Now Playing and Up Next

[![Up Next with Harbour Lights, Daybreak and Low Tide queued after Afterglow](Docs/Mac%20Knotch%202.4.2/up-next.png)](Docs/Mac%20Knotch%202.4.2/up-next.png)

<details>
<summary>Compact player</summary>

[![Compact playback controls with the queue closed](Docs/Mac%20Knotch%202.4.2/now-playing.png)](Docs/Mac%20Knotch%202.4.2/now-playing.png)

</details>

### File Tray

[![Two rows of artwork, documents, audio, links, colors and notes on the first File Tray page](Docs/Mac%20Knotch%202.4.2/file-tray.png)](Docs/Mac%20Knotch%202.4.2/file-tray.png)

### Command Center

[![Playback and eight shortcuts in Command Center alongside the open actions menu](Docs/Mac%20Knotch%202.4.2/command-center.png)](Docs/Mac%20Knotch%202.4.2/command-center.png)

### Audio

[![Floating Audio panel with a mute button and the volume set to 68 percent](Docs/Mac%20Knotch%202.4.2/audio.png)](Docs/Mac%20Knotch%202.4.2/audio.png)

<details>
<summary>Live Activities and Home widgets</summary>

[![Live Activities dashboard showing the player, focus timer and activity settings](Docs/Mac%20Knotch%202.4.2/live-activities.png)](Docs/Mac%20Knotch%202.4.2/live-activities.png)

[![Home widget gallery with a shelf preview and layout options](Docs/Mac%20Knotch%202.4.2/widget-gallery.png)](Docs/Mac%20Knotch%202.4.2/widget-gallery.png)

</details>

## Updates

Choose **General → Check for Updates** on either platform.

- **macOS** — Build 16 and later can download, verify and install updates in the app. For an earlier build, quit and replace the app in Applications once using the current disk image. See the [Mac update guide](Docs/Guide.md#software-updates) or [older releases](https://github.com/fermiion/Mac-Knotch/releases).
- **Windows** — If a newer build is available, download it, quit Mac Knotch and replace the executable in the same folder. Daily checks are optional. The [Windows download](https://raw.githubusercontent.com/fermiion/Mac-Knotch/windows-dist/Mac-Knotch.exe) stays at the same address.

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

[Swift source](Sources/) · [Build 18 test results](Docs/Verification.md#build-18) · [Publishing Mac updates](Docs/Updates.md)

The [app icon](Artwork/Mac%20Knotch%20Icon.svg) and [dashboard banner](Artwork/Mac%20Knotch%20Banner.svg) can be regenerated with Node.js and sharp using `node Artwork/build-icon.cjs` and `node Artwork/build-banner.cjs`.

</details>

<details>
<summary><strong>Windows</strong> · C#, WPF and the .NET 10 SDK</summary>

```powershell
dotnet restore Windows/MacKnotch.csproj --locked-mode
dotnet publish Windows/MacKnotch.csproj -c Release --no-restore -o dist
```

The build creates `dist\Mac-Knotch.exe`. The [Windows test instructions](Windows/README.md#build-and-test) cover running the packaged app with an isolated library and sample tracks.

[Windows source](Windows/) · [Windows build and test runs](https://github.com/fermiion/Mac-Knotch/actions/workflows/windows.yml)

</details>

## Credits

Mac playback uses [MediaRemote Adapter 0.9.1](Vendor/MediaRemoteAdapter/SOURCE.md), distributed under the [BSD 3-Clause license](Vendor/MediaRemoteAdapter/LICENSE). It relies on a private macOS media interface that may change with system updates. The Windows build includes .NET, NAudio, QRCoder and ZXing.Net. See the [Windows third-party notices](https://github.com/fermiion/Mac-Knotch/tree/windows-dist/notices).

Mac Knotch is an independent project inspired by [Droppy](https://getdroppy.app/).
