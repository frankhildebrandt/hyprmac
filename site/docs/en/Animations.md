# Animations on macOS

[Overview](../../../README.md) · [Window synchronization](Synchronization.md) · [IPC](Control.md)

The [initial release](GettingStarted.md) moves windows through Accessibility (AX). For
individual apps, an SCStream preview can show the movement while AX places the real window at
its destination.

[System Integrity Protection (SIP)](GettingStarted.md#system-protection-and-permissions) stays
fully enabled. Our goal is interruptible movement and resizing with configurable Bézier curves.
Speed also depends on the target app. Native macOS window frames suffice for the first release.
Custom gradient borders have lower priority.

## Animation duration

| Animation | Default duration |
| --- | ---: |
| Layout change | 300 ms |
| Move only | 180 ms |
| Resize only | 250 ms |

The duration describes the planned interpolation. You can adjust each of the three values in
the [Lua configuration](Control.md#lua-and-live-reload). Under [manual mouse
control](Synchronization.md#decision-sequence-for-each-window), the window follows input
immediately.

Some apps report a mode with their own animations through `AXEnhancedUserInterface`. AX may
then return the target while the WindowServer still shows an intermediate frame. Size and
position changes in rapid succession can overwrite each other. HyprMac shrinks these windows
first, then moves them and enlarges them at the destination if necessary. Between steps, it
performs a limited number of checks on the visible frames in the WindowServer. The app setting
stays unchanged. macOS determines the duration and curve of these steps.

In the [live test with three displays](ThreeDisplayTest.md), four windows took 586 ms to reach
a stable layout when switching back to Master. HyprMac corrects for newly detected minimum
sizes without adding another animation of its own. Determining the limits for the first time
still takes extra time.

In the [comparison of 250 and 300
ms](../../../Experiments/WindowAnimation/LiveTest.md#vergleich-von-250-und-300-ms), Teams, Grok Bot,
and vzctl reached their targets by the first check in both 300 ms runs. At 250 ms, the
prototype released the vzctl window only 77 to 81 ms after the animation ended.

## SCStream for selected apps

The [per-app selection](GettingStarted.md#scstream-per-app) starts empty. For matching windows
on visible workspaces, HyprMac checks Screen Recording permission. The [window
filter](https://developer.apple.com/documentation/screencapturekit/sccontentfilter) targets one
window. Window number, process, and bundle ID must match. The filter excludes the pointer,
shadows, child windows, audio, and microphone. The source delivers at most 30 frames per second
with a [queue
depth](https://developer.apple.com/documentation/screencapturekit/scstreamconfiguration/queuedepth)
of three. HyprMac keeps the latest available frame. If the source is interrupted, it discards
that frame and ends the preview.

1. HyprMac keeps an empty, nonactivating panel ready for each participating display. On a
   layout change, it reads the window order. Start and destination must lie entirely within the
   same work area. If another regular window covers the starting area, HyprMac uses AX for that
   tile. Small controls from the same app may remain visible within the title bar.
2. Core Animation interpolates the position and size of a still image using the configured
   Bézier curve. Animation timing is independent of the source frame rate. All tiles in a
   change share a start time with a lead of one frame interval on the slowest participating
   display. If the refresh rate is unknown, the lead time is 33 ms.
3. The panel lets mouse clicks through. Black areas behind the image cover the current and
   target window frames. Without a usable image or if the panel fails to appear, HyprMac moves
   the window directly via AX. It checks visibility at frame intervals until 75 ms after the
   scheduled start. If AppKit still reports the panel as occluded, the WindowServer can confirm
   the unobstructed area. No preview starts after the animation ends.
4. Behind the image, AX places the real window without additional interpolation. If necessary,
   HyprMac shrinks it before moving and enlarges it only at the destination. This prevents
   macOS from clipping the new size at the screen edge at the old location. New movement starts
   at the layer's visible position. A manual drag ends the preview.
5. Once the animation ends, HyprMac reveals each tile individually. AX and the WindowServer
   must confirm the target geometry to within one point. The paths of other preview windows on
   the panel must leave the tile clear. If confirmation is pending, HyprMac removes the preview
   no later than the first check 750 ms after the scheduled end.

If an app rejects placement, the preview ends immediately. Normal [minimum size
detection](Synchronization.md) continues. Floating windows, minimized windows, and inactive
workspaces receive no streams. When all three animation durations are zero, HyprMac tears down
the sources. When the native macOS Space or display arrangement changes, HyprMac discards
previews, panels, and sources before the next window inventory.

The [system test on three displays](ThreeDisplayTest.md#scstream-with-separate-test-windows)
checks six windows, the handoffs, and panel teardown.

## Two paths to the same layout target

**HyprBrowser 0.1** receives its geometry through Accessibility like other apps. A direct
handoff is planned for **HyprBrowser and the planned [HyprTerm](HyprTerm.md)**. HyprMac should send the
target, duration, curve, revision, and a shared monotonic start time over IPC. The apps compute
intermediate frames locally. A new operation continues movement from the current position. We
need separate measurements for terminal content and web pages to determine how smoothly they
resize.

Our own apps can use
[`NSWindow.orderOut`](https://developer.apple.com/documentation/appkit/nswindow/orderout%28_%3A%29)
to hide windows on inactive workspaces while keeping them open. The apps must be able to make
these windows accessible again even after a [disconnection](Persistence.md).

**Other apps' windows** receive position and size changes through Accessibility. For direct
animation, HyprMac calculates current geometry from elapsed time. If an app falls behind, the
latest intermediate target takes priority. The app skips queuing older frames.

## Window parking experiments

The initial release minimizes windows on inactive workspaces. The following experiments on
masking edges are independent of layout transitions.

For inactive windows belonging to other apps, we're exploring parking at the screen edge.
[AeroSpace](https://nikitabobko.github.io/AeroSpace/guide#emulation-of-virtual-workspaces)
documents visible slivers and limitations with certain display arrangements. Especially with
adjacent displays, transitions must avoid accidentally showing other apps' windows on a second
display.

In the [parking experiment with three displays](../../../Experiments/WindowAnimation/Parking.md), the
test window extended 432 × 99 points onto a neighboring display in one case, even though its
target lay outside that display. With one point of intended overlap, 1 × 32 points of the
window frame remained on the target display at each of the three free corners. Actual geometry
needs checking on all displays after the move.

In the [overlay experiment](../../../Experiments/WindowAnimation/ParkingOverlay.md), a mask over the
remaining 1 × 32 points was sufficient. After a background change, ScreenCaptureKit
reconstructed that region while excluding the parked window and overlay. All measured pixels at
the three tested corners then matched the unobstructed corner.

With a [running SCStream](../../../Experiments/WindowAnimation/ParkingStream.md), the mask tracked
moving stripes with an offset of up to one point in two measurement runs. Comparing obscured
pixels prevented continuous updates while idle. System-wide GPU load remained elevated.
Sustained use requires longer comparisons and tests with mouse input. In the [adaptive
experiment](../../../Experiments/WindowAnimation/AdaptiveParking.md), system-wide GPU load dropped
while idle. The first changed frame arrived after 86–210 ms, subsequent frames during
continuous operation after 11–36 ms. The adaptive mask therefore remains experimental for now.

## Limitations and alternatives

- Private APIs are candidates for specific tasks such as window identification and events. A
  [SkyLight comparison test](https://github.com/OmniNull/OmniWM/issues/870) reports successful
  calls on macOS 27.2 with no visible effect on other apps' windows. In our [SkyLight
  experiment](../../../Experiments/WindowAnimation/SkyLight.md) on macOS 26.6.2 with SIP enabled, a
  second process's window stayed visible in the same position across all nine variants. We
  therefore cannot rely on these calls for workspace switching.
- Animated images using
  [ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit) require Screen
  Recording access. In the [snapshot
  test](../../../Experiments/WindowAnimation/LiveTest.md#snapshot-test), all three images moved
  independently of how long the AX operations took. On-demand capture alone cost 119 to 176 ms.
  In the [SCStream test](../../../Experiments/WindowAnimation/LiveTest.md#scstream-test), three
  streams took about 390 ms initially to deliver the first frames. With [one frame interval for
  the panel](../../../Experiments/WindowAnimation/LiveTest.md#kürzerer-vorlauf), the scheduled lead
  time with running streams on the 60 Hz display was 19 to 38 ms. During [per-window
  handoff](../../../Experiments/WindowAnimation/LiveTest.md#übergabe-pro-fenster), a mask reveals
  finished, nonoverlapping windows individually. This let Teams and Grok Bot take over after
  about 1 ms during a short rearrangement, while vzctl still needed 124 ms. The measurement
  covers the reveal in the prototype. For interactive tiling, open questions include the
  resource cost of many running streams, input during movement, and the transition from a
  scaled still image to a freshly drawn window.
- For our own terminals, we intend to use Ghostty's [Metal
  renderer](https://ghostty.org/docs/features). The [embedding
  interface](https://github.com/ghostty-org/ghostty/blob/main/include/ghostty.h) under
  consideration is internal. Pinning the Ghostty version and using a narrow adapter should
  isolate changes. The integration effort still needs evaluation.

## Initial experiments

The [animation prototype](../../../Experiments/WindowAnimation/README.md) tests movement, resizing,
and reversal using AppKit and Accessibility. In the [live test with three
apps](../../../Experiments/WindowAnimation/LiveTest.md), synchronous AX calls on the main thread
blocked other windows. The experiment therefore limits operations in progress to one per window
and skips obsolete intermediate targets.

| Experiment | What to watch for |
| --- | --- |
| Move one window, then scale it | Measure position and size changes separately |
| Swap two windows, rearrange four | Slow apps, gaps, and timing differences |
| Reverse direction or intervene with the mouse during movement | No jump to the old target or playback of missed frames |
| Switch workspaces with our own and other apps' windows | Focus, visible slivers, and adjacent displays |
| Quit HyprMac with windows hidden | Windows remain accessible, terminal process keeps running |

Record the system version, display refresh rate, and apps involved for each experiment. Measure
Accessibility call duration, actual visible frame changes, input latency, and CPU load
separately. A fast API call alone tells us little about visual smoothness.
