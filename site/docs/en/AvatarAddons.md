# Build add-ons for HyprAvatar

This guide is written for **AI agents**. It explains how to create and install a
prop with functions of its own, a figure, a room or a design for slides for the
[HyprAvatar](HyprAvatar.md) stage. The code on this page is identical to the
[examples in the repository](../../../Examples/avatar-addons) and runs in the
real loader whenever the stage is tested.

## At a glance

An add-on is a folder with `addon.json` and a JavaScript module. Only a design
needs no code. An add-on is exactly one of four things:

| `kind` | Result | Use |
| --- | --- | --- |
| `prop` | A prop with its own functions, also several times on the stage | `avatar_prop_set`, `avatar_prop_call` |
| `avatar` | A figure that takes over all gestures and walks, also with its own functions | `avatar_use`, `avatar_addon_call` |
| `room` | Scenery with its own light, also with its own functions | `avatar_use`, `avatar_addon_call` |
| `design` | A [company design](#a-company-design) for all cards: colours, logo and font | `design` in `avatar_deck_open`, `avatar_use` |

The module exports a function and returns `{ root, update }`. `root` is a
Three.js object, `update` draws the state at a given time. The app owns the
state. It checks every call against `addon.json` and passes only valid values to
the module.

## Workflow

1. Read `avatar_status`. HyprAvatar must be running and `stage` must be `ready`.
2. Create a folder with `addon.json` and `main.js`.
3. Install it with `avatar_addon_install` and its absolute path. The user
   confirms a new add-on on the Mac. Ask them to do so and wait as long as
   `avatar_status` names the ID in `pendingAddons`. You may install more in the
   meantime, the next question covers them together. A new version of an installed
   ID applies at once. If the installation fails after the user has agreed, a notice
   on the stage tells the reason.
4. Check with `avatar_prop_list` how the prop is introduced to another model.
   Figures and rooms are in `avatar_addon_list`.
5. Place the prop with `avatar_prop_set`, or show the figure or room with
   `avatar_use`. Then call its functions.
6. Read `addonErrors` in `avatar_status`. It gives the reason if the module does
   not load or fails while drawing.
7. Look at the result with `avatar_picture`. It saves a PNG and returns the path
   in `file`. Improve the folder and install it again.

```sh
hyprmacctl avatar addon install "$PWD/lucky-wheel"
hyprmacctl avatar prop list
hyprmacctl avatar prop set '{ "id": "lucky-wheel", "x": 1.2, "z": -0.3, "yaw": -14 }'
hyprmacctl avatar prop call lucky-wheel fill '{"entries":"Pizza\nSushi\nBurger\nSalat\nPasta"}'
hyprmacctl avatar prop call lucky-wheel draw '{}'
sleep 4
hyprmacctl avatar status
hyprmacctl avatar picture
```

## Fill the lucky wheel and draw a winner

Each instance of `lucky-wheel` starts with fields 1 to 8, clockwise from the top.
`avatar_prop_list` describes its functions. Over MCP, `prop` in `avatar_prop_set`
and `values` in `avatar_prop_call` are JSON objects. Send these calls in order.

```json
{
  "name": "avatar_prop_call",
  "arguments": {
    "prop": "lucky-wheel", "function": "fill",
    "values": { "entries": "Pizza\nSushi\nBurger\nSalat\nPasta" }
  }
}
```

```json
{
  "name": "avatar_prop_call",
  "arguments": { "prop": "lucky-wheel", "function": "draw", "values": {} }
}
```

- `fill` replaces all fields on this wheel and puts field 1 at the top without
  spinning. Always send `entries` as **one string with 2 to 12 lines**, one short
  text or emoji per line. Write line breaks as `\n` in JSON. The entire string
  may contain up to 500 UTF-8 bytes before trimming. Each entry can have up to
  12 characters after trimming leading and trailing spaces. A combined emoji
  counts as one character. Blank lines, including a final empty line, are invalid.
- `draw` with `{}` asks HyprAvatar to draw once. Each field has the same chance
  of winning, even if some entries have the same text. CLI and MCP return the
  result immediately, for example `{"accepted":true,"field":3,"text":"Burger"}`.
  Fields start at 1. The module receives the resolved `spin`. Taking a still,
  making a film or restoring the scene never draws another winner.
- Use `spin` with `{"field":3,"turns":2}` to choose field 3 and two full turns.
  `turns` accepts 0 to 10. `draw` always uses the default of 5. A spin takes
  **four seconds**, even with `turns: 0`. Wait until it ends before calling
  `fill`, `spin` or `draw` again. `light` with `{"on":true}` works at any time.
  A busy wheel, invalid entries or a target outside the current field count
  produce an error and leave the wheel unchanged.

### On slides and in films

Place the wheel before the talk or on an earlier slide. The stage shows the
final position when the wheel first appears. Use `spin` with a fixed target in
`commands`. Set both `field` and `turns` explicitly for a reproducible spin.
`draw` is a live call. A live choice persists after the talk if the entries
match. If a slide uses different entries, the original wheel returns with its
previous target. A wheel first placed by the talk disappears when it closes.

A slide may call `fill` followed by `spin`. All commands on one slide start at
the same time. Allow at least four seconds after a spin before the next change.
Rehearsal, skipped slides and films account for each step and the duration of
speech. Manual page turns use actual elapsed time. The destination slide shows
the final position of any skipped spin. [`problems`](AvatarTalks.md#your-own-slides)
gives the slide number and reason for each conflict.

## A prop with functions

`addon.json` describes the prop for the app and for other models:

```json
{
  "format": 1,
  "id": "lucky-wheel",
  "name": "Lucky wheel",
  "kind": "prop",
  "behavior": "wheel",
  "main": "main.js",
  "prompt": "Lucky wheel for raffles and decisions. Starts with 1 to 8 clockwise from the top. Use fill with one string, e.g. {\"entries\":\"Pizza\\nSushi\"}, then draw {} for a fair choice or spin {\"field\":2} to choose the target yourself. Each wheel has its own entries. Wait 4 seconds after a spin or draw before changing it.",
  "functions": {
    "fill": {
      "description": "Replace all fields and put the first entry at the top",
      "parameters": {
        "entries": {
          "type": "string", "default": "1\n2\n3\n4\n5\n6\n7\n8",
          "description": "2 to 12 lines, one short text or emoji per line. No blank lines. Up to 12 characters per entry and 500 UTF-8 bytes in total."
        }
      }
    },
    "draw": {
      "description": "Call with {} for one uniform random choice by HyprAvatar. Returns field (1-based) and text immediately. For slides use spin instead."
    },
    "spin": {
      "description": "Spin to a chosen field, from 1 to the current number of entries. Use draw for a random choice.",
      "parameters": {
        "field": { "type": "integer", "minimum": 1, "maximum": 12, "default": 1 },
        "turns": { "type": "integer", "minimum": 0, "maximum": 10, "default": 5 }
      }
    },
    "light": {
      "description": "Switch the lamps on the rim on or off",
      "parameters": { "on": { "type": "boolean", "default": false } }
    }
  }
}
```

| Field | Meaning |
| --- | --- |
| `format` | Always `1`. |
| `id` | Lowercase letters, digits and `-`, up to 48 characters. Stays the same in new versions. `axo`, `construct`, `hologram`, `live` and `open-points` belong to HyprAvatar. |
| `name` | A name for people, up to 60 characters. |
| `kind` | `prop`, `avatar`, `room` or `design`. |
| `behavior` | Optional. `wheel` enables the rules of the lucky wheel for a prop. |
| `main` | Path of the module in the folder, `.js` or `.mjs`. |
| `prompt` | A short prompt of up to 400 characters: what is it, what can it do and when does it fit? |
| `functions` | Up to 32 functions, allowed for every kind with code. |
| `scene` | Only for `room`: the light in which the room appears. |
| `space` | Only for `room`: the [free space](#small-rooms) between walls and furniture. |
| `gestures`, `moods` | Only for `avatar`: the shared gestures and moods that suit the figure, such as `["nod", "wave"]`. Without them, all do. |
| `design` | Only for `design`, then without `main` and `functions`: the [look of the cards](#a-company-design). |

Write `prompt` for a model that has never seen the prop. From this text, the
functions and their values alone, it decides whether and how to use the prop.
Also mention what the model has to decide itself.

Every function needs a `description`. Its `parameters` use a small part of JSON
Schema:

| `type` | Further fields |
| --- | --- |
| `number`, `integer` | `minimum`, `maximum` |
| `boolean` | none |
| `string` | `enum`, otherwise text of up to 500 bytes |

`default` is required. It is the value before the first call and therefore the
look of the prop when it is placed. A `description` per parameter is optional.
If a call omits a value, the last one stays. Names start with a lowercase letter
and contain letters, digits or `_`.

With `"behavior": "wheel"` HyprAvatar validates the fields and draws the winner.
This requires `kind: "prop"`, `draw` with no parameters, `fill` with a single
free-form string `entries` and `spin` with an `integer` parameter `field` from
1 to 12, default 1. The default entries must already be valid and trimmed, with
`\n` as the separator. Every `fill` call needs the full list. Without `behavior`,
functions with the same names keep their original meaning.

### Buttons in the menu and the console

Whatever is on the stage brings its functions into the menu and the
[director’s console](HyprAvatar.md#directors-console). The parameters decide how they look:

| Parameters | Shown as |
| --- | --- |
| Exactly one `enum`, otherwise only numbers | One button for each value. The numbers keep their last value. |
| Only one `boolean` | A switch. |
| None | A button. |
| Anything else | A form, only in the console under **Fine Adjustment**. |

For a figure, the values of an `enum` named `gesture` appear among the gestures and those of
`mood` among the moods, both ahead of the shared ones. An own gesture replaces the shared one
of the same name. If a shared one does not suit the figure, leave it out of `gestures` or
`moods`. The two lists only arrange the choice and also appear in `avatar.addon.list`.
`avatar.gesture` and `avatar.mood` still accept every name.

### The module

`main.js` builds the prop once and only draws after that:

```js
const capacity = 12, radius = .55, height = .95, orbit = .33
const navy = '#26375f'
const colors = ['#ff6f61', '#f6d365', '#62c5c6', navy]

/** When the palette would wrap to the first colour at the seam, skip it. */
const color = (i, count) => i === count - 1 && i % colors.length === 0 ? '#b7a3ff' : colors[i % colors.length]

/** Each field reads one row of the same texture. */
function lettering(THREE) {
  const canvas = document.createElement('canvas'), row = 160
  canvas.width = 2 * row
  canvas.height = capacity * row
  const pen = canvas.getContext('2d')
  const map = new THREE.CanvasTexture(canvas)
  map.colorSpace = THREE.SRGBColorSpace
  const ink = new THREE.MeshBasicMaterial({ map, transparent: true, toneMapped: false })

  function line(i) {
    const plane = new THREE.PlaneGeometry(1, .5)
    const uv = plane.attributes.uv
    for (let j = 0; j < uv.count; j++) uv.setY(j, 1 - (i + 1 - uv.getY(j)) / capacity)
    return plane
  }

  function write(entries) {
    pen.clearRect(0, 0, canvas.width, canvas.height)
    pen.textAlign = 'center'
    pen.textBaseline = 'middle'
    entries.forEach((text, i) => {
      pen.fillStyle = color(i, entries.length) === navy ? '#ffffff' : '#101b33'
      pen.font = 'bold 120px system-ui'
      const width = canvas.width - 20, measured = pen.measureText(text).width
      if (measured > width) pen.font = 'bold ' + Math.floor(120 * width / measured) + 'px system-ui'
      pen.fillText(text, row, (i + .5) * row, width)
    })
    map.needsUpdate = true
  }
  return { ink, line, write }
}

export default function luckyWheel({ THREE, shape, ease }) {
  const root = new THREE.Group()
  const wood = new THREE.MeshStandardMaterial({ color: '#8a5a3c', roughness: .7 })
  const metal = new THREE.MeshStandardMaterial({ color: '#d9dee6', roughness: .3, metalness: .8 })
  const glass = new THREE.MeshStandardMaterial({ color: '#fff4d6', emissive: '#ffb347' })

  shape.part(root, 'Post', new THREE.CylinderGeometry(.035, .05, height, 24), wood, [0, height / 2, -.08])
  shape.part(root, 'Foot', new THREE.CylinderGeometry(.24, .27, .05, 48), wood, [0, .025, -.08])
  const pointer = shape.part(root, 'Pointer', new THREE.ConeGeometry(.055, .18, 4).rotateX(Math.PI),
    new THREE.MeshBasicMaterial({ color: '#101b33' }), [0, height + radius - .01, .09])
  shape.part(pointer, 'Arrow', new THREE.ConeGeometry(.038, .13, 4).rotateX(Math.PI),
    new THREE.MeshBasicMaterial({ color: '#ffdc6b' }), [0, .009, .025])

  // The wheel turns around z. Its front faces the audience.
  const wheel = shape.joint(root, 'Wheel', [0, height, 0])
  const letters = lettering(THREE)
  const fields = []
  let wedge = new THREE.CylinderGeometry(radius, radius, .05, 48).rotateX(Math.PI / 2)
  for (let i = 0; i < capacity; i++) {
    const face = new THREE.MeshBasicMaterial({ toneMapped: false })
    const field = shape.joint(wheel, 'Field ' + (i + 1))
    const sector = shape.part(field, 'Wedge', wedge, face)
    const label = shape.part(field, 'Text', letters.line(i), letters.ink, [0, orbit, .028])
    fields.push({ field, sector, label })
    shape.oval(field, 'Lamp', glass, [0, radius - .045, .03], [.018, .018, .014], 16)
  }
  shape.part(wheel, 'Rim', new THREE.TorusGeometry(radius, .022, 16, 96), metal, [0, 0, .02])
  shape.oval(wheel, 'Hub', metal, [0, 0, .03], [.06, .06, .035])

  let count, step, printed
  function resize(size) {
    count = size
    step = 2 * Math.PI / count
    wedge.dispose()
    wedge = new THREE.CylinderGeometry(radius, radius, .05, 48, 1, false, -step / 2, step)
    wedge.rotateX(Math.PI / 2).rotateZ(Math.PI)
    const width = Math.min(.32, 1.75 * orbit * Math.sin(step / 2))
    fields.forEach(({ field, sector, label }, i) => {
      field.visible = i < count
      field.rotation.z = -i * step
      label.scale.setScalar(width)
      sector.geometry = wedge
      sector.material.color.set(color(i, count))
    })
  }

  function update({ fill, spin, light }) {
    if (printed !== fill.values.entries) {
      printed = fill.values.entries
      const entries = printed.split('\n')
      if (count !== entries.length) resize(entries.length)
      letters.write(entries)
    }
    const { values, previous, since } = spin
    const eased = 1 - (1 - Math.min(since / 4, 1)) ** 3
    const travel = values.field - previous.field + values.turns * count
    wheel.rotation.z = (previous.field - 1 + travel * eased) * step
    for (const { field, label } of fields) label.rotation.z = -wheel.rotation.z - field.rotation.z
    glass.emissiveIntensity = 3 * ease(light, 'on', .4)
  }
  return { root, update }
}
```

### Draw calls

`update` receives the last call of every function and the time of the stage in
seconds:

```js
function update({ light }, time) {
  light.values.on      // the value of the last call, or the default before the first one
  light.previous.on    // the value before that call
  light.since          // seconds since the call, Infinity before the first one
  ease(light, 'on', .4) // from previous to values within 0.4 seconds
}
```

Derive every movement from these values and `time` alone. The same time must
always give the same picture, because films are rendered frame by frame.
Therefore:

- Do not use `Math.random()`, `Date`, `setTimeout` or `requestAnimationFrame`.
  The module draws the chosen target. For the lucky wheel the caller chooses it
  with `spin` or HyprAvatar picks it with `draw`.
- Do not count from frame to frame. Calculate the position from `since`.
- Treat `since === Infinity` as a finished movement. `ease` and
  `Math.min(since / 4, 1)` do so by themselves.
- After a reload the last call counts as finished. Draw its final state then.
- A call with the same values plays the movement again.

## What the module receives

| Name | Content |
| --- | --- |
| `THREE` | Three.js 0.183. Do not import it yourself. |
| `ease(call, name, seconds)` | A smooth change from `previous` to `values`, also for `boolean`. |
| `load.model(file)` | Load a GLB file. Returns `scene` and `animations`. |
| `load.texture(file)` | Load PNG, JPEG or WebP as a colour texture. |
| `load.json(file)` | Read data from the folder of the add-on. |
| `pause()` | With `await`, let the stage draw a picture before long work goes on. |
| `shape.part(parent, name, geometry, material, [x, y, z])` | Add a body with shadows. |
| `shape.joint(parent, name, [x, y, z])` | Add an empty joint to rotate. |
| `shape.oval(parent, name, material, center, size)` | Add an ellipsoid with three half axes. |
| `shape.turned(profile, depth)` | A turned body from `[height, radius]`, top to bottom. |
| `shape.taper(points, radius)` | A tube along points, `radius(t)` for `t` from 0 to 1. |

File paths are relative to the module. Load your own modules with
`import … from './part.js'`. The function may be `async`:

```js
export default async function statue({ load }) {
  const { scene, animations } = await load.model('statue.glb')
  return { root: scene }
}
```

Play animations from a GLB file with a `THREE.AnimationMixer` and
`mixer.setTime(time)`. Compressed meshes (Draco, Meshopt) and KTX2 textures are
not supported.

## Dimensions and shadows

- Units are metres. `x` points right, `y` up and `z` towards the audience.
- The origin of `root` is on the floor and its front faces `+z`. The stage sets
  position, rotation and size on a group around `root`.
- Axo is 1.5 metres tall and starts in the middle. Without `x` and
  `z`, a prop finds a free spot beside the figure.
- Build a prop in its real size. The camera measures it after loading and
  includes it in the picture.
- `castShadow = true` gives soft floor shadows up to about two metres around the
  figure. `shape.part`, `shape.oval` and `load.model` set it for opaque bodies.
- Use `MeshStandardMaterial` or `MeshPhysicalMaterial`. Lights and cameras do
  not belong in an add-on. Use `avatar_scene_set` for light.

## A figure

A figure receives `pose`, `step` and `calls` for every frame. All gestures, looks
and walks arrive fully blended. You transfer them to your joints or bones.
`calls` contains the calls of its own functions in the same form as for a
[prop](#draw-calls).

```json
{
  "format": 1,
  "id": "tin-robot",
  "name": "Tin robot",
  "kind": "avatar",
  "main": "main.js",
  "prompt": "A small tin robot with glowing eyes, as a calm and technical presenter. Its lights can glow brighter or go out.",
  "functions": {
    "glow": {
      "description": "Change the brightness of the eyes, the mouth and the chest lamp",
      "parameters": {
        "level": { "type": "number", "minimum": 0, "maximum": 1, "default": 0.6, "description": "0 is off" }
      }
    }
  }
}
```

```js
export default function tinRobot({ THREE, shape, ease }) {
  const { joint, oval, part } = shape
  const rad = THREE.MathUtils.degToRad
  const tin = new THREE.MeshStandardMaterial({ color: '#b9c6cf', roughness: .34, metalness: .7 })
  const dark = new THREE.MeshStandardMaterial({ color: '#2b3440', roughness: .5, metalness: .4 })
  const glow = new THREE.MeshStandardMaterial({ color: '#0a2a30', emissive: '#5df2ff' })
  const rod = (length, radius) => new THREE.CapsuleGeometry(radius, length, 8, 24).translate(0, -length / 2, 0)

  const root = new THREE.Group()
  const hips = joint(root, 'Hips', [0, .5, 0])
  oval(hips, 'Pelvis', dark, [0, 0, 0], [.15, .07, .11])
  const spine = joint(hips, 'Spine', [0, .05, 0])
  part(spine, 'Body', shape.turned([[.42, .06], [.4, .17], [.3, .2], [.1, .17], [0, .1]], .8), tin)
  oval(spine, 'Lamp', glow, [0, .27, .158], [.035, .035, .012])
  const head = joint(spine, 'Head', [0, .44, 0])
  part(head, 'Neck', rod(.05, .05), dark, [0, .04, 0])
  part(head, 'Skull', new THREE.CapsuleGeometry(.13, .16, 12, 40).rotateZ(Math.PI / 2), tin, [0, .16, 0])
  part(head, 'Visor', new THREE.CapsuleGeometry(.085, .15, 12, 40).rotateZ(Math.PI / 2), dark, [0, .16, .058])
  const eyes = [-1, 1].map(side => oval(head, 'Eye', glow, [side * .075, .175, .14], [.026, .034, .012]))
  const mouth = oval(head, 'Mouth', glow, [0, .115, .14], [.05, .006, .008])

  /** side is -1 for the right and 1 for the left half of the figure. */
  function arm(side) {
    const shoulder = joint(spine, 'Shoulder', [side * .215, .33, 0])
    shoulder.rotation.order = 'XZY'
    part(shoulder, 'Upper arm', rod(.19, .04), tin)
    const elbow = joint(shoulder, 'Elbow', [0, -.2, 0])
    part(elbow, 'Forearm', rod(.15, .045), tin)
    oval(elbow, 'Hand', dark, [0, -.22, 0], [.045, .055, .035])
    return ([forward, outward, twist, bend]) => {
      shoulder.rotation.set(-rad(forward), side * rad(twist), side * rad(outward))
      elbow.rotation.x = -rad(bend)
    }
  }

  function leg(side) {
    const hip = joint(hips, 'Hip', [side * .085, 0, 0])
    part(hip, 'Leg', rod(.38, .05), tin)
    oval(hip, 'Shoe', dark, [0, -.45, .03], [.07, .05, .11])
    return ({ phase, stride }) => { hip.rotation.x = side * rad(22) * stride * Math.sin(phase) }
  }
  const [right, left] = [arm(-1), arm(1)], legs = [leg(-1), leg(1)]

  /** What the robot does while nobody needs it. It draws both acts itself. */
  const pastime = {
    wait: [150, 300],
    ways: [
      [{ act: 'scan', seconds: [8, 14] }, { at: [0, 0], act: 'recharge', seconds: [40, 70] }],
      [{ act: 'scan', seconds: [8, 14] }, { act: 'scan', seconds: [8, 14] }],
    ],
    greetings: ['nod'],
  }
  const idle = { time: 0, amount: 0 }
  const during = (act, name) => act?.name === name ? act : idle

  function update({ pose, step, calls }) {
    const [x, y, z] = pose.hips, [open, width] = pose.mouth, [closed] = pose.lids
    const scan = during(step.act, 'scan'), recharge = during(step.act, 'recharge')
    const level = ease(calls.glow, 'level', .6), pulse = .12 + .1 * Math.sin(2 * recharge.time)
    glow.emissiveIntensity = 3.4 * THREE.MathUtils.lerp(level, pulse, recharge.amount)
    hips.position.set(x, .5 + y, z)
    spine.rotation.set(...pose.spine.map(rad))
    head.rotation.set(...pose.head.map(rad))
    head.rotation.x += rad(24) * recharge.amount
    head.rotation.y += rad(60) * scan.amount * Math.sin(1.1 * scan.time)
    right(pose.armR)
    left(pose.armL)
    for (const move of legs) move(step)
    for (const eye of eyes) eye.scale.y = .034 * Math.max(.1, 1 - closed)
    mouth.scale.set(.05 * width, .006 + .03 * open, .008)
  }
  return { root, update, pastime, height: 1.32 }
}
```

Functions of its own suit everything that the shared gestures cannot do: special
gestures, postures, headgear or mechanics. Blend them with `pose` in the module.
Combine similar gestures in one function with an `enum` to keep the list short.
The functions are available while the figure is on the stage:

```sh
hyprmacctl avatar use tin-robot
hyprmacctl avatar addon call tin-robot glow '{ "level": 0.2 }'
```

Angles are in degrees and offsets in metres. `R` is the right hand of the
figure, which lies at negative `x`.

| Channel | Values |
| --- | --- |
| `hips` | Offset `x`, `y`, `z`. With a negative `y` and a small `x`, the feet stay on the floor and the legs give way. |
| `spine`, `head` | Rotation around `x`, `y`, `z` |
| `armL`, `armR` | forward, outward, twist, elbow |
| `handL`, `handR` | curl the fingers, spread, bend the wrist, twist |
| `mouth` | opening from 0, width around 1, smile from -1 to 1 |
| `visemes` | while speaking, weights from 0 to 1 for each mouth shape, otherwise empty. The microphone only brings `aa`, `E`, `I`, `O`, `U` and `SS`. Names: `aa`, `E`, `I`, `O`, `U`, `AE`, `OE`, `UE`, `PP`, `FF`, `TH`, `DD`, `kk`, `CH`, `SS`, `nn`, `RR` |
| `lids` | closed from 0 to 1, tilt in degrees |
| `gills`, `tail` | expression of Axo: lift and flare, sway and lift |

`step` contains `phase` (angle of the step in radians) and `stride` (0 when
standing, 1 when walking). The stage moves and turns the figure itself, for example
towards its display, so do not move or turn `root`. `height` is the size in metres. The camera framings follow it. The
default is 1.5.

### Pastime

A figure brings along what it does after a long time without work. Return `pastime` next to
`root` for that. Without it the figure stays at its place.

```js
const pastime = {
  wait: [120, 240],
  ways: [
    [{}, { act: 'think' }, { act: 'sit', seconds: [60, 120] }],
    [{ at: [.6, -.4], act: 'scan', seconds: [8, 14] }],
    [{ at: [0, 0], act: 'recharge', seconds: [40, 70] }],
  ],
  greetings: ['wave', 'nod'],
}
return { root, update, pastime }
```

| Field | Content |
| --- | --- |
| `wait` | It waits this many seconds before every way, at least and at most. 120 to 240 by default. |
| `ways` | Its ways, one after the other. Each is a list of stops, and then it returns to its place. |
| `greetings` | Gestures with which it greets the audience afterwards, with a smile |

Every stop has up to three fields. An empty stop `{}` is a pause.

| Field | Content |
| --- | --- |
| `at` | A place as `[x, z]` in metres from its own. `[0, 0]` is its own place, where the camera stays close. By default the stage finds a free one. |
| `act` | `sit`, a gesture or an act of your own with its own name |
| `seconds` | It stays this long, at least and at most. Required for an act of your own. |

You draw an act of your own yourself. `step.act` then holds `name`, `time` in seconds and
`amount`. `amount` rises from 0 to 1 and falls again at the end. Multiply your movement by
it, so that it begins and ends softly, even when the figure is called. This is how the tin
robot above scans the stage and recharges.

With `sit` the stage lets a cube of light grow, and `step.sit` rises from 0 (standing) to 1
(sitting). The thighs then point forward, the seat is 32 cm above the floor, and the feet can
dangle with `phase`.

The ways lead around props and stay within the room. If a place is not free, the stop is left
out. Every change of the scene calls the figure back.

## A room

A room stands around the figure. `scene` has the same fields as
[`avatar.scene.set`](HyprAvatar.md#change-the-scene) and applies as soon as the
room is chosen.

```json
{
  "format": 1,
  "id": "gallery",
  "name": "Gallery",
  "kind": "room",
  "main": "main.js",
  "prompt": "A bright gallery with a wooden floor, a plastered wall and two plinths. Suits presentations and talks. The knot on the right plinth can turn.",
  "functions": {
    "exhibit": {
      "description": "Turn the knot on the right plinth",
      "parameters": {
        "angle": { "type": "number", "minimum": -360, "maximum": 360, "default": 0, "description": "Degrees" }
      }
    }
  },
  "space": { "minX": -5, "maxX": 5, "minZ": -1 },
  "scene": {
    "ambient": 0.72,
    "backdrop": "#e8e2d8",
    "spots": [
      { "id": "key", "x": -2.2, "y": 3.8, "z": 2.6, "targetY": 0.9, "color": "#ffe6c4", "angle": 40, "intensity": 0.5, "beam": 0 }
    ]
  }
}
```

```js
export default function gallery({ THREE, shape, ease }) {
  const { part } = shape
  const root = new THREE.Group()
  const plaster = new THREE.MeshStandardMaterial({ color: '#d8d0c3', roughness: .95 })
  const stone = new THREE.MeshStandardMaterial({ color: '#f1ede6', roughness: .8 })
  const oak = ['#a97c50', '#b5875a', '#9d7148'].map(color => new THREE.MeshStandardMaterial({ color, roughness: .62 }))

  // The stage draws soft shadows at y = 0, so the floor lies just below and casts none.
  for (let i = 0; i < 40; i++) {
    const plank = part(root, 'Plank', new THREE.PlaneGeometry(.296, 12).rotateX(-Math.PI / 2), oak[i * 7 % 3],
      [(i - 19.5) * .3, -.005, 1])
    plank.castShadow = false
  }
  const wall = part(root, 'Wall', new THREE.PlaneGeometry(12, 5), plaster, [0, 2.5, -2.4])
  wall.castShadow = false
  part(root, 'Skirting', new THREE.BoxGeometry(12, .12, .03), stone, [0, .06, -2.385])
  for (const side of [-1, 1]) {
    part(root, 'Plinth', new THREE.BoxGeometry(.42, .9, .42), stone, [side * 1.7, .45, -1.5])
  }
  shape.oval(root, 'Sphere', oak[0], [-1.7, 1.1, -1.5], [.2, .2, .2], 48)
  const knot = part(root, 'Knot', new THREE.TorusKnotGeometry(.13, .045, 160, 24), oak[2], [1.7, 1.13, -1.5])

  function update({ exhibit }) {
    knot.rotation.y = THREE.MathUtils.degToRad(ease(exhibit, 'angle', 1.5))
  }
  return { root, update }
}
```

- Put the floor at `y = -0.005` and set `castShadow = false` on floor and walls.
  The stage draws shadows and pools of light at `y = 0`.
- With the default framing `auto`, the camera follows the figure and the props,
  not the scenery.
- Keep the middle and the side towards the audience free. The camera stands
  there, about seven metres from the figure for `wide` and further away in narrow
  windows. Closed rooms use `space`.
- `update(calls, time)` is optional, for example for water or clouds. `calls`
  contains the calls of its functions as for a prop. Use them with
  `avatar_addon_call`. They do not change the light of the stage. Use
  `avatar_scene_set` for that.
- `avatar_use` with `construct` returns to the empty stage, `axo` to the built-in
  figure.

### Room projector

Without `projector` the standard cyan projector stays in place. To change the
colour of the lens, lights and rays, return `projector: { color }` from the
module. Change the `THREE.Color` in `update` using room time (linear RGB from
0 to 1). This example shifts between cyan and orange and supplies a custom casing.

```js
export default function room({ THREE }) {
  const root = new THREE.Group()
  const color = new THREE.Color()
  const model = new THREE.Group()
  const metal = new THREE.MeshStandardMaterial({ color: 0x364459 })
  const box = new THREE.Mesh(new THREE.BoxGeometry(.34, .1, .24), metal)
  box.position.y = .05
  model.add(box)
  const outlet = new THREE.Vector3(.02, .1, 0)
  const cool = new THREE.Color(0x49efff), warm = new THREE.Color(0xff9944)

  function update(calls, time) {
    color.lerpColors(cool, warm, .5 + .5 * Math.sin(time))
  }
  return { root, update, projector: { color, model, outlet } }
}
```

The luminous edge of all four [projections](AvatarTalks.md#presentation-display)
uses the projector colour when opening and closing. The open slide keeps its
own colours. The room needs no extra code.

`model` and `outlet` are optional as a pair. Build the casing in metres with
an untransformed root. Its base sits at `y = 0` and its outlet at the top,
between `y = 0.04` and `0.14`. From the outlet, the bounding box must extend
5.6 to 21 cm in each x direction and 5.6 to 16 cm in each z direction.
The stage fits an 11.2 cm diameter lens there and positions, scales and
fades the projector with the glass.

Create a detached model with fresh geometries and materials for each room
instance. Keep it out of `root`. The stage takes ownership, skips a separate
warm-up and disposes of the model on room changes. Leave the model and outlet
unchanged. With a custom model, the casing and glass appear in front of the
scenery. The figure and props can still obscure them. The stage draws the
scenery first, so room reflections and refractions through glass omit the
casing and display.

Use up to 128 visible groups and meshes with at most 100,000 vertices in total.
The casing has its own material rules. Use static geometry and one opaque
`MeshStandardMaterial` or `MeshBasicMaterial` per mesh with normal depth
testing. Omit textures, custom shaders and render callbacks.

If the description is invalid or drawing fails, the stage reports
`Projector: …` under the room ID in `addonErrors` and uses the standard
projector until the room loads again. The room keeps running. The module
code itself runs without a separate sandbox.

### Small rooms

`space` tells the stage where there is room. All fields are optional and in
metres:

| Field | Meaning |
| --- | --- |
| `minX`, `maxX`, `minZ`, `maxZ` | Area in which the figure may stand. `avatar_move` refuses a mark outside and names the allowed values. `avatar_addon_list` tells them. |
| `cameraDistance` | Greatest distance between the camera and what it shows, from `1` to `40`. |

If the figure enters the room outside the area, it goes to the nearest free spot.
If the camera would stand behind a wall, it stays within the allowed distance and
uses a wider angle. This still looks natural from about two to three metres.
Props may stand anywhere.

When the display centre lies outside the walking area or the room supplies a
custom projector model, the stage preserves the silhouette of translucent
props in front of it. With normal alpha blending and
`depthWrite: false`, pixels at least 50% opaque block the slide completely.
This applies to Basic, Standard, Lambert and Phong materials without transmission.
Fainter pixels and custom shaders may disappear behind the slide.

When the room comes or goes, the stage shows its picture on the holo wall for one and a
half seconds, where it builds up or falls apart. This works with every material, also with
a `ShaderMaterial` of your own. Parts that are closer to the camera than the figure lie
behind it during that time.

## A company design

A design gives all [cards](AvatarTalks.md#cards) the look of a company. It consists only
of `addon.json`, the logo and, if needed, fonts. Because it contains no code, HyprAvatar
installs it without asking. Files that `design` does not name are not installed. The
example belongs to an invented company:

```json
{
  "format": 1,
  "id": "nordlicht",
  "name": "Nordlicht",
  "kind": "design",
  "prompt": "The corporate design of Nordlicht, an invented energy company: deep green and orange on white. Use it for every talk in the name of Nordlicht.",
  "design": {
    "colors": ["#0b7a5b", "#f28c28", "#123c4a"],
    "background": ["#ffffff"],
    "logo": "logo.svg",
    "font": "Avenir Next",
    "footer": "Nordlicht Energie · 2027"
  }
}
```

| Field in `design` | Meaning |
| --- | --- |
| `colors` | 1 to 8 colours of the company, the most important one first. It colours headings, numbers and simple charts. If a chart has more parts, matching lighter and darker tones follow. |
| `background` | One colour, or two for a gradient. White by default. |
| `ink`, `soft` | Colour of the text and of quiet texts. By default they match the background. |
| `logo` | `svg`, `png`, `jpg` or `webp` in the folder. It has to stand out from the background. An `svg` must not contain `foreignObject`. |
| `font` | Name of a macOS font or a file in the folder (`woff2`, `woff`, `ttf`, `otf`). |
| `boldFont` | A file of its own for titles and other bold texts. |
| `footer` | A line at the bottom, up to 80 characters. |

- Texts stay readable: if a colour is too close to the background, the stage uses a darker
  or lighter tone of it for texts. Areas keep the exact colour.
- On an opening slide, a card with only a title and at most a short text, the logo is large
  above the title, otherwise small at the bottom right.
- `accent` of a card has no effect with a design. Green, yellow and red for good, warning
  and bad remain, a little darker on a light background.
- Finished pictures and PDF pages stay as they are.
- If a file of the design cannot be loaded, a talk goes on without it and `addonErrors`
  names it. Films and PDFs stop with a message.

```sh
hyprmacctl avatar addon install "$PWD/nordlicht"
hyprmacctl avatar deck open '{ "design": "nordlicht", "file": "/Users/me/Slides/jahr.md" }'
hyprmacctl avatar use nordlicht
hyprmacctl avatar use hologram
```

`design` in a talk applies only to that talk, also in its [film](AvatarTalks.md#film) and
[PDF](AvatarTalks.md#slides-as-a-pdf). `avatar_use` applies until another design follows.
`hologram` is the usual look.

## Before the first picture

The stage loads all textures and shaders of your add-on onto the graphics card in the
background, before anybody sees it. The picture goes on meanwhile. For this, everything
has to be in `root` when your function is done. Hidden parts count too. Whatever you create
later in `update` can stall its first picture. Do not change `visible` of lights there
either, but their `intensity`: with the number of lights, all shaders are built anew.

Only your own function holds up the stage while it computes. If it takes longer than a few
hundredths of a second, divide the work with `await pause()`:

```js
export default async function city({ THREE, pause }) {
  const root = new THREE.Group()
  for (const street of streets) {
    root.add(build(street))
    await pause()
  }
  return { root }
}
```

## Limits and errors

Add-ons run in isolation. The network, other files, `eval`, workers and frames
are blocked. Put everything you need into the folder.

- Up to 256 files and 64 MiB. Allowed types are `js`, `mjs`, `json`, `glb`,
  `png`, `jpg`, `jpeg`, `webp`, `svg`, `woff2`, `woff`, `ttf`, `otf`, `md` and `txt`.
  Symbolic links are refused.
- Up to 24 props can stand on the stage at the same time.
- An error in `update` stops only this add-on and appears in `addonErrors`. If it
  cannot be drawn afterwards, for example without a material, the stage hides it and
  reports it as well. An endless loop stops the whole stage. Remove the add-on with
  `avatar_addon_remove` and restart HyprAvatar.
- HyprAvatar skips a damaged installed add-on when it starts. `avatar_addon_list` names
  it in `damaged` with its folder and the reason, such as `{"lamp":"Missing main.js"}`.
  Install it again or remove it.
- Use only models, pictures, logos and fonts that the user is allowed to use.

## Set up permanently

HyprAvatar restores the figure, the room, the design and the props with their last
calls after a restart. Only `avatar_scene_reset`
returns to the scene of the user. Whatever should always be part of it, they add
to `~/.config/hypravatar/config.lua`:

```lua
option("avatar", "tin-robot")
option("room", "gallery")
option("design", "nordlicht")
prop("lucky-wheel", { x = 1.2, z = -0.3, yaw = -14 })
bind("cmd+r", "avatar.prop.call", "lucky-wheel", "spin", '{"field":3}')
```

Installed add-ons are stored in `~/.hypravatar/addons`. Do not edit them there.
Install the edited folder again instead.
