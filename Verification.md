# Mac Knotch V1.2 (2.4.0, build 12)

On 18 December 2026, 102 automated checks passed with synthetic data. The suite rendered 54 offscreen views plus the motion preview. The AppKit test process opened and reopened the window, received simulated Now Playing events and handled Command-Q. The recording test used a simulated callback and a temporary file. Concurrent export and watched-folder checks used real temporary files.

## Packaging

The local disk image passed checksum verification. The decompressed filesystem matched the prepared image. All 26 app entries matched the build, including executable permissions and framework links. Finder layout, Applications shortcut, local signature and bundle self-check passed.

## Desktop limitations

The test session reported zero visible displays and Launch Services errors. Running the extracted app bundle with the render flag aborted in macOS application registration during NSApplication initialization. Its identical executable outside the bundle rendered the shelf at 782 × 332. This leaves normal Finder launch and Apps grid registration unverified. A desktop test should also cover Music, Spotify, browser playback, live recording, permission dialogs, clipboard switches, VoiceOver, sleep and wake, multiple displays, glass contrast and animation smoothness.

## Passed checks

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
28. Smaller hover expansion
29. Island mode keeps the same usable player width
30. Hidden stats skip detailed sampling
31. Multiple stats views share samples and stop after the last one closes
32. Local queue at rest has no playback timer
33. Playback starts the clock
34. 100 elapsed-time updates produce zero player-wide refreshes and ignore repeated values
35. Lyric line follows playback and backward seeks
36. Pause invalidates the playback clock
37. System and user Applications locations register separately
38. Updating the build triggers a fresh registration
39. Mounted images, staging and test copies skip registration
40. Unavailable Launch Services can retry without marking the app registered
41. Only the installed application is submitted for indexing
42. Failed indexing leaves the update eligible for another attempt
43. Preferences without appearance settings load
44. Entry types
45. Duplicate suppression and pin order
46. Independent trays
47. Save and restore notes, files and shortcuts
48. Encrypted clipboard round trip
49. Modified ciphertext rejected
50. Clipboard deduplication and search
51. Clipboard capacity and pin retention
52. Calculator precedence and invalid input
53. Drag shake recognition
54. Straight drags stay quiet
55. Timestamped lyrics
56. Timer uses a deadline
57. Timer finishes exactly once
58. Image conversion · JPEG
59. Image conversion · PNG
60. Image conversion · TIFF
61. Image conversion · PDF
62. Image conversion · Fit to 1200 px
63. ZIP integrity and name collision avoidance
64. Unique tool identifiers
65. All tool symbols available
66. Idle and live banners load at Retina resolution
67. Menu bar uses a separate full-color copy of the app icon
68. Local application icon and built-in settings symbols are available
69. Shelf and page selector fit the panel
70. Clipboard filters
71. First play click reaches transport without a live stream
72. Active track gets an explicit pause command
73. Rejected pause tries toggle once
74. Paused track gets an explicit resume command
75. Late rejection cannot reverse a confirmed state change
76. Toggle-only player receives one supported command
77. Rapid click waits for the first playback confirmation
78. Second click resumes after pause confirmation
79. Changing source discards an in-flight retry
80. Automatic playback is on by default
81. Shortcuts reserve Command-Q and Command-W
82. Fragmented browser event, artwork and parent app
83. Elapsed time, duration and new-track banner
84. Duplicate player snapshots reuse artwork without republishing metadata
85. Timer and song coexist
86. Recording, music and timer fit together
87. Playback advances between events
88. Pause freezes progress with brief visibility
89. Track change cancels an intervening clear
90. Stopped playback clears the activity
91. Malformed messages skipped and empty stream event recognized
92. Spotify fallback notification
93. Disabling detection ignores media events
94. Notch test without any music
95. Cached display preview keeps the original clipboard image intact
96. System monitor rate units
97. Compact player accepts both edge clicks and center click exactly once
98. Main window opened on launch
99. Quit targets NSApplication
100. Automatic listener processes playback while the main window is closed
101. Window closes and reopens without duplicates
102. AppKit delivered willTerminate
