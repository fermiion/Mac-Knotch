# Mac Knotch 2.4.2 user guide

## Open and quit

1. Quit the old app with Command-Q. Open the downloaded Mac Knotch disk image, drag **Mac Knotch** onto **Applications** and choose **Replace** if asked. Eject the disk image. Open **Finder → Applications → Mac Knotch**. Only one installed copy is needed.
2. The main window opens to **Live Activities**. Select **Test notch** for a six-second check at the top of each enabled display. Start a focus timer to try a continuing activity.
3. Closing the window keeps the shelf and Dock icon available. Click the Dock icon or use **File → Open Mac Knotch** to get the window back. Click the small menu bar symbol to open Command Center. Right-click it for app commands.
4. To stop the entire app, use **Quit Mac Knotch** in the sidebar, app menu or menu bar shortcut menu, or press **⌘Q** while the app is active. If screen recording is in progress, quit waits for the recorder. If it takes more than ten seconds, the app stays open. Stop recording from the menu bar and quit again.

## Software updates

Install [Mac Knotch with in-app updates](https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/Mac-Knotch.dmg) once if you have the original 2.4.2 release or an earlier version. Quit the app, drag the new copy to Applications, choose Replace and reopen it. Your preferences stay in place.

Starting with build 16, Mac Knotch checks daily while running. To check immediately, choose **Settings → General → Check for Updates** or **Mac Knotch → Check for Updates…** in the menu bar. Review the prompt and choose when to install and relaunch. Turning off **Automatically check for updates** leaves manual checks available. Checks contact GitHub for the signed feed. Mac Knotch verifies the download before extraction.

## Appearance

The expanded shelf fades from black to a frosted lower edge. On macOS 26 and later, the sidebar, floating panels and shortcut bar use Liquid Glass. Earlier systems use a standard translucent material. The closed notch stays black. Turn off **General → Glass effects** for solid backgrounds. Reduce Transparency and Increase Contrast in macOS Accessibility also select the solid appearance.

## Finding Mac Knotch in Apps

On the first launch of an installed build from Applications, Mac Knotch asks macOS to register the app and refresh its Spotlight entry in the background. It identifies as a Utilities app. A failed request can retry on the next launch. Mac Knotch never resets the system index. For the Apps view, follow [Apple’s instructions](https://support.apple.com/en-ie/guide/mac-help/mh35840/27/mac/27) and search for **Mac Knotch**. Local builds use a separate build.noindex folder to limit duplicate results.

## Playback

**Follow Mac playback** starts enabled. Play a song or video in an app that publishes to macOS Now Playing. A track change shows a short title banner, then the small artwork and animated bars. Pausing hides the song badge immediately. When no activity is running, the shelf disappears even if the tray contains files. Hover, click or drag files to the camera cutout or the top center edge to open it again. The bars indicate playback state and do not measure the sound. Recording and timer badges can appear beside the player.

If the shelf is expanded, click its Home button to collapse it. If another source is selected, click **Use Auto** in Live Activities. **Reconnect** restarts detection. When you click twice quickly, the player waits for confirmation before applying the second change. Check that macOS itself shows the track in Now Playing. The app cannot show a browser tab or player that supplies no playback information.

Automatic playback uses the bundled [MediaRemote Adapter 0.9.1](https://github.com/ungive/mediaremote-adapter/tree/v0.9.1). It uses the system Perl interpreter and a private macOS media interface that may change. Artwork, title, artist and timing come from local playback events. Mac Knotch does not scan tabs or record audio for this feature. Music and Spotify notifications provide a fallback for track changes. To choose a player directly, enable direct controls in **Media & tools**, select the playing app in **Now Playing** and allow Automation if prompted. Local audio also works through the plus button. Direct player features depend on the player and macOS permissions.

## Using the shelf

Home opens directly to the compact Now Playing bar. Click the artwork for the full player or use the controls to open the queue, seek, skip, pause or select audio output. Open **Widgets** from the strip under the shelf for Pomodoro, Notes, Camera and other tools. You can also start a timer in **Live Activities**. A running timer can still show its own badge when the shelf is closed.

* Click the three lines beside Previous to show **Up Next** in the shelf. Click again to hide it. With **Auto**, Mac Knotch requests upcoming titles from the active macOS player. Some apps or browser tabs share only a queue position or the current song. Use the refresh button after editing the queue, or open the source app for its full list. For local files, click an upcoming track to play it.
* If YouTube shares only the current song, keep the watch page open in the active player window and choose **Read YouTube playlist** in **Up Next**. In **System Settings → Privacy & Security → Accessibility**, enable **Mac Knotch** for your player. Up Next checks again while open or when you reopen it. You can turn playlist reading off in **Settings → Media & tools**.
* Mac Knotch matches YouTube’s Next link to a title on the page or reads consecutive numbered playlist entries. Playlist order can differ from shuffle or autoplay. If no title appears, expand the playlist in YouTube and click refresh in Up Next. Some players hide these links. Mac Knotch skips ambiguous results and keeps no browsing history.
* Open **Widgets → Audio** for the floating volume slider. Click the speaker to mute or unmute. Drag the slider or focus it and use the arrow keys. Outputs without a volume control show **Fixed output**.
* Move the pointer to the top center of a display. Click to open the shelf if hover is disabled. Swipe horizontally or use the floating strip below the shelf for Home, File Tray, Widgets and Clipboard. The last icon opens the floating tray. Click Home again to collapse. Right-click the shelf or strip for pin, edit and close actions.
* Drop files, folders, web links, text or images at the top of the screen. Shake a drag back and forth to call up a floating tray. In a floating tray, use the title menu for more trays, names and colors. Drag files back out to other apps.
* The shelf’s File Tray fits ten items per page in two rows of five. Swipe over the files or use the arrows to change pages. Swipe over the tray header to switch shelf sections.
* Click a tray item to select it, Command-click to select more, double-click to open and right-click for actions. Removing an entry keeps its original file in place. **Rename Original** changes the file in Finder.
* Choose Launcher in the menu bar icon’s right-click menu or the Widgets page to search local apps, tray items, notes and clipboard history. Try `15m` to start a timer or `(120+45)*1.18` to calculate. Press Return to run the selected result.
* In **Settings → Home widgets**, select a preset or choose up to four cards in the gallery. Drag the labels above the gallery to change their order. Use **Layout** to set widget widths. Use **Quick icons** with one or two widgets if you want the shortcut grid. Select **Presets → Now Playing** or **Reset** for the compact, music-only layout. When you upgrade from 2.0, a shelf containing just music or music followed by Pomodoro switches to this layout. The original three-widget default upgrades too. Other custom layouts keep their order and shortcuts. You can add widgets back at any time.
* Click the menu bar icon for Command Center. Use the selector at the bottom to switch between controls and system activity. In **Settings → Command Center**, choose a preset or drag rows to reorder controls. The Action Ring uses the first eight Command Center tiles. Use the launcher for tools outside the current layout.
* In **Settings → Shortcuts**, record combinations or choose **Load defaults**. Keys start unassigned. The optional defaults include ⌥ Space for search, ⇧⌘ V for clipboard, ⌥⌘ N for the shelf, ⌥⌘ B for a floating tray and ⌥⌘ C for Command Center.

## Tools and limits

| Area | In this build | Scope |
| --- | --- | --- |
| Shelf and motion | Automatic notch or island, per-display sizing, Home, File Tray, Widgets, Clipboard, Glass effects, pinning, hover delay, spring speed and Reduce Motion | The shape, timing and layout are independently tuned. No frame-rate guarantee. |
| Files | Multiple trays, grid or list, pins, Finder Services, one watched folder, Quick Look, sharing, AirDrop, ZIP creation, image conversion, text and barcode recognition, background removal | Moves out of trays request copies. ZIP extraction uses the default archive app. No hosted file transfer, full video converter or cross-device sync. |
| Clipboard | Opt-in history, text, images, files, colors, code, links, a three-card shelf, full-width ribbon with card and grid views, pins, tags, search, source exclusions and encrypted persistence | Click to copy, then paste in the target app. No automatic keystroke injection. |
| Music | Automatic Now Playing, local queue, shuffle, repeat, artwork, seeking, timed lyrics, optional Music and Spotify transport, full-screen desk clock | Put a matching `.lrc` beside a local track. No streaming lyric service or artist catalog. The desk clock runs on the unlocked desktop. |
| Work | Local notes, tasks, teleprompter, Pomodoro, calendar, app launcher, calculation, Action Ring, breathing guide, Stay Awake and window placement | Calendar can list the coming week with permission. Tasks are local. No remote task or note sync. |
| Capture | Interactive macOS screenshot and screen recording, text recognition, QR creation and scanning, camera mirror, voice memos and color sampler | Start Record Screen from search or the right-click menu. Select the area, then use the macOS stop control or Mac Knotch’s recording button. The video has no audio. No annotation studio or voice transcription. |
| System | Output volume, power, Caps Lock indicators, CPU, memory, disk, battery, estimated network transfer rates on active en interfaces, login setting, system emoji palette | Indicators coexist with macOS panels. Volume control depends on the output device. No per-app mixing, brightness replacement or custom lock screen. |

Other missing areas include the Droplet Store and SDK, phone companion, Beam and cloud services, notification replies, coding-agent controls, translation, weather, AI integrations, the full shortcut and widget catalogs, and the original updater. Mac Knotch is English-only. An exact reproduction of the reference app, its private services and animation behavior has not been established.

## Storage and permissions

The library is in `~/Library/Application Support/Mac Knotch`. If an existing Rill library is found before first use, that library and its original Keychain service are reused in place. Avoid running both versions at once. Notes, tasks, preferences and tray contents are stored in ordinary local files. Placing a clipboard item on a tray creates a separate copy outside the encrypted clipboard archive. Generated screenshots, recordings, conversions, snippets and ZIPs are under `Tray Files`. Clearing a tray leaves generated files in place. A watched folder adds newly appearing paths while Mac Knotch is running.

Clipboard history starts off. When enabled, it keeps new items in memory. It skips marked confidential or transient content and excluded source apps. Unmarked sensitive copies can still be stored. Source identification is best effort. Use app names or bundle identifiers as exclusions. Copies near an app switch can be skipped. Pinned items count toward the history limit and survive reductions. Persistent history uses AES-GCM and a local Keychain key. Turning off persistence requests deletion of the encrypted file. If deletion fails, saving stops and **Retry deletion** appears in Clipboard settings. Pausing history stops collection without clearing existing copies.

Optional functions may request Calendar, Camera, Microphone, Accessibility, Screen Recording, file or Automation access. Enable only the tools you need. The build is locally ad-hoc signed. It has no Apple Developer ID notarization, and rebuilding may require renewed permissions. A copy downloaded through another channel may be subject to Gatekeeper restrictions.
