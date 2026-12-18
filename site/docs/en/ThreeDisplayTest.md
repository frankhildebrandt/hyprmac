# Live test with three displays

[Animations](Animations.md) · [Layout constraints](Workspaces.md#minimum-sizes) · [App
test](GettingStarted.md#verification)

On December 16, 2026, the locally signed release app ran on Apple Silicon with macOS 26.6.2 and
[System Integrity Protection (SIP)](GettingStarted.md#system-protection-and-permissions)
enabled. Nine windows from eight apps spanned two landscape displays and one portrait display.
The test instance used its own configuration and an empty state directory. Measurements covered
only window data.

## Target geometry

The CLI and MCP switched layouts per workspace. In addition to `desktop status`, a separate
process checked AX window frames, display bounds, and the gap between every pair of windows.

| Transition | First run | After fixes | Smallest final gap |
| --- | ---: | ---: | ---: |
| Start in Dwindle | 7 of 9 | 9 of 9 | 8 pt |
| Dwindle → Master | 7 of 9 | 9 of 9 | 8 pt |
| Master → Dwindle | 7 of 9 | 9 of 9 | 8 pt |

In the first run, a browser extended beyond the display edge when its position and size changed
simultaneously. Separate system animations fixed the problem. On the portrait display, two
windows remained at least 700 and 800 points wide respectively, even after repeated attempts.
With three gaps of eight points each, a two-column split fell 84 points short.

In Dwindle, the lower columns ended up 800 and 616 points wide. Master placed the main window
on top. The other three windows fit underneath at heights of 500, 520, and 360 points. All four
were 1,424 points wide.

## Time to a stable layout

In the final run, the measurement process queried the WindowServer for frames about 71 times
per second. Timing began immediately before the CLI call for the portrait display and ended at
the first observation where all four frames were on target and stayed there through the next
check.

| Transition on the portrait display | Time |
| --- | ---: |
| First switch to Master while determining minimum sizes | 1,749 ms |
| Back to Dwindle | 562 ms |
| Switch to Master again with known limits | 586 ms |
| Back to Dwindle again | 525 ms |

In the previous run, each newly detected limit started another animation. As a result, the
first switch to Master took 2,857 ms. Corrections now apply directly. The regular layout
duration stayed at 300 ms in both runs.

These are individual measurements that include CLI, IPC, and app response times. During the
second switch to Master, one of the four windows showed only four visible geometry changes.
Window frames alone reveal neither the frame rate nor how smoothly the window contents
appeared.

## Input and return

- Simulated mouse movements without clicks changed both the focused macOS window and the active
  HyprMac workspace on each display. The Accessibility query also identified the window under a
  screen-sized Dock layer.
- Two temporary keyboard shortcuts switched between Master and Dwindle.
- A floating window moved externally via Accessibility retained its position across layout
  changes and could be tiled again. The measurements excluded manual dragging with the mouse
  button held down.
- Switching to an empty workspace hid only the two windows on the left display. On return, all
  nine windows were on target and the previously active window on the left had focus.
- At the end, the external verification tool restored the frames, focus, and stacking order
  saved before each run. When HyprMac quits normally, windows keep their most recent frames.

## SCStream with separate test windows

The [preview](Animations.md#scstream-for-selected-apps) run used the same three displays and a
dedicated AppKit test app. The test restricted window management to that app's process ID. The
nine application windows described above took no part in this run.

After `bash scripts/build.sh`, running `python3 scripts/test-app.py --stream-displays` opens
two windows per display. With Screen Recording permission, six window images and three empty
panels were ready. Gaps changed from 8 to 77 points and back. Both transitions ended with six
confirmed handoffs, no remaining previews, and no timeouts. Once the selection was turned off,
no panel remained prepared.

An additional measurement process observed only the test instance's preview panel. During a
linear transition lasting 1,700 ms, it recorded 65 distinct positions of the tile edge. The
edge reached its target at 2,298 points. Outside the tiles, the panel remained transparent at
the measurement point. Observation began only after the panel appeared. This confirms movement
of the image in the panel but says nothing about the actual frame rate on the display.
