# Mac Knotch

Control music, collect files and check live activities from the top of your Mac screen. Mac Knotch is a native SwiftUI and AppKit app for Apple Silicon running macOS 14 or later.

[![Mac Knotch expanding on hover to show Timeless by The Weeknd and Playboi Carti with playback controls](Docs/hover.gif)](Docs/now-playing.png)

<p align="center">
  <a href="Docs/widgets.png"><img src="Docs/widgets.png" width="49%" alt="Widgets for music, calendar, audio, notes, Pomodoro and more"></a>
  <a href="Docs/file-tray.png"><img src="Docs/file-tray.png" width="49%" alt="File Tray with a drop area, Add files and Paste controls"></a>
</p>

## Install

[Download Mac Notch V1.1.dmg](https://github.com/fermiion/Mac-Knotch/releases/tag/v2.3.2) · [Previous release (V1)](https://github.com/fermiion/Mac-Knotch/releases/tag/v2.2.0)

Open the disk image and drag **Mac Knotch** to **Applications**. Eject the disk image and open the app from Finder. To update, quit Mac Knotch first and choose **Replace** when copying the new version.

The downloadable build is locally signed and has no Apple notarization. macOS may display a warning or block it. You can also build from source.

## Try it

- Play a song and hover at the top center of the screen. Use the playback controls, scrubber or audio output selector.
- Drag files onto the shelf. Select a file and click the eye icon for Quick Look.
- Open Widgets for Pomodoro, notes, calendar, system stats and other tools.
- Close the main window to keep the shelf active. Press **⌘Q** to quit.

See the [user guide](Docs/Guide.md) for shortcuts, privacy choices, supported features and limitations.

## Build from source

Use a Mac with Apple Silicon and the Xcode Command Line Tools. From the repository root, run

    ./build.sh
    open "build.noindex/Mac Knotch.app"

The build compiles the bundled media adapter, copies the app icon and signs the app locally. No package download is required. The [original SVG](Artwork/Mac_Knotch_3D_Subtle_Glow.svg) supplies the app and menu bar icons. To regenerate the bundled icon with Node.js and sharp installed, run `node Artwork/build-icon.cjs`. The [orange banner](Artwork/Mac_Knotch_Orange_Liquid_Banner.svg) has idle and live versions. Regenerate both with `node Artwork/build-banner.cjs` using the same tools. The widget and settings tiles use built-in macOS symbols.

## Test

Run the checks in a temporary library with simulated playback and export the preview frames.

    CHECK_LIFECYCLE=1 RENDER_MOTION=1 ./build.sh test "$PWD/build.noindex/previews"

The lifecycle check runs a separate process that opens the main window, closes and reopens it, and sends Command-Q. See [verification results](Verification.md) for the checks and their limitations.

## Privacy and dependencies

Clipboard history starts disabled. Optional tools request access to the resources they use. Automatic playback relies on a private macOS media interface that can change in future system updates.

Mac Knotch includes [MediaRemote Adapter 0.9.1](Vendor/MediaRemoteAdapter/SOURCE.md) under the [BSD 3-Clause license](Vendor/MediaRemoteAdapter/LICENSE). The build includes a copy of that license in the app bundle.

The shelf design takes inspiration from [Droppy](https://getdroppy.app/). Mac Knotch is an independent project.
