# HyprAvatar

HyprAvatar is a stage for talks, notices and small shows. **Axo**, an axolotl in a
hoodie, stands in the holodeck, speaks with subtitles, points at slides and charts and
reacts to what happens. You or your agent control everything through MCP, the CLI, Lua or
the app menu.

![Axo points at a line chart, a notice floats at the top left](../../../assets/avatar-stage.jpg)

- [Show](#presentation-display): pictures, movies and drawn [cards](#cards) with lists,
  numbers, charts, processes, tables or source code
- [Present](#talks): a PDF, Markdown or slides of your own, also by itself with
  [speech](#speech) and stage directions
- [Film](#film): save a talk as an MP4 with sound
- [Notify](#notices): notices with progress, also from scripts and Claude Code
- [Equip](#add-ons): further figures, rooms and props with functions of their own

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

| Action | Effect |
| --- | --- |
| `avatar.status` | Read the scene, figure, camera, available lights, tiling state and errors. |
| `avatar.scene.set <scene>` | Change light, backdrop and spotlights in one step. |
| `avatar.scene.reset` | Return to the scene from the Lua file. |
| `avatar.light <light>` | Choose a named light. It replaces the previous light completely. |
| `avatar.photo.set <photo>` | Put a photo behind the scene or change its crop. |
| `avatar.photo.remove` | Return to the backdrop without a photo. |
| `avatar.display.set <display>` | Show a slide or a drawn card beside the figure or point at a detail. |
| `avatar.display.remove` | Close the display. |
| `avatar.deck.open <deck>` | Start a talk from a PDF, a Markdown file or your own slides. |
| `avatar.deck.go <slide>` | Turn the pages: `next`, `previous`, `first`, `last` or a number. `play` and `pause` control a talk that runs by itself. |
| `avatar.deck.close` | End the talk and tidy up the stage. |
| `avatar.film.export <film>` | Save the open talk or a given one as a [film](#film). |
| `avatar.film.cancel` | Cancel the running film and delete its unfinished file. |
| `avatar.notice.set <notice>` | Show a notice or change a visible one. |
| `avatar.notice.remove <notice>` | Take a notice away early. |
| `avatar.gesture <gesture>` | Play a gesture once: `wave`, `nod`, `shake`, `present`, `think`, `cheer`, `bow`, `welcome`, `clap`, `shrug` or `surprise`. |
| `avatar.mood <mood>` | Give the figure a lasting [mood](#mood). |
| `avatar.say <text>` | Let the figure speak with [subtitles](#speech). |
| `avatar.silence` | Stop speaking. |
| `avatar.voice.key` | Ask on the Mac for the key of the [voice](#voice). |
| `avatar.effect <effect>` | Play an [effect](#effects) once. |
| `avatar.move <x> <z>` | Walk to a mark. A room can limit the area. |
| `avatar.turn <yaw>` | Turn the figure in degrees. `0` faces the audience, `90` faces right. |
| `avatar.camera <shot>` | Choose a framing: `auto`, `full`, `half`, `close`, `wide` or `side`. |
| `avatar.use <addon>` | Show an installed figure or room. `axo` and `construct` are built in. |
| `avatar.prop.list` | Read all props with a short prompt, functions, values and the IDs on the stage. |
| `avatar.prop.set <prop>` | Place or move a prop. |
| `avatar.prop.call <prop> <function> <values>` | Call a function of a prop. |
| `avatar.prop.remove <prop>` | Take a prop off the stage. |
| `avatar.addon.list` | Read the installed figures, rooms and props, with the functions of figures and rooms. |
| `avatar.addon.call <addon> <function> <values>` | Call a function of the figure or room on the stage. |
| `avatar.addon.install <folder>` | Install or update an add-on from a folder. |
| `avatar.addon.remove <addon>` | Remove an add-on from the stage and the Mac. |
| `avatar.picture` | Save the current picture as PNG and return the path. |
| `avatar.activate` | Open the stage window and bring it to the front. |
| `avatar.reload` | Reload the Lua file. |
| `avatar.quit` | Quit HyprAvatar. |

`accepted` confirms that the stage has taken over the new state. A movement
continues after that. `stage` in the status is `loading`, `ready` or `failed`,
and `stageError` gives the reason.

### Camera and window

`auto` is the default. The framing follows the size of the figure, the display, all props and
the shape of the window. When something is added, grows or moves, the camera
follows smoothly. The scenery of rooms does not count. All other framings stay
on the figure and may cut off the display. During a [talk](#talks), the camera glides slowly a little to both
sides. In front of a photo or movie it stands still.

Drag anywhere on the stage to move the window. This also works when it is tiled
without a title bar, and without activating the window first.

### Reload and restart

HyprAvatar remembers the scene with its light, photo, slide, figure, room, position,
camera and all props with their last values. After a restart or reload, everything is
back. Gestures and movements don't play again. `avatar.scene.reset` returns to
the scene from the Lua file.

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
**Photo as Backdrop…** in the **Scene** menu or pass the absolute path:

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

### Presentation display

A glass plate beside the figure shows slides, charts and screenshots in their own
colors. In a portrait window it floats above the figure. Choose **Show Slide…** in
the **Scene** menu or pass the absolute path:

```sh
hyprmacctl avatar display set '{ "file": "/Users/me/Slides/sales.png" }'
hyprmacctl avatar display set '{ "zoom": 2, "point": { "x": 0.8, "y": 0.4, "width": 0.2, "height": 0.5 } }'
hyprmacctl avatar display set '{ "zoom": 1, "point": null }'
hyprmacctl avatar display remove
```

The figure turns its whole body to the display, while its face stays with the audience.
It briefly looks at every new slide and shows it with its arm unless it plays a gesture. With `point` it points at the detail,
and an outline highlights it. Figures from add-ons can do this too. During a
gesture or on the way to another mark, the figure takes its arm back.

| Field | Meaning |
| --- | --- |
| `file` | Absolute path of a picture, such as PNG, JPEG or HEIC, or of a video, such as MP4 or MOV. |
| `loop` | `true` plays a video again and again. |
| `card` | A [card](#cards) from text and values instead of a picture. |
| `focus` | Entry of the card that the figure points at, from `1`. `0` ends that. |
| `shown` | How many entries of the card are visible. By default all of them. |
| `point` | Middle of the detail with `x` and `y` from the top left, `0` to `1`. With `width` and `height` the outline is a rectangle, without them it is round. `null` takes it away. |
| `zoom` | Magnification from `1` to `6` around the detail. |
| `side` | `left` or `right`. By default the display opens where props take less space and then stays on its side. |
| `size` | `normal`, `large` or `cinema`. `large` turns the display into a screen for [talks](#talks). With `cinema` it fills almost the whole window and the figure stands small in front of it. |
| `transition` | Change to the next slide: `dissolve`, `wipe`, `slide` or `cut`. The default is `dissolve`. |

A video starts as soon as it appears and then keeps showing its last frame. It has no
sound yet. In a talk with `autoplay`, the slide waits for its end. Videos in H.264 are
ready at once, HyprAvatar first converts other formats to Full HD. If that or
reading many pictures takes longer, the reply asks for another try after a few seconds.

Positions always refer to the whole slide, even when it is magnified. Another
slide starts without a detail or magnification. HyprAvatar stores a copy, reduced
to 4K, in `~/.hypravatar/slides` and keeps only those of the current slides. If you changed the
file, pass it in `file` again.

### Cards

A card needs no picture. You send text and values, and the stage draws them
sharply and in motion: lines rise, lists appear point by point, numbers count up,
bars grow and lines run across the picture.

```sh
hyprmacctl avatar display set '{ "card": {
  "label": "Quartalsbericht", "title": "Umsatz je Quartal",
  "chart": { "kind": "bars", "unit": "Mio. €", "values": [
    { "label": "Q1", "value": 2.1 }, { "label": "Q2", "value": 2.6 }] },
  "text": "Das zweite Quartal lief besser." } }'
hyprmacctl avatar display set '{ "focus": 2 }'
```

| Field | Meaning |
| --- | --- |
| `label` | Short line above the title. |
| `title` | Title. Alone it makes a title slide. |
| `text` | Alone a quote, with a title a paragraph, below other content a caption. Line breaks stay if there is room. If the last line of a quote begins with `—`, it names the author in small letters. |
| `lead` | An introductory sentence between title and content. |
| `items` | Numbered list with up to 8 points. `"bullets": true` shows dots instead of numbers. |
| `number` | One large number with `value` and `unit`. |
| `chart` | Chart with `kind`, `values` and `unit`: `bars` up to 12, `line` up to 31 or `ring` up to 8 values. Except for percentages, the middle of a ring shows the sum, with `focus` the share. A short unit such as `%` or `km` stands beside every amount, a longer one once above the chart, and with more than eight columns so does the short one. A long line names the amount of its last or chosen point. With `series` it shows [several series](#several-series). |
| `tiles` | Up to 6 tiles with `label` and `value`, and also `unit`, `trend`, `rating` and `history`. |
| `steps` | Up to 8 parts of a job with `text`, `state` and `note`. |
| `columns` | Comparison of 2 or 3 columns with `title`, `items` and `rating`. |
| `table` | Table with up to 8 `rows` and 6 columns, with headings in `columns`. Numbers align to the right. |
| `flow` | [Process or architecture](#processes-and-architecture) made of up to 12 boxes in `nodes` and arrows in `links`. |
| `timeline` | [Timeline or project plan](#timelines-and-project-plans) made of up to 10 `entries` with dates. |
| `code` | Source code with up to 20 lines, in colors. |
| `timer` | Countdown of `seconds`, at most 24 hours. |
| `pictures` | 2 to 4 pictures side by side, such as before and after. Each one is an absolute path or an object with `file` and `label`. |
| `picture` | Absolute path of a picture that stands to the right of the other parts. |
| `qr` | Link or text of up to 500 characters as a QR code, beside the other parts or alone. |
| `accent` | Color, such as `#46d6ff`. |

A card holds at most one of `items`, `number`, `chart`, `tiles`, `steps`, `columns`,
`table`, `flow`, `timeline`, `code`, `timer` and `pictures`, and also either `picture` or `qr`. There is
no room for these beside `pictures`. With `focus` the
figure points at an entry, such as a point, a tile or a line of code, and the others
step back. With `"shown": 1`, then `2` and so on, you reveal them while you talk.

```sh
hyprmacctl avatar display set '{ "card": { "title": "Umsatz nach Team", "table": {
  "columns": ["Team", "2025", "2026"],
  "rows": [["Nord", "4,1", "5,6"], ["Süd", "3,0", "2,9"]] } } }'
hyprmacctl avatar display set '{ "card": { "title": "Kaffeepause", "timer": { "seconds": 600 } } }'
hyprmacctl avatar display set '{ "card": { "title": "Die neue Suche", "pictures": [
  { "file": "/Users/me/Slides/before.png", "label": "Vorher" },
  { "file": "/Users/me/Slides/after.png", "label": "Nachher" }] } }'
hyprmacctl avatar display set '{ "card": { "title": "Fragen?", "qr": "https://example.com/fragen" } }'
```

**Live values:** If you send the same card with other values, numbers, bars and
curves glide to their new place, steps get their tick, and boxes change their color. `text` may change as well,
for example for the time. Titles and labels stay the same, otherwise a new card
begins.

```sh
hyprmacctl avatar display set '{ "card": { "title": "So läuft der Shop", "text": "Stand 12:04 Uhr", "tiles": [
  { "label": "Besuche", "value": 12840, "trend": 12.5, "rating": "good", "history": [8, 9, 11, 13] },
  { "label": "Fehlerquote", "value": 2.7, "unit": "%", "trend": 1.9, "rating": "bad" }] } }'
hyprmacctl avatar display set '{ "card": { "title": "Release 2.4", "steps": [
  { "text": "Bauen", "state": "done", "note": "2:14 min" },
  { "text": "Testen", "state": "active" }, { "text": "Veröffentlichen" }] } }'
hyprmacctl avatar display set '{ "card": { "title": "Der neue Ablauf", "columns": [
  { "title": "Vorher", "rating": "bad", "items": ["Folien von Hand bauen"] },
  { "title": "Nachher", "rating": "good", "items": ["Der Agent schreibt den Ablauf", { "text": "Braucht klare Vorgaben", "rating": "warning" }] }] } }'
```

- `state` is `open`, `active`, `done` or `failed`, and `open` if you leave it out.
- `rating` colors with `good`, `warning` or `bad`. In columns, every point gets the
  matching sign. A point made of `text` and `rating` has its own.
- `trend` is the change and gets an arrow. `history` draws 2 to 24 earlier values as a
  small curve, the oldest first.

#### Several series

Bars and lines compare up to 5 series, such as two years or several regions. `series` holds
their names, and instead of `value`, every entry has one number for each series in `values`:

```sh
hyprmacctl avatar display set '{ "card": { "title": "Umsatz je Region", "chart": {
  "kind": "bars", "unit": "Mio. €", "series": ["Nord", "Süd"], "stacked": true, "values": [
    { "label": "Q1", "values": [2.1, 1.4] }, { "label": "Q2", "values": [2.6, 1.2] },
    { "label": "Q3", "values": [2.4, 1.9] }, { "label": "Q4", "values": [4.3, 2.2] }] } } }'
```

Without `stacked`, the bars stand side by side, with `"stacked": true` on top of each other
together with their sum. Lines then become stacked areas. The names stand above the chart in
their colors. If you choose an entry with `focus`, every name also tells its amount. Stacked
values begin at 0, and a ring has only one series.

#### Processes and architecture

`flow` draws boxes with arrows, for example for a process, a decision, an organization
chart or the architecture of a system. You only say what leads where. The stage arranges
everything so that the text stays as large as possible.

```sh
hyprmacctl avatar display set '{ "card": { "title": "Vom Gedanken zum Release",
  "flow": { "nodes": ["Idee", "Entwurf", "Review", "Release"] } } }'
hyprmacctl avatar display set '{ "card": { "title": "So kommt eine Bestellung an", "flow": {
  "nodes": [
    { "id": "shop", "text": "Webshop", "shape": "round" },
    { "id": "api", "text": "API", "note": "82 ms", "rating": "good" },
    { "id": "paid", "text": "Bezahlt?", "shape": "decision" },
    { "id": "db", "text": "Bestellungen", "shape": "store" },
    { "id": "mail", "text": "Erinnerung" }],
  "links": [
    { "from": "shop", "to": "api", "text": "HTTPS", "active": true },
    { "from": "api", "to": "paid" },
    { "from": "paid", "to": "db", "text": "ja" },
    { "from": "paid", "to": "mail", "text": "nein" }] } } }'
hyprmacctl avatar display set '{ "card": { "title": "Darf es live gehen?",
  "flow": "flowchart LR\n test{Tests grün?} -->|ja| live[(Live)]\n test -->|nein| fix[Nachbessern]" } }'
```

| Field | Meaning |
| --- | --- |
| `nodes` | Up to 12 boxes, ideally no more than 8. A box is a text or an object with `text`, `id`, `note`, `shape` and `rating`. |
| `links` | Up to 24 arrows with `from` and `to`, and also `text` and `active`. Without `links`, every box leads to the next one. |
| `id` | Short name for the arrows. Without `id`, they use the text of the box. |
| `note` | Small line below the text, such as a technology or a duration. |
| `shape` | `box`, `round` for the beginning and the end, `decision` for a question or `store` for stored data. |
| `rating` | Colors the box with `good`, `warning` or `bad`. |
| `active` | `true` makes light run along the arrow. |

The boxes appear in the order of `nodes`, and an arrow comes with its second box. With
`shown` and `focus` you explain them one by one. If you send the card with other values in
`note`, `rating` or `active`, everything stays in its place. This way a picture of an
architecture also shows where it is stuck.

Instead of the object, `flow` also takes a `flowchart` in the syntax of
[Mermaid](https://mermaid.js.org/syntax/flowchart.html). Directions, colors and groups in it
have no effect, and `note`, `rating` and `active` exist only in the object.

#### Timelines and project plans

`timeline` shows up to 10 entries with dates. If all of them only have a beginning, they
stand as events on a line, for example for a history or a roadmap. As soon as one entry
has an end in `to`, it becomes a project plan with a bar for each period. Entries without
`to` are its milestones:

```sh
hyprmacctl avatar display set '{ "card": { "title": "Der Umzug", "timeline": {
  "today": "2026-03-10", "entries": [
    { "text": "Planung", "from": "2026-01-12", "to": "2026-02-13", "state": "done" },
    { "text": "Umzug der Daten", "from": "2026-02", "to": "2026-04", "state": "active" },
    { "text": "Alles läuft", "from": "2026-05-04", "state": "open", "note": "Feiern!" }] } } }'
```

| Field | Meaning |
| --- | --- |
| `text` | Name of the entry. |
| `from` | A day such as `2026-03-14`, a month such as `2026-03` or a year such as `2026`. |
| `to` | Last day, month or year of a period, written the same way. |
| `state` | Colors the entry as `open`, `active`, `done` or `failed`. |
| `note` | Short remark, such as a place or a duration. |
| `today` | Beside `entries`: a mark shows this date as today. |

Events stand in the order of their dates. If they are close together, they move apart
until all texts have room. The rows of a plan keep your order. If you send the card with
other dates, states or a new `today`, the bars and the mark glide to their new places.

#### Countdown

A countdown keeps running while you change other things on the stage, even across a
restart. At its end it lights up and a wave runs through the grid. In a talk with
`autoplay`, the slide waits until it is over.

### Talks

A talk is a row of slides on a large display. The easiest way is a PDF, for example
from Keynote or PowerPoint: Choose **Open Presentation…** in the **Scene** menu or pass the
absolute path. Every page becomes a slide. A line below the display shows how far
you have come.

```sh
hyprmacctl avatar deck open '{ "file": "/Users/me/Slides/talk.pdf" }'
hyprmacctl avatar deck go next
hyprmacctl avatar deck go 7
hyprmacctl avatar deck close
```

`next` and `previous` turn the pages, `first`, `last` or a number jump.

`close` tidies up the stage: Everything that the slides changed about light, camera, figure,
props and notices is as it was before the talk. What you change yourself in the meantime
stays. A new talk also begins on the tidy stage.

#### Talks from Markdown

You can also write a talk as text and open the file in the same way:

````markdown
---
transition: slide
---

# Unser Jahr

Ein kurzer Rückblick

<!-- Alle begrüßen. -->

# Drei Ziele

* Messen
* Verstehen
* Handeln

# Umsatz

![](bilder/umsatz.png)

<!-- say: Das vierte Quartal war das beste. -->

```slide
{ "effect": "sparkle", "commands": [["avatar.light", "stage"]] }
```
````

```sh
hyprmacctl avatar deck open '{ "file": "/Users/me/Slides/jahr.md" }'
```

| Markdown | On the stage |
| --- | --- |
| Heading or `---` | Begins a slide. The heading is its title. |
| Paragraph or quotation | Text of the card. Before a list, a table or source code it stands above, after them below. |
| Text between two lists | Reports an error. Indent the points below points of their own or begin a new slide. |
| New paragraph, `<br>`, two spaces at the end of a line | New line. |
| List with `-` or numbers | All points at once, with numbers only for a numbered list. |
| List with `*` | The points appear one by one with `next`. |
| Indented points | If 2 or 3 points with `-` or `*` all have points of their own, they stand side by side as columns. Otherwise the inner points follow in the same line. |
| `- [x]` and `- [ ]` | Finished and open steps. |
| Table, code block | Table and source code on the card. |
| `![](picture.png)` | Alone, the picture or movie fills the display. Otherwise the picture stands on the card beside the text. The path starts at the folder of the file. |
| Several pictures | 2 to 4 stand side by side. The text in `![Before](a.png)` is the label. |
| Code block `mermaid` | A `flowchart` is drawn as a [flow](#processes-and-architecture), other diagrams appear as source code. |
| `<!-- text -->` | Notes for you. |
| `<!-- say: text -->` | The figure [speaks](#speech) this text. |
| Code block `slide` | All other fields of a slide as JSON, such as gestures, effects and `commands`. |

Between two `---` at the beginning of the file you set values for the whole talk, one
per line: `size`, `side`, `transition`, `autoplay`, `loop` and `seconds`. `title`,
`author` and `date` may stand there too and have no effect. A card shows only one kind
of content, for example a list or a table. A slide holds up to 8 points of 160
characters each, 8 steps of 100 characters each, 8 table rows with 6 columns, 20 lines
of source code or 500 characters of text. Pictures have to be on this Mac. If something
does not fit, the reply names the affected slides. An example to adapt is
[`Examples/avatar-talk.md`](../../../Examples/avatar-talk.md).

#### Your own slides

For full control, pass a list. Every slide has the fields of the
[presentation display](#presentation-display):

```sh
hyprmacctl avatar deck open '{ "transition": "slide", "slides": [
  { "card": { "label": "Willkommen", "title": "Unser Jahr" }, "notes": "Alle begrüßen.", "gesture": "wave" },
  { "card": { "title": "Drei Ziele", "items": ["Messen", "Verstehen", "Handeln"] }, "shown": 1 },
  { "file": "/Users/me/Slides/sales.png", "notes": "Erst das ganze Bild zeigen." },
  { "point": { "x": 0.8, "y": 0.4 }, "zoom": 2, "notes": "Dann das vierte Quartal." }] }'
```

| Field | Meaning |
| --- | --- |
| `file` | Absolute path of a PDF with up to 200 pages, of a Markdown file or of a JSON file with these fields. |
| `slides` | Up to 200 slides instead of a file. |
| `notes` | The text you want to say for a slide. The stage does not show it, `avatar.deck.go` returns it. |
| `gesture`, `effect` | A gesture and an [effect](#effects) for a slide. Both play once when it appears. |
| `say` | The text the figure [speaks](#speech) when a slide appears. |
| `commands` | Up to 12 stage commands for a slide, run when it appears. |
| `autoplay` | `true` turns the pages by itself. |
| `slide` | Number of the slide to begin with, for example to go on after a correction. Light, camera and props are then as the slides before leave them. |
| `loop` | `true` begins again after the last slide, for example at a stand. |
| `seconds` | How long a slide stays when the talk runs by itself, 0.5 to 600. Applies to all slides without `say`, a countdown or a movie and can be set per slide. Points that appear one by one share the time. |
| `size` | `normal`, `large` or `cinema`. The default is `large`. A slide can have its own size. |
| `side`, `transition` | As for the presentation display, for all slides without their own value. |

- If a card starts with `"shown": 1`, `next` first reveals its other entries. The
  figure points at the new entry.
- A slide without `file` and `card` continues the previous one, for example with a
  detail.
- `avatar.display.set` shows something in between, `avatar.display.remove` hides the
  display. `next` then continues the talk.

With `commands`, a slide directs the stage: light, scene, camera, walks, gestures, mood,
effects, figures, rooms, props and [notices](#notices). Each command is a list of its name and values:

```sh
hyprmacctl avatar deck open '{ "slides": [
  { "card": { "title": "Guten Abend" }, "commands": [["avatar.light", "stage"], ["avatar.gesture", "bow"]] },
  { "card": { "number": { "value": 1000, "unit": "Gäste" } }, "effect": "fireworks",
    "commands": [["avatar.light", "holodeck"], ["avatar.move", -0.4, 0.6]] }] }'
```

If a command fails, for example because a prop is missing, the talk goes on anyway.
When a talk opens, HyprAvatar tries all commands on a copy of the scene and names in
`problems` what will not work. If you go back or jump, the stage looks again as it
belongs to the slide. Gestures, effects and notices of skipped slides are left out.

With `autoplay`, the talk runs without you. A slide stays for as long as the figure
speaks. Without `say` and `seconds`, the number of entries decides:

```sh
hyprmacctl avatar deck open '{ "autoplay": true, "seconds": 6, "slides": [
  { "card": { "title": "Unser Jahr" }, "say": "Willkommen! Hier ist unser Jahr in einer Minute.", "gesture": "wave" },
  { "card": { "title": "Drei Ziele", "items": ["Messen", "Verstehen", "Handeln"] }, "shown": 1 },
  { "card": { "title": "Eure Bewertung", "number": { "value": 4.8, "unit": "Sterne" } }, "say": "Und so zufrieden seid ihr.", "effect": "sparkle" }] }'
hyprmacctl avatar deck go pause
hyprmacctl avatar deck go play
```

A complete show of one minute, to watch and to adapt, is in
[`Examples/avatar-show.json`](../../../Examples/avatar-show.json). Open it from
the menu, with `file` or like this:

```sh
hyprmacctl avatar deck open "$(cat Examples/avatar-show.json)"
```

`playing` in the reply shows that the talk is running, and `seconds` tells its length when
it opens. Five seconds after the last slide it ends by itself and tidies up the stage. With
`pause` it stops, and so it does after a restart. With `"loop": true` it begins again instead
and runs until you stop it. If you turn a page yourself, it continues from there. `play` on
the last slide starts the talk over.

The reply names the place in the talk with `slide`, `of` and `notes`, and so does
`scene.deck` in `avatar.status`. While a slide reveals its entries one by one, `step`
and `steps` are added. `last` is there when nothing follows. The talk survives a restart. Set the keys in
the [configuration](#lua-configuration) of HyprAvatar:

```lua
bind("right", "avatar.deck.go", "next")
bind("pagedown", "avatar.deck.go", "next")
```

Inside the stage window, keys also work without a modifier. Most presenter remotes
send `pagedown` and `pageup`.

### Film

`avatar.film.export` turns a talk into an MP4 with picture and sound (H.264 and AAC):

```sh
hyprmacctl avatar film export '{ "file": "/Users/me/Movies/jahr.mp4" }'
hyprmacctl avatar film export '{ "file": "/Users/me/Movies/hochformat.mp4", "width": 1080, "height": 1920, "fps": 60,
  "deck": { "file": "/Users/me/Slides/jahr.md" } }'
hyprmacctl avatar status
hyprmacctl avatar film cancel
```

| Field | Meaning |
| --- | --- |
| `file` | Absolute path of the new file, ending in `.mp4`. Its folder must exist. |
| `deck` | A talk with the fields of `avatar.deck.open`. Without it, the open talk is filmed from its first slide. |
| `width`, `height` | Size in pixels, even numbers from 240 to 3840. 1920 × 1080 by default. |
| `fps` | Pictures per second, 12 to 60. 30 by default. |
| `replace` | `true` replaces an existing file. Otherwise HyprAvatar rejects the request. |

The film is made in the background on a stage of its own that has no window. You can keep using
the visible stage meanwhile. The command replies at once. `seconds` tells the length and
`problems` lists the commands of the slides that won't work. After that, `film` in
`avatar.status` shows `state` (`running`, `done`, `failed` or `cancelled`), `progress` from 0
to 1, `file` and, after a failure, `error`. At the end, a notice appears on the stage. Only then
is the file in its place.

- In a film the talk always runs by itself, even without `autoplay`, and only once, even with
  `loop`. The time of each slide follows the same rules as live.
- The film begins with the room, the light and the props that were on stage before the talk.
  Open notices stay out of it. It ends with the last slide.
- With a [voice](#voice), the export waits until every sentence is there. If one fails, it
  stops and tells the reason. Without a voice, the film gets a silent audio track.
- Movies on the display play along, but without sound, as on the stage.
- Only one film is made at a time. If you quit the app, the unfinished one is lost.

On an Apple Silicon Mac, an export in 1920 × 1080 with 30 pictures per second takes about half
as long as the talk. In the menu it is under **Scene → Export as Film…**.

### Speech

The figure speaks with moving lips and small gestures. The text appears sentence by
sentence as subtitles, and the current word lights up. With a [voice](#voice) it speaks
aloud, and lips and subtitles follow the sound.

```sh
hyprmacctl avatar say 'Hallo zusammen! Heute zeige ich euch drei Dinge.'
hyprmacctl avatar silence
```

`avatar.say` takes up to 4,000 characters and returns the duration as `seconds`. A new
text replaces the old one. Gestures, slides and effects can play at the same time.

### Voice

The figure speaks with Google Cloud Text-to-Speech. You need a Google Cloud project of
your own with the Text-to-Speech API enabled, and an API key. Restrict it to this one API
in the Google console.

1. Choose **HyprAvatar → Key for the Voice…** in the menu or call
   `hyprmacctl avatar voice key`.
2. Paste the key. It stays in the keychain of this Mac. There is no command that takes it,
   on purpose.
3. The figure introduces itself with its voice. If that fails, a notice names the reason.

By default, Chirp 3 HD “Kore” speaks the language of the app. Choose another
[voice](https://docs.cloud.google.com/text-to-speech/docs/chirp3-hd) in the
[configuration](#lua-configuration), `off` turns the sound off:

```lua
option("voice", "de-DE-Chirp3-HD-Puck")
```

**Everything the figure says goes to Google and may cost money.** Each sentence is fetched
only once while HyprAvatar is running. A talk fetches the sentences of all slides when it
opens, so that nothing stalls later. If that takes longer than four seconds, the reply asks
for the same command again. If the voice fails, the figure goes on without sound but with
subtitles, and `avatar.status` names the error in `voice`.

Google does not tell when each word is spoken. So macOS listens to every sentence once on
your Mac before the figure says it. Subtitles and lips then follow the real words and
pauses. The sound waits for this for half a second at most. On a slower Mac, or without a
matching Apple speech model, HyprAvatar estimates the time of each word from its length.
You can download the speech model with [HyprVoice](HyprVoice.md), for example.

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
scene calls it back. While it speaks, or while a display or a notice is visible, it stays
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

### Notices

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

#### Notices from programs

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

## Add-ons

An add-on is a figure, a room or a prop. The repository contains three
[examples](../../../Examples/avatar-addons): a lucky wheel, a tin robot and a
gallery. Choose **Install Add-on…** in the **Add-ons** menu or pass the absolute
path of the folder:

```sh
hyprmacctl avatar addon install "$PWD/Examples/avatar-addons/lucky-wheel"
hyprmacctl avatar prop set '{ "id": "lucky-wheel" }'
hyprmacctl avatar prop call lucky-wheel spin '{ "field": 3 }'
```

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
replaces a built-in one: `holodeck`, `day`, `studio`, `evening`, `stage` and `night`. It
appears in the menu and the status, and `avatar.light` can select it. While it
is on stage, every saved change shows immediately.

With `option("avatar", "tin-robot")`, `option("room", "gallery")` and
`prop("lucky-wheel", { x = 1.2 })`, installed add-ons are part of the first scene. It
applies at the first launch and after `avatar.scene.reset`.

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
network or to files. Add-ons run in the same page under the same rules.
`AddonDesk` checks and copies them, and the stage only loads their modules. Each picture follows from the state and the clock alone,
so the same code also makes a film frame by frame: `Director` plays the talk through in advance
with a film clock, a second stage without a window draws and compresses the pictures, and
`FilmFile` puts them into the MP4 together with the sound.

```sh
bash scripts/check-avatar-stage.sh
```

This command tests the stage, bundles it and lets WebKit render it
with the example add-ons and without a window. It also films short talks and reads the files again. `swift test` covers the scene, configuration and socket.
Neither opens a window.

## Still to come

- Updates and inclusion in the shared DMG
