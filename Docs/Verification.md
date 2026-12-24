# Mac Knotch 2.4.2 verification

## Windows Build 23

The [Windows run](https://github.com/fermiion/Mac-Knotch/actions/runs/51669800249) tested [2.4.2.23](https://github.com/fermiion/Mac-Knotch/tree/2bf58dff878d1e70e938f48ba4f8d21eb36f50d3/Windows) on Windows build 26100. It verified migration from a portable copy, sign-in startup, Installed apps registration and launch from Start after deleting the download. Fresh installation and uninstall passed, and the library survived uninstall.

The packaged desktop checks passed, including Command Center, Up Next, Audio and rapid animation reversals. The updater rejected altered or incomplete downloads and restored the old copy after a simulated startup failure.

The public feed offered Build 23 to Build 22 and reported Build 23 as current. The signed download matched the tested EXE byte for byte.

Windows x64 SHA-256 — `7628995d69527c2d294387fd08422b3df25e82abac0c8a1d5f084d7e663aeacc`

## Build 22

All 182 Mac checks passed, including a live panel check that measured content scaling during opening and closing. Both public Mac downloads matched the signed disk image. Sparkle offered Build 22 to Build 20 and reported Build 22 as current.

The [Windows workflow](https://github.com/fermiion/Mac-Knotch/actions/runs/51477979223) passed its desktop and restart tests. The executable matched the SHA-256 recorded by that job. The Windows client verified the signed manifest and the executable before publication.

## Windows Build 21

The [Windows workflow](https://github.com/fermiion/Mac-Knotch/actions/runs/51474901206) ran the updater from a disposable test executable. The helper waited for that process to exit, replaced it with the packaged Windows app and removed its backup after the new app confirmed startup. The workflow checked the path and SHA-256 of the running copy. It also ran the desktop tests on the packaged app.

Separate tests rejected altered manifests, incomplete or oversized downloads and changed bytes. Simulating an unsuccessful startup restored the original file. The restart test used an isolated signing key. Build 21 is the first Windows version that can install future updates in place.

The Windows client’s download code verified the public manifest using the embedded public key and downloaded all 82,779,200 bytes from the pinned GitHub commit. The downloaded EXE matched the tested file.

## Build 20

All 181 Mac checks passed. They covered opening and closing at three animation speeds, reversing direction mid-animation, clicking the left activity tile and hiding its click target during volume changes. The disk image passed checksum verification, and all 178 entries in the packaged app matched the original bundle.

The [Windows desktop checks](https://github.com/fermiion/Mac-Knotch/actions/runs/51472394312) passed on the packaged x64 app. They exercised the Now Playing tile with a running timer and checked that the shelf and shortcut bar settled together after rapid reversals. The downloaded executable matched the SHA-256 recorded by the Windows build.

These checks used simulated playback and did not include an in-place upgrade.

## Build 19

All 172 Mac checks passed, including rapid hover reversals and rebound tests at three animation speeds. Both public Mac downloads matched the signed installer. Sparkle read the live feed, offered Build 19 to Build 18 and reported Build 19 as current.

The [Windows desktop checks](https://github.com/fermiion/Mac-Knotch/actions/runs/51407728539) passed on the packaged x64 app. The tests checked that the shelf and shortcut bar settle together after rapid reversals and that Reduce Motion skips the spring.

These tests did not measure frame rates on physical displays or perform an in-place upgrade.

## Build 18

All 161 automated checks passed. The panel tests sent clicks to all four Command Center menu actions, eight tiles, Settings, the queue button and the audio output button. A simulated audio device received the final volume level after 500 rapid inputs. The YouTube tests simulated a permission change and checked that Up Next matched a player’s Next link while ignoring unrelated recommendations and stale tabs.

The published installer matched the local disk image and passed signature verification with Build 17’s update key. Sparkle offered Build 18 to Build 17 and reported Build 18 as current when checking the same public feed.

These checks did not include a full install and relaunch, live YouTube playback, a real permission dialog or a physical audio device.

## Build 14

On 18 December 2026, 114 automated checks passed with synthetic data. The suite rendered 58 offscreen views plus the motion preview. The AppKit test process opened and reopened the window, received simulated Now Playing events and handled Command-Q. The recording test used a simulated callback and a temporary file. Concurrent export and watched-folder checks used real temporary files.

The folder-watcher check failed in a separate run under /private/tmp. All checks passed using the same test executable with the temporary library inside the project build folder. The cause of the difference is unconfirmed.

### Packaging

The local disk image passed checksum verification. The decompressed filesystem matched the prepared image. All 26 app entries matched the build, including executable permissions and framework links. Finder layout, Applications shortcut, local signature and bundle self-check passed.

### Desktop limitations

The test session reported zero visible displays and Launch Services errors. In the 2.4.0 test, running the extracted app bundle with the render flag aborted in macOS application registration during NSApplication initialization. Its identical executable outside the bundle rendered the shelf at 782 × 332. This leaves normal Finder launch and Apps grid registration unverified. A desktop test should also cover Music, Spotify, browser playback, live recording, permission dialogs, clipboard switches, VoiceOver, sleep and wake, multiple displays, glass contrast and animation smoothness.

### Passed checks

1. Skip ambiguous and excluded clipboard sources
2. Duplicate clip updates source and keeps pin
3. History reduction applies immediately
4. Rename refreshes clipboard references
5. Concurrent exports reserve distinct paths
6. Failed deletion pauses saving and offers retry
7. Retry deletes old archive and clears pending flag
8. Deleting an absent clipboard archive succeeds
9. Tray names remain distinct after deleting a tray
10. Dashboard reset preserves break mode
11. Calculator rejects split numbers and accepts spaced operators
12. Unconfirmed pause reports failure without blindly toggling
13. Track change cancels queued playback intent
14. Two concurrent writes publish both payloads
15. Watcher ignores existing files and collects new ones
16. Quit waits for the recording callback
17. A stalled recording cancels quit after the deadline
18. Recording is added to tray before deferred quit reply
19. Fresh install uses a music-only shelf
20. Upgrade preserves the tray and timer settings while removing the old timer and icons
21. Restoring widgets manually survives relaunch
22. Reset restores the compact player
23. Legacy three-widget default upgrades
24. Custom layouts keep their order and shortcut preference
25. Compact player and wider custom layouts have independent sizes
26. Pointer area follows the displayed player width
27. Page controls stay reachable and clicks pass through beside and below them
28. No blank bar during idle hover delay
29. Smaller hover expansion for visible activities
30. Island mode keeps the same usable player width
31. Hidden stats skip detailed sampling
32. Multiple stats views share samples and stop after the last one closes
33. Local queue at rest has no playback timer
34. Playback starts the clock
35. 100 elapsed-time updates produce zero player-wide refreshes and ignore repeated values
36. Lyric line follows playback and backward seeks
37. Pause invalidates the playback clock
38. System and user Applications locations register separately
39. Updating the build triggers a fresh registration
40. Mounted images, staging and test copies skip registration
41. Unavailable Launch Services can retry without marking the app registered
42. Only the installed application is submitted for indexing
43. Failed indexing leaves the update eligible for another attempt
44. Preferences without appearance settings load
45. Entry types
46. Duplicate suppression and pin order
47. Independent trays
48. Save and restore notes, files and shortcuts
49. Encrypted clipboard round trip
50. Modified ciphertext rejected
51. Clipboard deduplication and search
52. Clipboard capacity and pin retention
53. Calculator precedence and invalid input
54. Drag shake recognition
55. Straight drags stay quiet
56. Timestamped lyrics
57. Timer uses a deadline
58. Timer finishes exactly once
59. Image conversion · JPEG
60. Image conversion · PNG
61. Image conversion · TIFF
62. Image conversion · PDF
63. Image conversion · Fit to 1200 px
64. ZIP integrity and name collision avoidance
65. Unique tool identifiers
66. All tool symbols available
67. Idle and live banners load at Retina resolution
68. Menu bar uses a separate full-color copy of the app icon
69. Local application icon and built-in settings symbols are available
70. Shelf and page selector fit the panel
71. Clipboard filters
72. First play click reaches transport without a live stream
73. Active track gets an explicit pause command
74. Rejected pause tries toggle once
75. Paused track gets an explicit resume command
76. Late rejection cannot reverse a confirmed state change
77. Toggle-only player receives one supported command
78. Rapid click waits for the first playback confirmation
79. Second click resumes after pause confirmation
80. Changing source discards an in-flight retry
81. Automatic playback is on by default
82. Shortcuts reserve Command-Q and Command-W
83. Idle shelf reserves no visible space
84. Idle pill only activates at the top edge
85. Idle pointer target stays within the physical cutout
86. Stored tray items remain accessible without a persistent badge
87. Volume wakes the hidden shelf
88. Volume dismissal returns to hidden idle
89. Fragmented browser event, artwork and parent app
90. Elapsed time, duration and new-track banner
91. Duplicate player snapshots reuse artwork without republishing metadata
92. Timer and song coexist
93. Recording, music and timer fit together
94. Compact volume hides every companion and its hit area
95. Mute keeps the volume display exclusive
96. Music, timer and recording return after volume changes
97. Other alerts retain normal companion behavior
98. Disabled volume alerts leave playback alone
99. Playback advances between events
100. Pause hides the idle notch and preserves position
101. Track change cancels an intervening clear
102. Stopped playback clears the activity
103. Malformed messages skipped and empty stream event recognized
104. Spotify fallback notification
105. Disabling detection ignores media events
106. Notch test without any music
107. Cached display preview keeps the original clipboard image intact
108. System monitor rate units
109. Compact player accepts both edge clicks and center click exactly once
110. Main window opened on launch
111. Quit targets NSApplication
112. Automatic listener processes playback while the main window is closed
113. Window closes and reopens without duplicates
114. AppKit delivered willTerminate
