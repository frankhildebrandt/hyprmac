# Window synchronization

[Overview](../../../README.md) · [Layout state](Workspaces.md) · [Animations](Animations.md)

HyprMac reconciles desired and observed state in response to events. A window being animated or
dragged with the mouse may deviate from its layout target.

| Information | Meaning | Source |
| --- | --- | --- |
| Desired state | Target geometry, visibility, and focus | Layout, rules, or explicit command |
| Observed state | Last observed geometry, visibility, and focus | macOS or the app that owns the window |
| Transition | Current operation with target and revision, or manual intervention | HyprMac |

The running app determines whether a window exists. A saved layout tree must never bring back a
closed window. A read error leaves the state unknown and doesn't count as a close event.

With an [SCStream preview](Animations.md#scstream-for-selected-apps), the real window may reach
its target before the visible image does. Only the real window's frame counts for `atTarget`
and minimum sizes. Resuming an interrupted transition uses the current position of the preview.
The preview belongs solely to the transition in progress.

## Decision sequence for each window

1. Once closure is confirmed, stop the current operation and remove the window from the active
   layout.
2. Suspend automatic corrections during manual manipulation. The mouse controls the window
   directly without extra animation.
3. Complete the operation when the window reaches its target. Allow a small rounding tolerance
   for geometry.
4. If the target is unchanged and an operation is in progress, skip sending a second change.
5. For a new target, increment the revision, discard obsolete intermediate targets, and
   continue moving from the current position.
6. After a timeout or contradictory feedback, read the observed state again. Limit retries and
   report any remaining discrepancy.

The comparison can be tested using data alone. Only executing the resulting actions requires
IPC or macOS. HyprMac processes responses from the same app in order. A stalled app must leave
other apps free to proceed.

## When two changes conflict

HyprMac sends revision 41 to move a window to the right. During the animation, the user drags
the window to the left. HyprMac discards the operation and lets the user control the movement.
A late IPC acknowledgment for 41 cannot overwrite the new position.

For other apps' windows, the standard [Accessibility
callback](https://developer.apple.com/documentation/applicationservices/axobservercallback)
carries no HyprMac operation revision. An event prompts a query for the current state. By
itself, it proves neither user intent nor successful execution of a particular operation.

When you grab a window, HyprMac records the window and its frame. If it misses the click, the
first drag event can establish the association. If both mouse events are missing, an AX move
notification can start the preview. The left mouse button must be down and the reported window
under the pointer must have actually moved. Simply holding the button leaves an animation
running. Dragging interrupts the operation.

For the preview, HyprMac reads the [WindowServer
geometry](https://developer.apple.com/documentation/coregraphics/cgwindowlistcopywindowinfo(_:_:))
specifically for the window being dragged. If unavailable, it uses AX. This captures no image
data. A reconciliation pass that started before release must never overwrite the new position.
The pointer determines the [drop target](Workspaces.md#direct-manipulation) only once the frame
has actually moved. Without a mouse event, the new window center serves as the target if the
previous frame had reached the last target and no operation was running. Simply resizing an
edge never triggers a swap. HyprMac then recalculates the affected neighbors and [saves the
arrangement](Persistence.md).

If an app temporarily rejects registration for individual AX events at startup with
`cannotComplete`, HyprMac retries registration up to three more times at 300 ms intervals.

## Discrepancies and full reconciliation

If an app temporarily fails to respond to the first frame read before a move, HyprMac retries
up to twice at 80 ms intervals. Canceling the operation ends the query. A frame available
immediately incurs no delay.

If a window misses its target after an animation, HyprMac reads the frame again after a short
pause. If the discrepancy persists, it makes at most two more attempts, allowing more time for
a response. The [layout](Workspaces.md#minimum-sizes) accounts for the affected dimensions only
after the app acknowledges two consecutive AX resizes and reports the same larger size twice. A
timeout or varying intermediate values are insufficient. The rounding tolerance is one point.

HyprMac accepts at most one limit per window per axis. It applies until the window closes,
tiling pauses, or you run `hyprmacctl desktop refresh`. If no arrangement satisfies the
constraints, `desktop status` reports the remaining discrepancy through `atTarget` and `error`.
The window stays in the layout.

HyprMac takes a fresh inventory at startup, after waking, when displays change, and after an
IPC interruption. After failed operations, check the affected window first and broaden
reconciliation if the inventory is uncertain. Regular polling is outside the initial plan.
