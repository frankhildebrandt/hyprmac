# Workspaces and layouts

[Overview](../../../README.md) · [Synchronization](Synchronization.md) ·
[Persistence](Persistence.md)

The [initial release](GettingStarted.md) minimizes windows on inactive workspaces. It also
retains empty workspaces. The following sections describe the intended design, including
dynamic and special workspaces.

## Desktops in Mission Control

HyprMac remembers the selected workspace for each display and macOS desktop. The same desktop
can have additional HyprMac workspaces. Their names remain globally unique. Switching in
Mission Control changes only the displays involved. When you return, the selected workspace
regains its layout, splits, focus, and floating state.

The display UUID and desktop UUID define the mapping. If you reorder desktops, workspaces stay
on the same desktops. With shared macOS Spaces, displays share a desktop UUID but keep separate
layouts. Full-screen Spaces are excluded from tiling.

- Mission Control handles native switching. HyprMac never initiates it. Windows on another
  native desktop stay in place. Switching neither minimizes nor restores them.
- HyprMac uses minimization when switching between HyprMac workspaces on the **same** desktop.
  The menu, commands, and rules cannot bring an inactive native desktop onto the current
  display. A new window whose rule targets a workspace bound to that desktop uses the current
  workspace. Its floating rule still applies.
- If you move a window in Mission Control, HyprMac picks up the new assignment on the next
  reconciliation pass. With multiple or unknown Space assignments, the app suspends tiling for
  that window. A previously tracked window retains its layout position for when it returns. If
  a deleted desktop is empty, its former workspace names become available on other desktops.

## Display rules

A [Lua rule](Lua.md#workspaces-and-displays) associates a globally unique workspace name with a
display. This also applies when focusing a workspace, moving a window, or applying app rules.
Dwindle calculates new splits based on the destination area. Existing splits, manual layout
selection, focus, and floating state move with the workspace.

HyprMac evaluates rules at startup, after a successful reload, and once a changed display or
desktop arrangement stabilizes. A rule for an existing workspace already on the right display
preserves its macOS desktop binding. A new workspace belongs to the currently active regular
desktop on the destination display.

- A visible workspace stays visible after moving. **Last Used** takes you to the previous workspace
  at the destination. The source returns to its last local workspace or gets an unused number
  if there is none.
- A background workspace moves in the background. HyprMac removes its entry from the previous
  local history.
- All rules in a reload use the same starting arrangement. Two workspaces can therefore swap
  displays simultaneously. If several visible workspaces arrive at one destination, the
  previously focused workspace takes priority. Otherwise, the order of workspace names in the
  menu decides.
- If a connected display is showing a full-screen Space, the move waits. Likewise, a workspace
  on an inactive desktop stays there until that desktop becomes active again. HyprMac leaves
  Mission Control unchanged.
- When a display disconnects, workspaces on its last visible desktop are eligible to move to
  the main display. The same applies if `portrait` has no unique match. Once the destination is
  available again, the same visibility and history rules apply.

## Fixed app positions

Use [`apps` in Lua](Lua.md#fixed-app-positions) to set the order for a workspace.
The first matching window for each bundle ID takes a vacant position. Both the source
and destination macOS desktops must be active. If the position is occupied or
unavailable, the usual window rules apply, including floating. Reloading leaves
known windows on their current workspaces.

When an app first gets a fixed position, HyprMac also checks preceding exceptions
for known windows. A previous match still counts. During the next scan, HyprMac
checks undecided cases before processing new windows. Later title changes leave
the decision intact. This lets a utility window stay on the same workspace
without taking the main window's position.

- **Dwindle** arranges occupied rows from top to bottom and windows in each row from
  left to right. Rows divide the height left after gaps according to `weights`. Columns in
  each row start at equal widths. If a fixed share is already below ten percent,
  you can shrink it further. [Minimum sizes](#minimum-sizes) still apply.
- **Additional windows** on this workspace share the area below the fixed rows. That
  area gets the average weight of the occupied rows. You can swap and split tiles there
  as usual. When all fixed positions are empty, this area fills the workspace.
- **Focus and resizing** preserve each window's position. You can move the dividers.
  Reloading keeps your adjustments when occupancy and weights stay the same. Swapping
  and dropping within this workspace cannot replace or split a fixed tile.
- **Moving a window away or floating it** frees its position. When a window closes,
  another matching window on this workspace can take its place. A hidden, manually
  minimized or temporarily suspended window frees its area until it returns, keeping
  its claim to the position. Dragging, `window.resize_step` and `layout.ratio`
  adjust visible dividers. When the window returns, it gets its previous share
  back. The other rows and columns retain their new proportions relative to each other.
- **Master** keeps its own ordering. Switching back to Dwindle restores fixed positions.

For restarts in the same macOS session, HyprMac remembers each listed window's bundle ID
on this workspace and whether an earlier window rule matched it. The configuration still
defines the positions. After a Mac restart, newly detected windows fill them again.

## Navigation on the current desktop

**Next** and **Previous** cycle through occupied HyprMac workspaces only on the active
display's current macOS desktop. This also applies when several displays share a desktop UUID.
The order follows the list of names in the menu. Numbers sort by value, as in `1`, `3`, `10`,
`dev2`, `dev10`. Navigation wraps around at either end. An empty starting workspace keeps its
position in that order.

A workspace counts if at least one tiled or floating window can become visible when you switch
to it. This includes windows minimized by HyprMac. Windows you minimized yourself, hidden apps,
and windows with uncertain desktop assignments don't count. If the last focused window is
unavailable, another available window at the destination receives focus.

**Last Used** switches between the two most recent workspaces for the same display and desktop pair.
Empty workspaces count here too. The [history](Persistence.md#mission-control-mapping) changes
only when the selected workspace changes. Focusing an already visible workspace on another
display leaves both histories untouched. With no suitable destination, the selection stays
unchanged.

Suppose `1` and `10` are occupied and `3` is empty. From `3`, **Next** takes you to `10`,
**Last Used** back to `3`, and **Previous** to `1`. Another **Previous** takes you to `10`.

## Switching and focus

- A switch affects only the associated display. If the destination workspace is visible on
  another display, focus moves there. Moving and swapping workspaces are separate actions.
- Each workspace remembers its last focused window. If that window still exists, it has
  priority for focus when you return.
- Empty dynamic workspaces disappear when you leave them. Workspaces marked as persistent
  remain even when empty.
- A named special workspace temporarily overlays the regular workspace. Hiding it returns focus
  to the previous window if still available.
- An agent can create a workspace in the background and interact with its own terminals or
  browsers there without switching the active workspace.

## One set of windows with multiple layout states

The workspace owns window assignments and the active layout. A layout remembers the arrangement
of participating windows. Floating windows retain their own geometry outside tiling. Window
rules can specify assignments and floating behavior.

| Layout | Stored state |
| --- | --- |
| Dwindle | Binary split tree with window IDs, axes, and split ratios |
| Master | Window order, position, number, and area share of master windows |

HyprMac creates layout state on first use **for each workspace and layout pair**. When you
switch layouts, HyprMac reconciles the destination state with the current set of windows.
Inactive layouts need no ongoing updates.

### Example layout switch

1. In Dwindle, A occupies 65% of the width on the left. B and C share the rest on the right.
2. The user switches to Master, closes B, and opens D.
3. Back in Dwindle, HyprMac removes B and collapses the redundant split. A and C keep their
   shared 65/35 split. The layout inserts D exactly once according to its insertion rule.

If the windows haven't changed, the previous arrangement returns in full. If the display size
changes, the layout computes rectangles from the current work area, ratios, and inner and outer
gaps.

### Minimum sizes

HyprMac accounts for [confirmed minimum
sizes](Synchronization.md#discrepancies-and-full-reconciliation) when computing visible
rectangles. Stored split ratios and ordering remain intact. Minimized and floating windows
reserve no space in the layout.

- **Dwindle** considers the minimum sizes of both subtrees. Along the split axis, the
  dimensions add up along with the gap. Across that axis, the larger dimension applies.
- **Master** adjusts column widths first. Only if the main window, the widest window in the
  stack, and the gap cannot fit side by side does the main window move above the stack. The
  stack reserves minimum heights for large windows and distributes the rest evenly. As soon as
  there's enough width, the two areas return to side-by-side placement.

On a display 1,440 points wide with eight-point gaps, two columns have 1,416 points available.
If the stack needs 800, the main window can take 616. If it needs at least 700 itself, the
layout splits from top to bottom.

## Direct manipulation

Without [fixed app positions](#fixed-app-positions), Dwindle splits the focused window's
area when a window opens. It chooses the axis automatically based on the aspect ratio.
You can change it manually. Swapping or reordering
within a workspace preserves the arrangement in the other layout.

On release, the pointer determines the target. In a gap, the nearest visible tile counts. The
outer quarter on each side is the edge zone. At corners, the proportionally closer edge wins.

- In the center, two windows swap places in the active layout.
- At an edge, Dwindle splits the target tile to the left, right, top, or bottom. Master inserts
  the window before the target for left or top drops and after it for right or bottom drops.
- On another display, the gap closes in the source workspace. The destination gains the window.
  For a center drop, Dwindle splits the target tile along its longer dimension and Master
  extends the stack.
- Floating windows retain their size and stay within the available work area. They occupy no
  space in the tiling grid.

During the gesture, HyprMac computes the [preview state](GettingStarted.md#tiling-preview) on a
copy of the layout. The preview uses the same target and divider decisions as the drop. HyprMac
saves only the state confirmed on release.

When you drag a window edge, Dwindle moves shared dividers. Master adjusts the main window's
share or the weights of adjacent stack rows. Outer edges stay fixed to the work area. The
[allowlist](GettingStarted.md#direct-resizing-without-screen-recording) determines which
neighbors resize during the drag.

## Templates

The [Lua configuration](Lua.md) specifies the display, initial layout and optional fixed
app positions. Templates
with a working directory and automatically opened apps are a design for later. Only explicitly
creating a workspace from a template should run startup commands. Reloading, switching, or
restoring should preserve the existing arrangement.
