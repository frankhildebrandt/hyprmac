# HyprAvatar

HyprAvatar is a stage for talks, notices and small shows. **Axo**, an axolotl in a
hoodie, stands in the holodeck, speaks with subtitles, points at slides and charts and
reacts to what happens. You or your agent control everything through MCP, the CLI, Lua or
the app menu.

![Axo points at a line chart, a notice floats at the top left](../../../assets/avatar-stage-en.jpg)

- [Show](AvatarTalks.md#presentation-display): pictures, movies and drawn [cards](AvatarTalks.md#cards) with lists,
  numbers, charts, processes, tables or source code
- [Present](AvatarTalks.md#talks): a PDF, Markdown or slides of your own, also by itself with
  [speech](AvatarTalks.md#speech) and stage directions
- [Film](AvatarTalks.md#film): save a talk as an MP4 with sound
- [Share slides](AvatarTalks.md#slides-as-a-pdf): save the slides of a talk as a PDF
- [Notify](#notices): notices with progress, also from scripts and Claude Code
- [Watch](#watch-a-project): the state of your pull requests and tickets, which keeps itself up to date
- [Equip](#add-ons): further figures, rooms and props with functions of their own
- [Company design](AvatarAddons.md#a-company-design): cards with your own colors, logo and font

The app runs on Apple Silicon with macOS 26 or later, independently of
[HyprBrowser](BrowserGettingStarted.md), [HyprTerm](HyprTerm.md) and [HyprVoice](HyprVoice.md).
HyprMac is optional too.
When [HyprMac](GettingStarted.md) is active and tiles the window, the title
bar disappears and the stage fills the whole tile.

## Build and launch

HyprAvatar isn't part of the shared DMG yet. To build it yourself, you need Xcode with the
macOS 26 SDK, Node.js 24 or later, XcodeGen and, for the Lua file, LuaJIT at
`/opt/homebrew/opt/luajit/bin/luajit`.

```sh
brew install node xcodegen luajit
bash scripts/build.sh HyprAvatar
open .build/xcode/Build/Products/Release/HyprAvatar.app
.build/release/hyprmacctl avatar status
```

Only the build needs Node.js. The finished app contains the bundled stage.
Unpack `.build/HyprAvatar-arm64.zip` and move `HyprAvatar.app` to
**Applications**. The archive also contains `hyprmacctl`, the German guide, its
[chapter on talks](AvatarTalks.md) and `avatar.lua`.

### Try it out

Start the app, change to the folder of the repository and send Axo on stage:

```sh
hyprmacctl avatar say "Hallo! Ich bin Axo."
hyprmacctl avatar notice set '{ "title": "Tee ist fertig", "kind": "reminder" }'
hyprmacctl avatar display set '{ "card": { "title": "Heute", "items": ["Bauen", "Testen", "Feiern"] } }'
hyprmacctl avatar deck open "$(cat Examples/avatar-show.json)"
```

The last command starts a show that runs by itself and shows almost everything once.
`hyprmacctl avatar deck close` ends it. After the build, `hyprmacctl` is in
`.build/release`.

## Control through CLI and MCP

The app must be running. MCP tools use the command name with underscores, so
`avatar.scene.set` becomes `avatar_scene_set`. Read `avatar.status` first.

The description of `avatar_display_set` in `tools/list` helps you choose a
[card](AvatarTalks.md#cards). For a single result such as 75%, use `number`
with `{"value":75,"unit":"%"}`. For several metrics, use `tiles`. For a background
job, `avatar_notice_set` with `progress` set to `0.75` shows the same percentage
without replacing the slide. For a writable board, check the functions of
installed props with `avatar_prop_list`.

In `deck.slides`, a slide with `file` or `card` fills the display. Without them it
continues the previous one, for example with `zoom` or only with directions such as
`commands`. Before the first `file` or `card` there is no display. Up to twelve commands run
when the slide appears. Use dotted command names and keep the outer list even
for one command, e.g. `{"commands":[["avatar.light","stage"]]}`.

| Action | Effect |
| --- | --- |
| `avatar.status` | Read the scene, figure, camera, available lights, tiling state and errors. |
| `avatar.scene.set <scene>` | Change light, backdrop and spotlights in one step. |
| `avatar.scene.reset` | Return to the scene from the Lua file. |
| `avatar.light <light>` | Choose a named light. It replaces the previous light completely. |
| `avatar.photo.set <photo>` | Put a photo behind the scene or change its crop. |
| `avatar.photo.remove` | Return to the backdrop without a photo. |
| `avatar.display.set <display>` | Show a slide or a drawn card beside the figure or point at a detail. `projection` controls the opening and `transition` the slide change. |
| `avatar.display.remove` | Close the display. |
| `avatar.deck.open <deck>` | Start a talk from a PDF, a Markdown file or your own slides. |
| `avatar.deck.go <slide>` | Turn the pages: `next`, `previous`, `first`, `last` or a number. `play` and `pause` control a talk that runs by itself. |
| `avatar.deck.close` | End the talk and tidy up the stage. |
| `avatar.film.export <film>` | Save the open talk or a given one as a [film](AvatarTalks.md#film), or its slides as a [PDF](AvatarTalks.md#slides-as-a-pdf). |
| `avatar.film.cancel` | Cancel the running export and delete its unfinished file. |
| `avatar.notice.set <notice>` | Show a notice or change a visible one. |
| `avatar.notice.remove <notice>` | Take a notice away early. |
| `avatar.recap` | [Look back](#looking-back) at the watched project since yesterday. |
| `avatar.watch <project>` | [Watch a project](#watch-a-project), `off` ends it. |
| `avatar.gesture <gesture>` | Play a gesture once: `wave`, `nod`, `shake`, `present`, `think`, `cheer`, `bow`, `welcome`, `clap`, `shrug` or `surprise`. |
| `avatar.mood <mood>` | Give the figure a lasting [mood](#mood). |
| `avatar.say <text>` | Let the figure speak with [subtitles](AvatarTalks.md#speech). |
| `avatar.silence` | Stop speaking. |
| `avatar.microphone <mode>` | `on` lets the lips follow [your voice in the microphone](AvatarTalks.md#speak-through-the-figure), `off` ends that. `toggle` switches. |
| `avatar.mirror <mode>` | `on` lets the figure [copy your head, blinking and smile](#mirror-me), `off` ends that. `toggle` switches. |
| `avatar.voice.list` | Read the models, voices and languages, and how to write [directions](AvatarTalks.md#directions). |
| `avatar.voice.set <voice>` | Choose the model, the [voice](AvatarTalks.md#voice), the language and the usual manner of speaking of a figure. |
| `avatar.voice.create <voice>` | Describe an [own voice](AvatarTalks.md#own-voices) and save it in ChatGPT. |
| `avatar.voice.key` | Ask on the Mac for the [key](AvatarTalks.md#keys) of the chosen model. |
| `avatar.voice.connect <service>` | Ask for the key of `cloud`, `gemini` or `elevenlabs`, also before one of its voices speaks. |
| `avatar.effect <effect>` | Play an [effect](#effects) once. |
| `avatar.move <x> <z>` | Walk to a mark. A room can limit the area. |
| `avatar.turn <yaw>` | Turn the figure in degrees. `0` faces the audience, `90` faces right. |
| `avatar.camera <shot>` | Choose a framing: `auto`, `full`, `half`, `close`, `wide` or `side`. |
| `avatar.use <addon>` | Show an installed figure, room or [company design](AvatarAddons.md#a-company-design). `axo`, `construct` and `hologram` are built in. |
| `avatar.prop.list` | Read all props with a short prompt, functions, values and the IDs on the stage. [`open-points`](#open-points) is built in. |
| `avatar.prop.set <prop>` | Place or move a prop. |
| `avatar.prop.call <prop> <function> <values>` | Call a function of a prop. |
| `avatar.prop.remove <prop>` | Take a prop off the stage. |
| `avatar.addon.list` | Read the installed figures, rooms, props and designs, with the functions of figures and rooms and, in `space`, the place for the figure in a room. |
| `avatar.addon.call <addon> <function> <values>` | Call a function of the figure or room on the stage. |
| `avatar.addon.install <folder>` | Install or update an add-on from a folder. |
| `avatar.addon.remove <addon>` | Remove an add-on from the stage and the Mac. |
| `avatar.take.import <take>` | Turn a movie of a person into a [figure](#recording-as-a-figure). |
| `avatar.take.transcript <addon>` | Read what the person says in a recording and when. |
| `avatar.picture` | Save the current picture as PNG and return the path. |
| `avatar.activate` | Open the stage window and bring it to the front. |
| `avatar.console <mode>` | `on` opens the [director’s console](#directors-console) and brings it to the front, `off` closes it. `toggle` switches. |
| `avatar.reload` | Reload the Lua file. |
| `avatar.quit` | Quit HyprAvatar. |

`accepted` confirms that the stage has taken over the new state. A movement
continues after that. `stage` in the status is `loading`, `ready` or `failed`,
and `stageError` gives the reason. If `stageError` comes with `ready`, only the
last change could not be drawn. The [director’s console](#directors-console) shows
that as well, and the next change starts afresh.

The chapter [Talks with HyprAvatar](AvatarTalks.md) covers slides, cards, talks, speech and films.

### Menu

The menu follows the things on the stage. It reads the current state when it opens: A check
mark shows what is on, and what is not possible right now is grey.

| Menu | Content |
| --- | --- |
| **HyprAvatar** | Install add-ons, configuration, quit. |
| **Stage** | [Director’s console](#directors-console), light, camera, room, props, effects, [projects](#watch-a-project), photo and reset. A prop with a check mark is on the stage, a click takes it off again. |
| **Figure** | Appearance, mood, gestures, direction, [live camera](#live-camera), [recording as a figure](#recording-as-a-figure), [Mirror Me](#mirror-me), microphone and stop speaking. |
| **Voice** | Choose the [model, language and voice](AvatarTalks.md#voice), enter the key. |
| **Presentation** | Open, turn pages, play, end, single slides, design and export. |

Gestures, moods and the settings of rooms and props come from the add-ons that are on the stage
right now. If a room has its own light, you find it under **Stage**. When you change the
figure, its gestures change too. [Buttons in the menu and the
console](AvatarAddons.md#buttons-in-the-menu-and-the-console) explains how an add-on sets this.

### Director’s console

The director’s console is a window of its own beside the stage. Put the stage on the projector
or into the video call and keep the console on your screen. It never appears in the picture of
the stage or in a film.

```sh
hyprmacctl avatar console on
```

In the menu it is under **Stage → Director’s Console**. It always shows the current state, also
when an agent or the CLI changes it:

- **Presentation**: notes, the next slide, turning pages and playing. Click the title to jump to
  any other slide.
- **Speech**: enter a text, and the figure says it at once.
- **Floor plan**: the stage from above with the audience at the lower edge. Drag the figure and
  props to their marks or click where the figure should go.
- **Figure, room and props**: whatever is on the stage brings its own buttons, such as gestures,
  poses or the light of a room. What needs sliders is below them under **Fine Adjustment**.
- **Everything else**: light, camera, effects and changing the figure, the room and the props.

If a command does not work, the reason is at the lower edge. After a restart, the console stays
closed.

### Camera and window

`auto` is the default. The framing follows the size of the figure, the display, all props and
the shape of the window. When something is added, grows or moves, the camera
follows smoothly. The scenery of rooms does not count. All other framings stay
on the figure and may cut off the display. During a [talk](AvatarTalks.md#talks), the camera glides slowly a little to both
sides. In front of a photo or movie it stands still.

Drag anywhere on the stage to move the window. This also works when it is tiled
without a title bar, and without activating the window first.

### Reload and restart

HyprAvatar remembers the scene with its light, photo, slide, figure, room, position,
camera and all props with their last values. After a restart or reload, everything is
back. Gestures and movements don't play again. `avatar.scene.reset` returns to
the scene from the Lua file.

## Shape stage and figure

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
| `backdrop` | Color of the wall and floor, such as `#142f4d`, or `holodeck` for the empty grid. A photo covers it. When it changes, the old color falls apart and the new one builds up in front of the holodeck. |
| `spots` | Up to three spotlights. A known `id` changes the existing one, a new `id` adds one. |
| `removeSpots` | IDs of spotlights to switch off. |
| `duration` | Length of the transition from `0` to `5` seconds. The default is 1, or 2.4 seconds for a new color. |

A spotlight has a position `x`, `y`, `z`, a target `targetX`, `targetY`,
`targetZ`, a `color`, a brightness `intensity` (`0` to `1`), a cone `angle`
(`12` to `80` degrees) and a visible `beam` (`0` to `1`). Positions are in
metres from the centre of the stage: `x` to the right, `y` up and `z` towards
the audience. A spotlight that targets the centre goes along with the figure.

### Holodeck

HyprAvatar starts in the empty holodeck: a glowing grid on the floor and the
rear wall, without any projection. Now and then a light runs through the lines.

The holodeck always stands. Colors, photos and rooms are projections in front of it. When
one ends, it breaks into tiles and falls, and the holodeck appears behind it. If a new one
follows, it then builds up from the floor. The rear wall stands 2.5 metres behind the middle
and only moves further away if the place of the figure is too far back.

The light `holodeck` brings you back at any time and takes a photo away. For your own
light, use the grid as the backdrop:

```sh
hyprmacctl avatar light holodeck
hyprmacctl avatar scene set '{ "backdrop": "holodeck", "ambient": 0.3 }'
```

### Photo as backdrop

A photo fills the wall and floor behind the scene without distortion. Choose
**Photo as Backdrop…** in the **Stage** menu or pass the absolute path:

```sh
hyprmacctl avatar photo set '{ "file": "/Users/me/Pictures/bay.jpg" }'
hyprmacctl avatar photo set '{ "x": 0.6, "y": 0.4, "zoom": 1.3 }'
hyprmacctl avatar photo remove
```

The old backdrop breaks and falls, then the photo builds up from the floor behind a line
of light. The figure and the props stay in place.

| Field | Meaning |
| --- | --- |
| `file` | Absolute path of a picture, such as JPEG, PNG or HEIC, or of a movie, such as MP4 or MOV. |
| `x`, `y` | Most important point of the photo from the top left, `0` to `1`. It stays in view when the window cuts something off. |
| `zoom` | Magnification from `1` to `4`. |
| `duration` | Length of the transition from `0` to `5` seconds, 2.4 by default. |

A movie runs in a loop and without sound. One whose end leads back to its start looks
best.

Another crop of the same photo glides straight into place. A new light
keeps the photo and makes it brighter or darker. HyprAvatar stores a copy,
reduced to 4K, in `~/.hypravatar/photos` and keeps only the current one. For
protected folders such as **Downloads**, macOS asks once whether HyprAvatar may
access them.

The photo stays flat and does not move with the camera. With the camera `auto`,
everyone stands near the lower edge. A picture with free ground in front works
best. A room add-on with its own rear wall covers it.

### Mood

A mood changes the face and the posture until another one follows. Gestures and
speech keep running on top of it. `neutral` ends it.

```sh
hyprmacctl avatar mood happy
```

Choose from `neutral`, `happy`, `curious`, `serious`, `sad` and `sleepy`. In a talk,
the mood belongs in `commands`, for example `["avatar.mood", "serious"]`.

While the figure waits, it shifts its weight now and then, looks around or tilts
its head. It stops that while it speaks, walks or gestures.

After several minutes without work Axo sets off: It strolls across the stage, thinks and
sits down on a cube of light for a while. Then it returns to its place and greets you with a
smile. It walks around props, and in a room it stays within its limits. Every change of the
scene calls it back. While it speaks, follows the microphone or mirrors you, or while a display or a notice is visible, it stays
there, and so it does with every framing other than `auto`.

Other figures bring their own [pastime](AvatarAddons.md#pastime) or stay at their place.

### Effects

Effects mark a highlight. Each one plays once for a few seconds, several can
overlap, and they adapt to the framing.

```sh
hyprmacctl avatar effect confetti
```

| Effect | Result |
| --- | --- |
| `confetti` | Two cannons shoot paper into the picture, which slowly flutters down. |
| `fireworks` | Rockets rise and the room grows darker. |
| `sparkle` | Light rises around the figure. Good for an entrance. |
| `pulse` | Three waves run from the figure through the grid. In front of a color or a photo, the grid shines through for a moment. A room add-on covers them. |
| `spotlight` | The lights go out, two spotlights search for the figure and find it. |
| `beam` | The figure disappears in a beam of light and comes back out of it, for example for its entrance. |
| `snow` | Snow falls through the whole picture. The flakes lie on the floor for a moment and melt. |

Paper, sparks and flakes are almost transparent in front of the display, so the
slide stays readable.

## Notices

Notices float in front of the stage and keep their size with every camera. They
swing in from the side and stack up. The camera makes room, so that they cover nothing.
Beside a display or props, the third and fourth stand on the other side for that. In a
tall, narrow window all of them stand in one column. In the holodeck, a wave of their
color runs through the grid. The figure glances at every new one, and for a moment its
face matches: it is happy about a success and sad about an error. A notice that changes
its kind calls in the same way.

```sh
hyprmacctl avatar notice set '{ "title": "Tee ist fertig", "kind": "reminder" }'
hyprmacctl avatar notice set '{ "id": "upload", "title": "Upload", "text": "3 von 5 Dateien", "progress": 0.6 }'
hyprmacctl avatar notice set '{ "id": "upload", "text": "Fertig", "progress": 1, "kind": "success" }'
hyprmacctl avatar notice remove upload
```

| Field | Meaning |
| --- | --- |
| `title` | A few words. Only a new notice needs it. |
| `text` | One or two short lines. Longer texts become smaller. |
| `kind` | `info`, `success`, `warning`, `error`, `reminder` or `message`. Sets the color and the sign. |
| `progress` | A bar from `0` to `1`. The notice stays until it is full. |
| `seconds` | Duration, 8 seconds by default. `0` keeps it. The ring around the sign shows how much of it is left. |
| `id` | The same ID changes a visible notice. Without one, HyprAvatar assigns an ID and returns it in `notice`. |

At most four notices are visible at the same time, and another one pushes out the
oldest. Errors stay the longest. They don't return after a restart.

### Notices from programs

Two scripts in [Examples](../../../Examples) call on the stage. Both need `hyprmacctl` in the
search path. While HyprAvatar is not running, there is just no notice.

[avatar-run.sh](../../../Examples/avatar-run.sh) runs a command and then shows whether it
worked and how long it took:

```sh
Examples/avatar-run.sh swift build
```

[avatar-claude-hook.sh](../../../Examples/avatar-claude-hook.sh) shows when Claude Code waits
for you or has finished. Every session has its own notice with the name of its folder. Enter
the script with its whole path in `~/.claude/settings.json`:

```json
{
  "hooks": {
    "Notification": [
      { "hooks": [{ "type": "command", "command": "/path/to/avatar-claude-hook.sh" }] }
    ],
    "Stop": [
      { "hooks": [{ "type": "command", "command": "/path/to/avatar-claude-hook.sh" }] }
    ]
  }
}
```

## Watch a project

HyprAvatar shows the state of your pull requests on GitHub and your tickets in Jira and keeps it up
to date by itself. That takes neither an agent nor a script. Install the tools
[gh](https://cli.github.com) and [acli](https://developer.atlassian.com/cloud/acli/) once and sign
in. If your project uses only one of the services, its tool is enough.

```sh
brew install gh
gh auth login

brew tap atlassian/homebrew-acli
brew install acli
acli jira auth login
```

Then name your project in the [Lua file](#lua-configuration), with its repositories and the keys of
its Jira projects:

```lua
watch("teashop", {
  github = { "octo/teashop", "octo/teashop-docs" },
  jira = { "TEA" },
})
```

```sh
hyprmacctl avatar watch teashop
hyprmacctl avatar watch off
```

In the menu you find your projects under **Stage → Watch a Project**. After a restart HyprAvatar
goes on watching the same project.

### What the project wall shows

| Lane | Tasks |
| --- | --- |
| **In Progress** | Tickets in progress without an open pull request, drafts, and pull requests of others that still need work. |
| **In Review** | The build is still running, or somebody else should review. |
| **Waiting for You** | Your review is requested, or your own one is ready, has a conflict, a red build or requested changes. |
| **Done** | Finished or merged within the last 24 hours. |

If a pull request names a ticket such as `TEA-12` in its title or branch, both are one task on the
wall. Number and title come from the ticket. Its most urgent open pull request decides about the
lane. Once everything is merged, the status in Jira counts again. Tickets that nobody has begun yet
are left out.

There is room for twelve tasks. Every lane first gets its three most recently changed ones, the other
places go to what waits for you. The line below the wall tells how many are missing.

When a build fails or somebody else adds a review, the figure points at it for a minute.
Otherwise the stage stays calm.

The line below the wall always tells how old the news is. If HyprAvatar cannot reach a service
several times, its last state stays. Its tasks lose their colour and show their time, while the other
service stays current. If none of them answers, the whole wall turns grey. HyprAvatar then asks less
often, at least every 15 minutes. `avatar.status` names the age of every service and the reason under
`watch`.

Your own displays and talks go first. When they are over, the wall returns with the next question.
If you close the wall yourself, watching ends.

### Looking back

What has happened since yesterday? `hyprmacctl avatar recap` or **Stage → What Has Happened Since
Yesterday** tells it in a short talk: first the numbers, then what was finished within the last 24
hours, what has new reviews and what is waiting for you. Afterwards the project wall returns. A list
shows up to eight tasks and tells how many are missing.

With a voice the figure only says fixed sentences such as “This is waiting for you.” Titles, numbers
and names stay on the display and do not go to the speech service.

### What is read

HyprAvatar only reads and asks once a minute. Your sign-ins stay with `gh` and `acli`. The titles appear on
the stage, but nobody speaks them.

## Add-ons

An add-on is a figure, a room, a prop or a company design. The repository contains
[examples](../../../Examples/avatar-addons) of each kind. Choose **Install Add-on…**
in the **HyprAvatar** menu or pass the absolute path of the folder:

```sh
hyprmacctl avatar addon install "$PWD/Examples/avatar-addons/lucky-wheel"
hyprmacctl avatar prop list
hyprmacctl avatar prop set '{ "id": "lucky-wheel" }'
hyprmacctl avatar prop call lucky-wheel fill '{"entries":"Pizza\nSushi\nBurger\nSalat\nPasta"}'
hyprmacctl avatar prop call lucky-wheel draw '{}'
```

The [lucky wheel](AvatarAddons.md#fill-the-lucky-wheel-and-draw-a-winner) starts
with numbers 1 to 8. `fill` replaces them with 2 to 12 short texts or emoji, one
per line. `draw` picks a random field and immediately returns its number, starting
at 1, and its text. Use `spin '{"field":3}'` to choose the third field yourself,
Burger in this example. Wait four seconds after a spin before filling or spinning
the wheel again. Each wheel has its own entries.

You confirm a new add-on once on the Mac. If more arrive in the meantime, HyprAvatar
then asks for all of them together. Later versions of the same ID then
apply without asking. Add-ons run their own code, but reach neither the network
nor your files. They are stored in `~/.hypravatar/addons`.

`avatar.prop.set` takes a JSON object with `id`, `addon`, `x`, `y`, `z`, `yaw`
and `scale`. Without `addon`, the `id` is the name of the add-on. The same prop
can stand on the stage several times under different IDs.

Without `x` and `z`, a new prop finds a free spot beside the figure by itself: it stands in
no other prop, hides none and stays within the walls of a small room. If the display opens
there later, the prop makes way for it. A position of your own always stays. If two things
stand in each other then, `avatar.status` names them in `overlaps`.

Props come and go in a beam of light, and so do figures when they change. Rooms build up in front of the
[holodeck](#holodeck) and fall apart when they leave. A change begins only when the new
item has loaded completely. Until then the old one stays, the picture goes on, and small
tiles in the lower right corner show that something is on its way. A large room takes a few
seconds. The very first time takes longer, after that macOS has stored its shaders.

Figures and rooms can have functions of their own too, such as special gestures.
They are available while the figure or room is on the stage:

```sh
hyprmacctl avatar use tin-robot
hyprmacctl avatar addon call tin-robot glow '{ "level": 0.2 }'
```

### Open points

The hologram `open-points` is built in and keeps showing what waits for somebody, also while
the slides change. A column of light stands above a projector in the floor. Every open point
floats in it with a large number and a keyword. The **Stage** menu calls it **Hologram for
Open Points**. There is nothing to install, and you cannot uninstall it.

![Four open points in every built-in light](../../../assets/avatar-open-points.jpg)

```sh
hyprmacctl avatar prop set '{ "id": "open-points" }'
hyprmacctl avatar prop call open-points show '{"entries":"1 Colour\n2 Room\n3 Date"}'
hyprmacctl avatar prop call open-points show '{"entries":"1 Colour\n2 ✓ Room\n3 Date"}'
```

![A decided point turns green and dissolves, below it the hologram with nothing open and beside a display](../../../assets/avatar-open-points-states.jpg)

`show` always replaces the whole list, with one point per line:

- A point that gets a `✓` is decided: it turns green, dissolves after a good second, and the
  others close the gap. Mark several decided ones in one call, because the next call ends a
  running movement.
- A point that is only missing from the new list fades without turning green. Without its `✓`,
  a decided one comes back.
- An empty text means that nothing is open. A calm glow stays.
- Keywords of up to about 14 characters appear large, longer ones smaller and at some length cut off.
  There is room for 6 open points. If there are more, the last line counts the rest, such as `+3`.

Use the same numbers as on the slide with your [decisions](AvatarTalks.md#decisions). Beside a large
display a larger scale helps, such as `"scale": 1.4`.

### Recording as a figure

A movie of a person becomes a figure: HyprAvatar cuts the person out of the background and puts
them on the stage. Choose **Figure → Recording as Figure…** or let an agent import it:

```sh
hyprmacctl avatar take import '{ "file": "/Users/me/talk.mov", "id": "speaker" }'
hyprmacctl avatar status
hyprmacctl avatar use speaker
hyprmacctl avatar addon call speaker play '{}'
hyprmacctl avatar addon call speaker look '{ "style": "hologram" }'
```

- If the person is not visible down to the feet, they sit behind a desk that hides the lower
  edge. Otherwise they stand freely on the floor.
- The import takes at most about as long as the movie lasts. `take` in `avatar.status` tells its state and
  progress, and a notice appears at the end. The stage does not change the figure by itself.
- `play` starts the recording with its sound from the beginning. Before that you see the first picture, afterwards
  the last one stays. `seek '{ "at": 12.5 }'` goes to a second and plays from there, `pause` holds the picture.
- The words run along as subtitles. `subtitles '{ "shown": false }'` hides them from the next start on.
- `avatar.silence` and `avatar.say` pause the recording, so that two voices never speak at once.
- `look` switches between `natural`, the usual appearance, and `hologram`.
- Without an `id` it follows from the name of the file. The ID of an earlier recording replaces
  that one, other add-ons are protected. `name` is the name in the menu.
- `avatar.addon.remove` deletes the figure again.

Cut the movie yourself beforehand. It may be up to five minutes long, because the stage keeps all of it
in memory. Everything in the foreground stays, so a microphone does too. Even light and some
distance to the wall give the best result.

The person is cut out on your Mac, and nothing is uploaded. Afterwards the background is only
invisible: The file of the figure still contains it. So only pass its folder on if others may
see your room.

During the import macOS also recognizes the words, again on your Mac:

```sh
hyprmacctl avatar take transcript speaker
```

The reply gives every sentence with its start and end in seconds. An agent uses it to build a
[talk that follows your recording](AvatarTalks.md#a-talk-for-a-recording). HyprAvatar itself contains no AI
model for that.

- `language` names the spoken language during the import, such as `de-DE`. Otherwise it is the language of
  the voice of your figure.
- If macOS lacks the speech model for it, the figure comes without words. Load the language in
  [HyprVoice](HyprVoice.md) and import the movie again.
- macOS sometimes misunderstands names and technical terms. The subtitles then show them that way too.

### Live camera

You stand on the stage yourself: [BetterCam](https://github.com/frankhildebrandt/better-cam-filter) cuts you out
of your camera picture live, and HyprAvatar puts you behind a desk. Choose **Figure → Appearance →
Live Camera** or use the command:

```sh
hyprmacctl avatar use live
hyprmacctl avatar addon call live align '{}'
hyprmacctl avatar addon call live look '{ "style": "hologram" }'
```

- BetterCam has to be running with a camera chosen there. If the picture is missing, a notice
  appears after a few seconds.
- The figure `live` is built in. The stage first looks for your head and then chooses size and place.
  After you have moved your chair or camera, `align` puts you in place again.
- `look` switches between `natural` and `hologram`.
- `liveCamera` in `avatar.status` is `waiting` while there is no connection to BetterCam, and `running` once
  pictures have arrived.
- Microphone and sound are not part of it. In a video call you show the stage [as a camera](#stage-as-a-camera)
  or share the window of HyprAvatar, and speak through your usual microphone.
- If the window is covered completely, macOS may stop drawing it. Keep a part of it visible while you share it.

Your camera is only on while the figure is on the stage and the window is open. It turns off about three seconds
after the figure changes, and after a restart Axo is back. If you stop the camera in BetterCam, you
leave the stage as well after a second. In a [film](AvatarTalks.md#film) Axo takes your place.

The pictures stay on your Mac. BetterCam only gives them to a HyprAvatar signed by the same developer team, so an
app that you built without a signature shows no live picture. Your room is transferred too and
only hidden on the stage. Nothing is stored.

### Stage as a camera

Video apps can show the whole stage instead of your webcam, with every figure and every slide. In
[BetterCam](https://github.com/frankhildebrandt/better-cam-filter) turn on **HyprAvatar-Bühne als Kamera** in the
main window, and pick the camera **BetterCam** in the video app as usual.

- Both apps have to be running, and the window of HyprAvatar has to be open. It may be covered. Without the
  stage the others see the away picture of BetterCam, never your webcam.
- The picture has 1920 × 1080 pixels. While it is transferred, the window shows the stage in 16:9 as well.
- With the [live camera](#live-camera) you are in the picture yourself. The way from BetterCam over the stage and back
  takes about 30 milliseconds in a test on one Mac.
- Only the picture is transferred. The others do not hear the voice of the figure this way.
- `cameraOutput` in `avatar.status` is `waiting` while no video app shows the stage, and `running` otherwise.

The pictures stay on your Mac and only go to BetterCam. Both apps have to be signed by the same developer team.

### Mirror me

Axo moves like you: he turns and tilts his head, blinks and smiles along, like your reflection. Choose
**Figure → Mirror Me** or use the command:

```sh
hyprmacctl avatar mirror on
hyprmacctl avatar mirror off
```

- [BetterCam](https://github.com/frankhildebrandt/better-cam-filter) has to be running with a camera chosen
  there. If it is missing, a notice appears after a few seconds.
- Look straight ahead and relax for the first second. That posture counts as your usual one. If you sit
  differently later, turn the mode off and on again.
- The mouth only smiles along. To speak it needs the [microphone](AvatarTalks.md#speak-through-the-figure), and
  both work together. Arms, gestures and walking stay with the figure.
- With several people in the picture, the largest face counts. Without a face the figure moves by itself again.
- A [recording](#recording-as-a-figure) and the live camera mirror nobody. Figures from add-ons do if they use
  [`pose`](AvatarAddons.md).
- `mirrorCamera` in `avatar.status` is `waiting` while nothing comes from BetterCam, and `running` otherwise.

HyprAvatar receives no picture, only five numbers: three angles, eyes and smile. The camera is only on while the
mode is on and the window is open. The mode ends with `avatar.scene.reset` and when the app quits. In a
[film](AvatarTalks.md#film) the figure mirrors nobody.

### Props for agents

When a model connects, the MCP server tells it that props exist.
`avatar_prop_list` then introduces each one with a short prompt and describes
its functions with all values and limits. `avatar_addon_list` does the same for
figures and rooms. The few tools stay the same, even with
many props.

The [add-on guide](AvatarAddons.md) explains how an agent builds its own
add-ons. Agents also find it through the agents page, `agents.json` and
`llms.txt`.

## Lua configuration

The app's own file is `~/.config/hypravatar/config.lua`. Copy the
[template](../../../Examples/avatar.lua) there. Changes apply when you save.
If the file contains an error, the last valid configuration stays active and
`avatar.status` gives the line, the reason and the allowed values in
`configError`. It never repeats text from the file, which may contain the key
of the voice.

```lua
option("light", "showroom")
option("camera", "half")

light("showroom", {
  ambient = 0.45,
  backdrop = "#142f4d",
  spots = { { id = "key", x = -1.9, z = 2.3, color = "#91d7ff" } },
})

bind("cmd+g", "avatar.gesture", "wave")
bind({ global = "ctrl+alt+cmd+g" }, "avatar.gesture", "present")
```

`light` defines your own light with the same fields as `avatar.scene.set`, or
replaces a built-in one: `holodeck`, `day`, `studio`, `evening`, `stage` and `night`. It
appears in the menu and the status, and `avatar.light` can select it. While it
is on stage, every saved change shows immediately.

With `option("avatar", "tin-robot")`, `option("room", "gallery")`, `option("design", "nordlicht")` and
`prop("lucky-wheel", { x = 1.2 })`, installed add-ons are part of the first scene. It
applies at the first launch and after `avatar.scene.reset`.

`voice({ … })` chooses the [model, voice, language and manner of speaking](AvatarTalks.md#voice),
with `figure` [for a single figure](AvatarTalks.md#a-voice-for-every-figure).

`watch("teashop", { … })` names a [project to watch](#watch-a-project).

A plain `bind` works only in the active stage window and in the
[console](#directors-console), there not while you enter text. With `{ global = … }` the
shortcut works in every app while HyprAvatar is running. Without `bind`, all
keys stay free.

With HyprMac you can also [bind the same commands](Lua.md#hypravatar) in
`~/.config/hyprmac/config.lua`. There, `avatar.activate` launches the app if it
isn't running yet. Assign each global shortcut in only one of the two files.

## Structure

Swift owns the state, and the stage in `AvatarStage/` only draws it. The
[system architecture](Architecture.md) describes what each part does.

```sh
bash scripts/check-avatar-stage.sh
```

This command tests the stage, bundles it and lets WebKit render it
with the example add-ons and without a window. It also makes short films and a PDF and reads the files again. `swift test` covers the scene, configuration and socket.
Neither opens a window.

## Still to come

- Updates and inclusion in the shared DMG
