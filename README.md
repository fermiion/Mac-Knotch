<h1 align="center"><img src="Artwork/Mac%20Knotch%20Logo.png" width="64" align="middle" alt=""> Mac Knotch</h1>

<p align="center">Control playback, collect files, and check live activities from the top of your screen on macOS and Windows.</p>

<img src="Docs/Mac%20Knotch%202.4.2/Preview.gif" width="100%" alt="Up Next shows three queued songs. The shelf switches to File Tray and closes. Command Center opens its menu, the volume slider moves up and down, and the shelf reopens.">

<p align="center">
  <strong><a href="https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/Mac-Knotch.dmg">Download for Mac · Apple Silicon</a></strong>
  · <strong><a href="https://raw.githubusercontent.com/fermiion/Mac-Knotch/windows-dist/Mac-Knotch.exe">Download for Windows · x64 (.exe)</a></strong>
  · <a href="Docs/Releases.md#mac-knotch-242">Mac releases</a>
  · <a href="Docs/Guide.md">Mac guide</a>
  · <a href="Windows/README.md">Windows guide</a>
</p>

## Windows preview

**Mac Knotch 2.4.2 · Build 18 for Windows** brings the hover shelf, two-row File Tray, media controls, local Up Next queue, volume slider and Command Center to Windows. Save the standalone executable and double-click it. The preview is unsigned and includes its .NET runtime.

[Windows setup and feature differences](Windows/README.md) · [Verify your download](https://github.com/fermiion/Mac-Knotch/tree/windows-dist) · [Windows source](Windows/)

<details>
<summary><strong>See the Windows dashboard and Command Center</strong></summary>

<img src="Docs/Windows/dashboard.png" width="69%" alt="Windows dashboard with sample playback and a focus timer">
<img src="Docs/Windows/command.png" width="28%" alt="Windows Command Center with eight shortcut tiles">

</details>

## macOS

**Mac Knotch 2.4.2 · Build 18** makes the volume slider more responsive, fixes missed clicks in Command Center, and improves how Up Next finds the next song on YouTube. If you’re on Build 16 or 17, choose **Settings → General → Check for Updates**.

## Inside Mac Knotch on macOS

*These previews show Mac Knotch 2.4.2 Build 18 with sample songs and files. Click a screenshot to view it at full resolution.*

### Now Playing and Up Next

Hover over the notch to control playback. Click the list button to the left of **Previous** to see what’s next. Choose a track to play it from your local queue. Other players can show upcoming titles when they share them with macOS.

If YouTube shares only the current song, click **Read YouTube playlist** and [allow Accessibility access](Docs/Guide.md#using-the-shelf). Up Next checks again when you grant access. It can match the player’s Next link to a song title or read numbered playlist entries. Shuffle and autoplay can change the order.

[![Up Next below the player with Harbour Lights, Daybreak and Low Tide queued after Afterglow](Docs/Mac%20Knotch%202.4.2/up-next.png)](Docs/Mac%20Knotch%202.4.2/up-next.png)

<details>
<summary><strong>See the compact player</strong></summary>

[![Now Playing with the queue closed and the list button on the left](Docs/Mac%20Knotch%202.4.2/now-playing.png)](Docs/Mac%20Knotch%202.4.2/now-playing.png)

</details>

### Volume control

Open **Widgets → Audio** to adjust volume. The slider follows your drag and uses a subtle highlight for keyboard focus. Click the speaker to mute or unmute.

[![Floating Audio panel with the volume slider set to 68 percent and a mute button on the left](Docs/Mac%20Knotch%202.4.2/audio.png)](Docs/Mac%20Knotch%202.4.2/audio.png)

### Command Center

Click the Mac Knotch icon in the menu bar to open Command Center. Choose a tool from the grid or click **…** to open Launcher, adjust audio output, close the panel, or quit Mac Knotch.

[![Command Center with playback controls and eight tools on the left, and the same panel with its actions menu open on the right](Docs/Mac%20Knotch%202.4.2/command-center.png)](Docs/Mac%20Knotch%202.4.2/command-center.png)

### File Tray

Drag files, links, notes, or colors onto the notch. Each page holds ten items in two rows. Swipe sideways or use the arrows below the grid to move between pages.

[![Page one of two in File Tray, with artwork, a PDF, audio, links, color swatches, a note and a ZIP file](Docs/Mac%20Knotch%202.4.2/file-tray.png)](Docs/Mac%20Knotch%202.4.2/file-tray.png)

### Live Activities

Open **Live Activities** to check which app is playing audio, start a focus timer, or choose what appears in the notch.

[![Mac Knotch 2.4.2 dashboard with playback controls, a focus timer, and live activity settings](Docs/Mac%20Knotch%202.4.2/live-activities.png)](Docs/Mac%20Knotch%202.4.2/live-activities.png)

<details>
<summary><strong>Customize the shelf with Home widgets</strong></summary>

Choose up to four widgets, then drag them into place. The preview updates as you edit.

[![Widget gallery with a live shelf preview and choices including Now Playing, File Tray, Pomodoro, and Calendar](Docs/Mac%20Knotch%202.4.2/widget-gallery.png)](Docs/Mac%20Knotch%202.4.2/widget-gallery.png)

</details>

## Install on macOS

[Download the current installer with in-app updates](https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/Mac-Knotch.dmg). On Build 16 or later, use **Settings → General → Check for Updates**. Earlier builds need a one-time replacement. See the [update guide](Docs/Guide.md#software-updates).

Mac Knotch requires **Apple Silicon and macOS 14 or later**. The sidebar and floating panels use Liquid Glass on macOS 26 and later.

1. Open the downloaded disk image.
2. Drag **Mac Knotch** to **Applications**. If you're updating, quit the app first and choose **Replace**.
3. Eject the disk image and open **Mac Knotch** from Applications.

Closing the main window keeps the shelf active. Press **⌘Q** to quit.

The build is locally signed and has no Apple notarization. macOS may display a warning or block it. You can also build from source.

[2.4.0](https://github.com/fermiion/Mac-Knotch/releases/tag/v2.4.0) · [2.3.2](https://github.com/fermiion/Mac-Knotch/releases/tag/v2.3.2) · [2.1.1](https://github.com/fermiion/Mac-Knotch/releases/tag/v2.1.1) · [All releases](https://github.com/fermiion/Mac-Knotch/releases)

## Build the Mac app from source

Use a Mac with Apple Silicon and the Xcode Command Line Tools. From the repository root, run

    ./build.sh
    open "build.noindex/Mac Knotch.app"

The build compiles the bundled media adapter, copies the app icon and signs the app locally. The first build downloads [Sparkle](https://sparkle-project.org/) 2.11.0 and checks its SHA-256 digest. Later builds use the cached archive. See [publishing updates](Docs/Updates.md) for signing and distribution. The [original SVG](Artwork/Mac%20Knotch%20Icon.svg) supplies the app and menu bar icons. To regenerate the bundled icon with Node.js and sharp installed, run `node Artwork/build-icon.cjs`. The [orange banner](Artwork/Mac%20Knotch%20Banner.svg) has idle and live versions. Regenerate both with `node Artwork/build-banner.cjs` using the same tools. The widget and settings tiles use built-in macOS symbols.

## Test the Mac app

Run the checks in a temporary library with simulated playback and export the preview frames.

    CHECK_LIFECYCLE=1 RENDER_MOTION=1 ./build.sh test "$PWD/build.noindex/previews"

The checks simulate rapid volume changes, clicks in Command Center, and a YouTube permission change. A separate process opens the main window, closes and reopens it, and sends Command-Q. See [Build 18 verification results](Docs/Verification.md#build-18) for coverage and limitations.

## Privacy and dependencies

Clipboard history starts disabled. Optional tools request access to the resources they use. Automatic playback relies on a private macOS media interface that can change in future system updates.

Mac Knotch includes [MediaRemote Adapter 0.9.1](Vendor/MediaRemoteAdapter/SOURCE.md) under the [BSD 3-Clause license](Vendor/MediaRemoteAdapter/LICENSE). The build includes a copy of that license in the app bundle.

The shelf design takes inspiration from [Droppy](https://getdroppy.app/). Mac Knotch is an independent project.
