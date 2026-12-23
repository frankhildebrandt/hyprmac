# HyprAvatar

HyprAvatar is a stage for a 3D figure that is built to speak. **Axo**, an
axolotl in a hoodie, stands in a seamless room. Control the light, spotlights,
backdrop, gestures, position and camera through MCP, the CLI, Lua or the app
menu. Voice, add-ons, presentations and films follow in
[separate steps](#still-to-come).

The app runs on Apple Silicon with macOS 26 or later and needs no other app.
When [HyprMac](GettingStarted.md) is active and tiles the window, the title
bar disappears and the stage fills the whole tile.

## Build and launch

HyprAvatar isn't part of the shared DMG yet. To build it yourself, you need
Xcode with the macOS 26 SDK, Node.js 24 or later, XcodeGen and, for the Lua
file, LuaJIT at `/opt/homebrew/opt/luajit/bin/luajit`.

```sh
brew install node xcodegen luajit
bash scripts/build.sh HyprAvatar
open .build/xcode/Build/Products/Release/HyprAvatar.app
.build/release/hyprmacctl avatar status
```

Only the build needs Node.js. The finished app contains the bundled stage.
Unpack `.build/HyprAvatar-arm64.zip` and move `HyprAvatar.app` to
**Applications**. The archive also contains `hyprmacctl`, the German guide and
`avatar.lua`.

## Control through CLI and MCP

The app must be running. MCP tools use the command name with underscores, so
`avatar.scene.set` becomes `avatar_scene_set`. Read `avatar.status` first.

| Action | Effect |
| --- | --- |
| `avatar.status` | Read the scene, figure, camera, available lights, tiling state and errors. |
| `avatar.scene.set <scene>` | Change light, backdrop and spotlights in one step. |
| `avatar.scene.reset` | Return to the light, camera and position used at launch. |
| `avatar.light <light>` | Choose a named light. It replaces the previous light completely. |
| `avatar.gesture <gesture>` | Play a gesture once: `wave`, `nod`, `shake`, `present`, `think`, `cheer` or `bow`. |
| `avatar.move <x> <z>` | Walk to a mark. |
| `avatar.turn <yaw>` | Turn the figure in degrees. `0` faces the audience, `90` faces right. |
| `avatar.camera <shot>` | Choose a framing: `full`, `half`, `close`, `wide` or `side`. |
| `avatar.activate` | Open the stage window and bring it to the front. |
| `avatar.reload` | Reload the Lua file. |
| `avatar.quit` | Quit HyprAvatar. |

`accepted` confirms that the stage has taken over the new state. A movement
continues after that. `stage` in the status is `loading`, `ready` or `failed`,
and `stageError` gives the reason.

### Change the scene

`avatar.scene.set` takes a JSON object. Only the values you pass change. If one
of them is invalid, nothing changes.

```sh
hyprmacctl avatar scene set '{
  "backdrop": "#142f4d", "ambient": 0.4,
  "spots": [{ "id": "key", "x": -2, "z": 2.4, "color": "#ffe2bd", "beam": 0.4 }]
}'
```

| Field | Meaning |
| --- | --- |
| `ambient` | Ambient light from `0` to `1.5`. |
| `backdrop` | Color of the wall and floor, such as `#142f4d`. The holo wall briefly builds a grid when it changes. |
| `spots` | Up to three spotlights. A known `id` changes the existing one, a new `id` adds one. |
| `removeSpots` | IDs of spotlights to switch off. |
| `duration` | Length of the transition from `0` to `5` seconds. The default is 1, or 2.4 seconds for a new color. |

A spotlight has a position `x`, `y`, `z`, a target `targetX`, `targetY`,
`targetZ`, a `color`, a brightness `intensity` (`0` to `1`), a cone `angle`
(`12` to `80` degrees) and a visible `beam` (`0` to `1`). Positions are in
metres from the centre of the stage: `x` to the right, `y` up and `z` towards
the audience.

## Lua configuration

The app's own file is `~/.config/hypravatar/config.lua`. Copy the
[template](../../../Examples/avatar.lua) there. Changes apply when you save.
If the file contains an error, the last valid configuration stays active and
`avatar.status` gives the reason in `configError`.

```lua
option("light", "showroom")
option("camera", "half")

light("showroom", {
  ambient = 0.45,
  backdrop = "#142f4d",
  spots = { { id = "key", x = -1.9, z = 2.3, color = "#91d7ff" } },
})

bind("cmd+g", "avatar.gesture", "wave")
bind({ global = "ctrl+alt+cmd+p" }, "avatar.gesture", "present")
```

`light` defines your own light with the same fields as `avatar.scene.set`, or
replaces a built-in one: `day`, `studio`, `evening`, `stage` and `night`. It
appears in the menu and the status, and `avatar.light` can select it. While it
is on stage, every saved change shows immediately.

A plain `bind` works only in the active stage window. With `{ global = … }` the
shortcut works in every app while HyprAvatar is running. Without `bind`, all
keys stay free.

With HyprMac you can also [bind the same commands](Lua.md#hypravatar) in
`~/.config/hyprmac/config.lua`. There, `avatar.activate` launches the app if it
isn't running yet. Assign each global shortcut in only one of the two files.

## Structure

The Swift part owns the entire state. `HyprAvatarControl` contains the
commands, the scene with its limits and the MCP schema generated from them.
`HyprAvatarApp` manages the configuration, socket and window. After each
change, the stage receives the complete state and only draws it.

The stage in `AvatarStage/` uses [Three.js](https://threejs.org) in WebKit. It
loads from the app bundle through its own URL scheme and has no access to the
network or to files. Each picture follows from the state and the clock alone,
so the same code can later produce a film frame by frame.

```sh
bash scripts/check-avatar-stage.sh
```

This command tests the stage, bundles it and lets WebKit render a picture
without a window. `swift test` covers the scene, configuration and socket.
Neither opens a window.

## Still to come

- Rooms, figures, props and functions as add-ons
- Photos on the holo wall and the presentation display
- Speech from cloud models with lip sync
- Film export
- Updates and inclusion in the shared DMG
