# Animations on macOS

[Overview](../../../README.md) · [Window synchronization](Synchronization.md) · [IPC](Control.md)

[HyprMac](GettingStarted.md) moves windows through Accessibility (AX). For individual apps, an
SCStream preview can show the movement while AX places the real window at its destination.
[System Integrity Protection (SIP)](GettingStarted.md#system-protection-and-permissions) stays
fully enabled. Every movement can be interrupted. Its speed also depends on the target app.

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

The 300 ms for layout changes come from the [comparison with
250 ms](../../../Experiments/WindowAnimation/LiveTest.md#vergleich-von-250-und-300-ms), where
one of three apps lagged behind the end of the animation. HyprMac corrects for newly detected
minimum sizes without another animation. Determining the limits for the first time still
[takes extra time](ThreeDisplayTest.md#time-to-a-stable-layout).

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

## Movement through Accessibility

For direct animation, HyprMac calculates the current geometry from elapsed time. If an app
falls behind, the latest intermediate target takes priority. Each window has at most one
operation in progress, so a slow app [never blocks the
others](../../../Experiments/WindowAnimation/LiveTest.md#beobachtung-auf-monitor-3).

## Why HyprMac works this way

- **Minimizing instead of parking.** Windows parked at the screen edge leave [visible
  slivers](../../../Experiments/WindowAnimation/Parking.md), even on neighboring displays.
  [AeroSpace](https://nikitabobko.github.io/AeroSpace/guide#emulation-of-virtual-workspaces)
  documents the same. A [mask](../../../Experiments/WindowAnimation/ParkingOverlay.md) can cover
  them but puts a [constant load on the GPU](../../../Experiments/WindowAnimation/ParkingStream.md).
  The [adaptive mask](../../../Experiments/WindowAnimation/AdaptiveParking.md) saves load while
  idle but shows the first changed frame only after 86 to 210 ms. It remains an experiment.
- **No private calls for moving windows.** In the [SkyLight
  experiment](../../../Experiments/WindowAnimation/SkyLight.md) with SIP enabled, another app's
  window stayed visible in the same position across all nine variants. [Another
  test](https://github.com/OmniNull/OmniWM/issues/870) reached the same result.
- **Running streams instead of single captures.** Capturing on demand took [119 to
  176 ms](../../../Experiments/WindowAnimation/LiveTest.md#snapshot-test). Running streams
  deliver the image at once. The cost of many streams at the same time is not measured yet.
- **Revealing each tile individually.** A finished window [does not wait for a slow
  one](../../../Experiments/WindowAnimation/LiveTest.md#übergabe-pro-fenster) once no other
  window moves across its area.

## Planned

HyprBrowser and HyprTerm should draw their own movement and hide windows on inactive
workspaces instead of minimizing them. HyprMac will pass them the target, duration, curve,
and a shared start time over IPC. Today, HyprMac moves them through Accessibility like all
other apps.
