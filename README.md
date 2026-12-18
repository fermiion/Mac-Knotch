<h1 align="center"><img src="Artwork/Mac%20Knotch%20Logo.png" width="64" align="middle" alt=""> Mac Knotch</h1>

<p align="center">Control playback, collect files, and check live activities from the top of your Mac screen.</p>

<img src="Docs/Mac%20Knotch%20V1.2.2/Preview.gif" width="100%" alt="Mac Knotch V1.2.2 opens to Now Playing, switches to File Tray, Widgets, and Clipboard, then closes.">

<p align="center">
  <strong><a href="https://github.com/fermiion/Mac-Knotch/releases/download/v2.4.0/Mac.Knotch.V1.2.dmg">Download V1.2 for Apple Silicon</a></strong>
  · <a href="https://github.com/fermiion/Mac-Knotch/releases/tag/v2.4.0">Release notes</a>
  · <a href="Docs/Guide.md">User guide</a>
</p>

**Source version · Mac Knotch V1.2.2** (2.4.2, build 14) hides the shelf when idle and uses a compact volume display. [Build from source](#build-from-source) for these changes. The latest published installer is **V1.2** (2.4.0). [Version history](Docs/Releases.md)

## Inside Mac Knotch

Hover at the top center of the screen to pause a song, skip ahead, or switch audio outputs. Drag files onto the shelf to keep them handy while you move between apps.

| Now Playing | File Tray |
| :---: | :---: |
| [![Expanded player with track progress and playback controls](Docs/Mac%20Knotch%20V1.2.2/now-playing.png)](Docs/Mac%20Knotch%20V1.2.2/now-playing.png) | [![File Tray holding artwork, a color, a link, and a note](Docs/Mac%20Knotch%20V1.2.2/file-tray.png)](Docs/Mac%20Knotch%20V1.2.2/file-tray.png) |

Open **Live Activities** to check which app is playing audio, start a focus timer, or choose what appears in the notch.

[![Mac Knotch V1.2.2 dashboard with playback controls, a focus timer, and live activity settings](Docs/Mac%20Knotch%20V1.2.2/live-activities.png)](Docs/Mac%20Knotch%20V1.2.2/live-activities.png)

<details>
<summary><strong>Customize the shelf with Home widgets</strong></summary>

Choose up to four widgets, then drag them into place. The preview updates as you edit.

[![Widget gallery with a live shelf preview and choices including Now Playing, File Tray, Pomodoro, and Calendar](Docs/Mac%20Knotch%20V1.2.2/widget-gallery.png)](Docs/Mac%20Knotch%20V1.2.2/widget-gallery.png)

</details>

*The animation and screenshots show Mac Knotch V1.2.2 (2.4.2) with sample media and files.*

## Install

Mac Knotch requires **Apple Silicon and macOS 14 or later**. The sidebar and floating panels use Liquid Glass on macOS 26 and later.

1. [Download Mac Knotch V1.2.dmg](https://github.com/fermiion/Mac-Knotch/releases/download/v2.4.0/Mac.Knotch.V1.2.dmg) and open the disk image.
2. Drag **Mac Knotch** to **Applications**. If you're updating, quit the app first and choose **Replace**.
3. Eject the disk image and open **Mac Knotch** from Applications.

Closing the main window keeps the shelf active. Press **⌘Q** to quit.

The build is locally signed and has no Apple notarization. macOS may display a warning or block it. You can also build from source.

[V1.1](https://github.com/fermiion/Mac-Knotch/releases/tag/v2.3.2) · [V1](https://github.com/fermiion/Mac-Knotch/releases/tag/v2.2.0) · [All releases](https://github.com/fermiion/Mac-Knotch/releases)

## Build from source

Use a Mac with Apple Silicon and the Xcode Command Line Tools. From the repository root, run

    ./build.sh
    open "build.noindex/Mac Knotch.app"

The build compiles the bundled media adapter, copies the app icon and signs the app locally. No package download is required. The [original SVG](Artwork/Mac%20Knotch%20Icon.svg) supplies the app and menu bar icons. To regenerate the bundled icon with Node.js and sharp installed, run `node Artwork/build-icon.cjs`. The [orange banner](Artwork/Mac%20Knotch%20Banner.svg) has idle and live versions. Regenerate both with `node Artwork/build-banner.cjs` using the same tools. The widget and settings tiles use built-in macOS symbols.

## Test

Run the checks in a temporary library with simulated playback and export the preview frames.

    CHECK_LIFECYCLE=1 RENDER_MOTION=1 ./build.sh test "$PWD/build.noindex/previews"

The lifecycle check runs a separate process that opens the main window, closes and reopens it, and sends Command-Q. See [verification results](Docs/Verification.md) for the checks and their limitations.

## Privacy and dependencies

Clipboard history starts disabled. Optional tools request access to the resources they use. Automatic playback relies on a private macOS media interface that can change in future system updates.

Mac Knotch includes [MediaRemote Adapter 0.9.1](Vendor/MediaRemoteAdapter/SOURCE.md) under the [BSD 3-Clause license](Vendor/MediaRemoteAdapter/LICENSE). The build includes a copy of that license in the app bundle.

The shelf design takes inspiration from [Droppy](https://getdroppy.app/). Mac Knotch is an independent project.
