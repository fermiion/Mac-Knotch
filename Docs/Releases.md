# Mac Knotch version history

[Published installers](https://github.com/fermiion/Mac-Knotch/releases)

## Mac Knotch 2.4.2

**Windows Build 23** · [Windows x64 EXE](https://raw.githubusercontent.com/fermiion/Mac-Knotch/cda39dd4ab0bd2c7b39e5d322b51758f7c155f1c/Mac-Knotch.exe) · [Verification results](Verification.md#windows-build-23)

Mac Knotch now installs for your account, adds a Start menu shortcut and appears in Installed apps. On Windows Build 21 or 22, choose **General → Check for Updates** to migrate your portable copy. macOS remains on Build 22.

**Build 22** · [Mac DMG](https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/build-22/Mac-Knotch.dmg) · [Windows x64 EXE](https://raw.githubusercontent.com/fermiion/Mac-Knotch/01baa5480664541e328107af6cd9d655b6ab14a7/Mac-Knotch.exe) · [Verification results](Verification.md#build-22)

The artwork, text, controls and shortcut bar now bounce with the shelf as it opens and closes. Your existing motion preferences stay in effect. Choose **General → Check for Updates** on Mac Build 16 or later or Windows Build 21 or later.

**Windows Build 21** · [Download Windows x64 EXE](https://raw.githubusercontent.com/fermiion/Mac-Knotch/8d363aac26ac5ec5aa832eae89a52ede4665b159/Mac-Knotch.exe) · [Verification results](Verification.md#windows-build-21)

Choose **General → Check for Updates** and confirm the restart. Mac Knotch verifies a signed Windows update, saves your library and replaces the executable in place. The updater keeps a backup until the new app starts. If you use Build 20 or earlier on Windows, [download the new copy once](../Windows/README.md#updating-windows) to enable in-app updates. The corresponding macOS version was Build 20.

Windows SHA-256 `b11b5b95baa387a394059d89a0df01c70a0c4aa91295df6c8556c1fc74b27898`

**Build 20** · [Mac DMG](https://github.com/fermiion/Mac-Knotch/releases/download/v2.4.2-build.20/Mac-Knotch-2.4.2-build20.dmg) · [Windows x64 EXE](https://github.com/fermiion/Mac-Knotch/releases/download/v2.4.2-build.20/Mac-Knotch-2.4.2-build20.exe)

The shelf has a stronger bounce when it opens and closes. Move the pointer back during closing and the motion reverses smoothly. Your saved settings stay the same.

Play music while a focus timer is running to see a separate album art tile on the left of the collapsed shelf. Click it to open Now Playing. The tile hides while you adjust volume.

[Build 20 verification results](Verification.md#build-20)

- Mac SHA-256 `6473ef7d33cdf4b59ff1de2c2b00534690038729d3b41fbfa11a357372d4cf63`
- Windows SHA-256 `c586f0ca37245ef831f4454dfaff5fdd8f98eb0d9d8e432186e47a013fd2d0c3`

**Build 19** · [Download for Mac](https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/build-19/Mac-Knotch.dmg) · [Windows preview](../Windows/README.md)

The shelf opens with a gentle bounce and settles more quickly when it closes. Moving the pointer back during closing reverses the motion smoothly. On Windows, the shortcut bar follows the shelf as it expands and collapses.

Choose **General → Check for Updates** on Mac builds 16–18 or Windows build 18. On Windows, quit the app after downloading and replace the old executable.

[Build 19 verification results](Verification.md#build-19) · Mac SHA-256 `64e1fbde5cc30527f0426a4eed28d41790119eb50e0494d23881985cd8eebe61`

**Build 18** · [Download Build 18](https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/build-18/Mac-Knotch.dmg)

- The floating Audio slider responds immediately to dragging and replaces the blue focus rectangle with a subtle track highlight.
- Command Center keeps its menu inside the panel so selecting an action no longer dismisses the menu before the click registers.
- **Read YouTube playlist** opens Accessibility settings when permission is missing. Up Next checks again after access is granted and can match YouTube’s Next link to a title even when the playlist has no numbered entries.

[Build 18 verification results](Verification.md#build-18) · SHA-256 `e63ce2d0a517d4229e06b31e96f5e27e725de2eec7b80fab78a3454c44caa69c`

**Build 17** · [Download Build 17](https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/build-17/Mac-Knotch.dmg)

The floating Audio panel has a smaller glass layout and a wider slider. Up Next now requests songs from the current position in long queues. For YouTube playlists, you can [allow Mac Knotch to read playlist links](Guide.md#using-the-shelf) when the player shares no queue. This option starts off.

**Build 16** · [Download Build 16](https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/build-16/Mac-Knotch.dmg). This build introduced daily update checks and **Settings → General → Check for Updates**. You choose when to install each update.

Swipe through the File Tray in pages of ten. Click the list beside Previous to see upcoming local tracks or the queue shared by the active player. [Using the shelf](Guide.md#using-the-shelf)

**Build 14** · [Original Mac Knotch 2.4.2.dmg](https://github.com/fermiion/Mac-Knotch/releases/download/v2.4.2/Mac-Knotch-2.4.2.dmg)

Build 14 hides the shelf when idle. Pausing music hides its badge immediately, and files saved in the tray no longer keep the notch visible. Hover, click or drag to the top center to reopen it. The shelf now expands from the idle notch and carries the controls with it as it closes. [Verification results](Verification.md#build-14)

This release also includes the changes from build 13. The compact volume control hides companion badges during adjustment. Shelf buttons respond to clicks without a white background.

## Mac Knotch 2.4.0

Build 12 for Apple Silicon and macOS 14 or later. The installer is [Mac Knotch 2.4.0.dmg](https://github.com/fermiion/Mac-Knotch/releases/download/v2.4.0/Mac-Knotch-2.4.0.dmg). It is locally signed and has no Apple notarization.

- Playback waits for confirmation before acting on rapid clicks and reports unconfirmed changes.
- Clipboard exclusions check app names and bundle identifiers. History reductions preserve pins, repeat copies refresh attribution and failed archive deletion can be retried.
- Parallel exports get distinct names. Folder scans run in the background and retain the previous snapshot on failure. Renames update matching clipboard file paths.
- Quit waits for screen recording to finish. Pomodoro reset preserves the current mode. Tray names stay distinct after a deletion and the calculator rejects split numbers.
- The compact dashboard fits all playback settings and shortcuts. The gallery signals more widgets below. The shelf respects increased contrast and reduced transparency.

**Testing** · 102 automated checks passed. The packaged app’s render check stopped during macOS registration in a session with no visible displays. Finder launch and real media playback still need desktop verification. [Full test results](https://github.com/fermiion/Mac-Knotch/blob/v2.4.0/Verification.md)

**Install** · Quit Mac Knotch, open the disk image and drag the app to Applications. Choose Replace to update, eject the disk image and open Mac Knotch from Applications.

SHA-256 `39f819199818ccc23c54446523ed4bd3a73a9720a668260328525a63087759f2`

## Mac Knotch 2.3.2

Mac Knotch 2.3.2 runs on Apple Silicon Macs running macOS 14 or later.

- Play and pause now use the commands the player supports. Reconnecting no longer drops the first click.
- Buttons respond across their full area with a brief highlight and spring animation. Reduce Motion keeps the highlight.
- The new orange icon and banner accompany a redesigned dashboard with Liquid Glass on macOS 26 and later. The notch keeps its black fade and frosted controls.

Download [Mac Knotch 2.3.2.dmg](https://github.com/fermiion/Mac-Knotch/releases/download/v2.3.2/Mac-Knotch-2.3.2.dmg), drag Mac Knotch to Applications and eject the disk image. If you are updating an existing copy, quit the app first.

This build is locally signed and has no Apple notarization. macOS may block opening it. Automatic playback uses a private macOS interface and depends on the active player.

The SHA-256 checksum of the disk image is `e8d1e7ace3e9fd6e7c38bf8bbf079371e26cdf53528f9be76c7c35f46e8e9ede`.

## Mac Knotch 2.1.1

Installer [Mac Knotch 2.1.1.dmg](https://github.com/fermiion/Mac-Knotch/releases/download/v2.1.1/Mac-Knotch-2.1.1.dmg)

The [first release](https://github.com/fermiion/Mac-Knotch/releases/tag/v2.1.1) includes the compact Now Playing shelf, drag-and-drop file trays and customizable widgets.
