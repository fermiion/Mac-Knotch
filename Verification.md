# Mac Knotch 2.3.2 verification

This build targets Apple Silicon on macOS 14 or later. All 82 automated checks passed on 18 December 2026, including six registration checks. The suite rendered 54 offscreen views, including the idle dashboard and the solid appearance at minimum window size. AppKit opened the main window, accepted synthetic playback with the window closed, reopened the window and handled Command-Q in an isolated process.

## Packaging

The compressed DMG passed checksum verification. After decompression, the filesystem matched the prepared image byte for byte. All 26 entries in the extracted app matched the build, including files, executable permissions and framework links. The standard Applications shortcut and the Finder layout records verified. The new HFS+ image has no placeholder Finder coordinates on normal app files or folders. The extracted copy passed strict signature validation and the bundle self-check.

## Desktop limits

The session reported zero displays and no access to the desktop’s Launch Services or Spotlight servers. The registration tests check target selection, failure handling and indexing requests using simulated responses. Live shelf blur, glass refraction and the older macOS material fallback were not tested on a physical desktop. The compact player received synthetic mouse clicks at both edges and the center. Playback command tests used a simulated receiver. Actual Apps grid visibility, Finder installation, interactive launch and live media playback were not observed in this session. The app is locally signed without Apple notarization.

## Passed checks

1. Fresh install uses a music-only shelf
2. Upgrade preserves the tray and timer settings while removing the old timer and icons
3. Restoring widgets manually survives relaunch
4. Reset restores the compact player
5. Legacy three-widget default upgrades
6. Custom layouts keep their order and shortcut preference
7. Compact player and wider custom layouts have independent sizes
8. Pointer area follows the displayed player width
9. Page controls stay reachable and clicks pass through beside and below them
10. Smaller hover expansion
11. Island mode keeps the same usable player width
12. Hidden stats skip detailed sampling
13. Multiple stats views share samples and stop after the last one closes
14. Local queue at rest has no playback timer
15. Playback starts the clock
16. 100 elapsed-time updates produce zero player-wide refreshes and ignore repeated values
17. Lyric line follows playback and backward seeks
18. Pause invalidates the playback clock
19. System and user Applications locations register separately
20. Updating the build triggers a fresh registration
21. Mounted images, staging and test copies skip registration
22. Unavailable Launch Services can retry without marking the app registered
23. Only the installed application is submitted for indexing
24. Failed indexing leaves the update eligible for another attempt
25. Preferences without appearance settings load
26. Entry types
27. Duplicate suppression and pin order
28. Independent trays
29. Save and restore notes, files and shortcuts
30. Encrypted clipboard round trip
31. Modified ciphertext rejected
32. Clipboard deduplication and search
33. Clipboard capacity and pin retention
34. Calculator precedence and invalid input
35. Drag shake recognition
36. Straight drags stay quiet
37. Timestamped lyrics
38. Timer uses a deadline
39. Timer finishes exactly once
40. Image conversion · JPEG
41. Image conversion · PNG
42. Image conversion · TIFF
43. Image conversion · PDF
44. Image conversion · Fit to 1200 px
45. ZIP integrity and name collision avoidance
46. Unique tool identifiers
47. All tool symbols available
48. Idle and live banners load at Retina resolution
49. Menu bar uses a separate full-color copy of the app icon
50. Local application icon and built-in settings symbols are available
51. Shelf and page selector fit the panel
52. Clipboard filters
53. First play click reaches transport without a live stream
54. Active track gets an explicit pause command
55. Rejected pause tries toggle once
56. Paused track gets an explicit resume command
57. Late rejection cannot reverse a confirmed state change
58. Toggle-only player receives one supported command
59. Changing source discards an in-flight retry
60. Automatic playback is on by default
61. Shortcuts reserve Command-Q and Command-W
62. Fragmented browser event, artwork and parent app
63. Elapsed time, duration and new-track banner
64. Duplicate player snapshots reuse artwork without republishing metadata
65. Timer and song coexist
66. Recording, music and timer fit together
67. Playback advances between events
68. Pause freezes progress with brief visibility
69. Track change cancels an intervening clear
70. Stopped playback clears the activity
71. Malformed messages skipped and empty stream event recognized
72. Spotify fallback notification
73. Disabling detection ignores media events
74. Notch test without any music
75. Cached display preview keeps the original clipboard image intact
76. System monitor rate units
77. Compact player accepts both edge clicks and center click exactly once
78. Main window opened on launch
79. Quit targets NSApplication
80. Automatic listener processes playback while the main window is closed
81. Window closes and reopens without duplicates
82. AppKit delivered willTerminate
