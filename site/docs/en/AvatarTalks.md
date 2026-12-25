# Talks with HyprAvatar

This chapter shows how the figure of [HyprAvatar](HyprAvatar.md) presents something: from a
single slide and a whole talk with a voice to the finished film. The chapter
[HyprAvatar](HyprAvatar.md#control-through-cli-and-mcp) explains how to control the stage, light
and camera. It also covers [effects](HyprAvatar.md#effects) and [notices](HyprAvatar.md#notices).

## Presentation display

A glass plate beside the figure shows slides, charts and screenshots in their own
colors. In a portrait window it floats above the figure. If the
camera shows only the figure there, with `full`, `half`, `close` or `side`, the plate fades out. Choose **Show Slide…** in
the **Presentation** menu or pass the absolute path:

```sh
hyprmacctl avatar display set '{ "projection": "scan", "file": "/Users/me/Slides/sales.png" }'
hyprmacctl avatar display set '{ "zoom": 2, "point": { "x": 0.8, "y": 0.4, "width": 0.2, "height": 0.5 } }'
hyprmacctl avatar display set '{ "zoom": 1, "point": null }'
hyprmacctl avatar display remove
```

A low projector stands on the floor beneath the middle of the glass. Its cyan
lens casts a fan of light up to the lower edge. In portrait windows the projector
floats just below the glass to keep the light above the figure. Switching cameras
leaves it in place. The `auto` camera allows space for the figure, slide and projector.

In small rooms, the stage uses the [figure’s walking limits](AvatarAddons.md#small-rooms)
to estimate where obstacles might be. If the center of the glass lies outside
those limits, the projector floats just below it. When you change rooms, the
projector gently lifts off or settles back on the floor.

The camera’s vertical field of view is limited to 80°. At very short camera
distances, parts of the slide or projector can fall outside the frame. For example,
this happens with a `cameraDistance` of one meter and a 16:9 `cinema` slide.
Choose a smaller display or a room with more space for the camera.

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
| `projection` | How the glass opens and closes. The four styles rotate automatically. |
| `transition` | Slide changes on open glass. `dissolve` blends photos smoothly (default), `wipe` sweeps across the image for comparisons, `slide` pushes the next page into view and `cut` switches instantly, for example on a cue. |

| Projection | Opening and closing | Good for |
| --- | --- | --- |
| `unfold` | A rippling fan of light spreads out. The glass gathers into a stroke as it closes. | Welcomes |
| `scan` | Rows of light rise from below. A point of light remains at the end. | Measurements |
| `tiles` | Groups of tiles join and dissolve in staggered columns. | Diagrams |
| `line` | A fine horizontal line widens into a pane. Separate ribbons contract at the end. | Quiet titles |

The lens lights up first and goes dark last. Opening takes 1.6 seconds and closing
takes 1.1 seconds. Automatic selection follows the table after each opening,
including an explicit choice. After `line` it returns to `unfold`. Switching sides
or showing the display again after `remove` opens it anew. While it closes, only
the last pending request counts. A new slide on the same open glass, `point`,
`zoom` and `size` keep the current projection. This also applies when going
straight into a talk.

A video starts as soon as it appears and then keeps showing its last frame. It has no
sound yet. In a talk with `autoplay`, the slide waits for its end. Videos in H.264 are
ready at once, HyprAvatar first converts other formats to Full HD. If that or
reading many pictures takes longer, the reply asks for another try after a few seconds.

Positions always refer to the whole slide, even when it is magnified. Another
slide starts without a detail or magnification. HyprAvatar stores a copy, reduced
to 4K, in `~/.hypravatar/slides` and keeps only those of the current slides. If you changed the
file, pass it in `file` again.

## Cards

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
| `chart` | Chart with `kind`, `values` and `unit`. [The right chart](#the-right-chart) tells you which kind fits and how many values it shows. |
| `tiles` | Up to 6 tiles with `label` and `value`, and also `unit`, `trend`, `rating` and `history`. |
| `steps` | Up to 8 parts of a job with `text`, `state` and `note`. |
| `decisions` | Up to 5 open [decisions](#decisions) with a proposal and an answer. |
| `board` | [Board](#who-is-next) with up to 12 tasks in 2 to 5 lanes. |
| `matrix` | [Status matrix](#status-matrix) with up to 16 rows and 8 columns of signs. |
| `changes` | Up to 6 [measurements before and after](#before-and-after) with a factor. |
| `song` | [Course of a song](#course-of-a-song) as a wave with up to 16 sections. |
| `columns` | Comparison of 2 or 3 columns with `title`, `items` and `rating`. |
| `table` | Table with up to 8 `rows` and 6 columns, with headings in `columns`. Numbers align to the right. |
| `flow` | [Process or architecture](#processes-and-architecture) made of up to 12 boxes in `nodes` and arrows in `links`. |
| `sequence` | [Calls between systems](#calls-between-systems): up to 16 numbered messages between 2 to 6 actors. |
| `timeline` | [Timeline or project plan](#timelines-and-project-plans) made of up to 10 `entries` with dates. |
| `code` | Source code with up to 20 lines, in colors. |
| `timer` | Countdown of `seconds`, at most 24 hours. |
| `pictures` | 2 to 4 pictures side by side, such as before and after. Each one is an absolute path or an object with `file` and `label`. |
| `picture` | Absolute path of a picture that stands to the right of the other parts. |
| `qr` | Link or text of up to 500 characters as a QR code, beside the other parts or alone. |
| `accent` | Color, such as `#46d6ff`. With a [company design](AvatarAddons.md#a-company-design), its colours apply. |

A card holds at most one of `items`, `number`, `chart`, `tiles`, `steps`, `decisions`,
`board`, `matrix`, `changes`, `song`, `columns`, `table`, `flow`, `sequence`, `timeline`, `code`, `timer` and `pictures`, and also either `picture` or `qr`. There is
no room for these beside `pictures` and `song`. With `focus` the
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

#### The right chart

| Question | `kind` | Better something else if … |
| --- | --- | --- |
| What is larger? | `bars` | it is a course over many days: `line` |
| How does it develop? | `line` | there are only a few separate things: `bars` |
| What does the whole consist of? | `ring` | the values are no parts of a whole: `bars` |
| How does one amount become another? | `waterfall` | it is about shares: `ring` |
| Where does something stand out? | `heatmap` | a few numbers are to be read exactly: `table` |
| How many remain from step to step? | `funnel` | there are gains and losses: `waterfall` |
| Do two quantities belong together? | `scatter` | one of them is time: `line` |

`bars` and `waterfall` show up to 12 values, `line` up to 31 and `ring` up to 8. The limits of
the other kinds are in their sections. Agents find the same help over MCP in the description
of `kind`.

- In columns, lines and waterfalls, a short unit such as `%` or `km` stands beside the amount.
  A longer one stands once above the chart, and with 9 to 12 values so does the short one.
- A ring names the unit beside every amount.
- The middle of a ring shows the sum, with `focus` the share. For percentages it stays empty.
- A long line names only the amount of its last or chosen point.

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

#### Bars in space

With `"solid": true`, the bars come out of the glass as glowing blocks, also with several
series or stacked. This looks best on a large display:

```sh
hyprmacctl avatar display set '{ "size": "cinema", "card": { "title": "Umsatz je Quartal",
  "chart": { "kind": "bars", "solid": true, "unit": "Mio. €", "values": [
    { "label": "Q1", "value": 2.1 }, { "label": "Q2", "value": 2.6 },
    { "label": "Q3", "value": 2.4 }, { "label": "Q4", "value": 4.3 }] } } }'
```

While you enlarge a detail with `zoom` or change the slide, the blocks sink back into the
glass and come out again afterwards. Lines and rings stay flat.

#### Waterfall

`waterfall` shows how one amount becomes another, such as sales becoming profit:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "Vom Umsatz zum Gewinn",
  "chart": { "kind": "waterfall", "solid": true, "unit": "Mio. €", "values": [
    { "label": "Umsatz", "value": 120 }, { "label": "Material", "value": -48 },
    { "label": "Personal", "value": -31 }, { "label": "Förderung", "value": 9 },
    { "label": "Gewinn", "total": true }] } } }'
```

Every `value` is a change. Its bar begins where the last one ends: green for up, red for down. An
entry with `"total": true` has no `value`. It shows the sum up to there and stands on the base line
again. When an amount changes, all that follow move with it.

#### Heatmap

`heatmap` colours a table. It shows where something stands out, such as the hour at which many
calls come in:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "Wann ist viel los?",
  "chart": { "kind": "heatmap", "unit": "Anrufe", "series": ["8 Uhr", "11 Uhr", "14 Uhr", "17 Uhr"], "values": [
    { "label": "Montag", "values": [12, 48, 31, 9] },
    { "label": "Mittwoch", "values": [8, 35, 40, 14] },
    { "label": "Freitag", "values": [15, 52, 18, 3] }] } } }'
```

Every entry is a row, `series` names 2 to 24 columns. There is room for up to 12 rows. The brighter
a cell, the higher its value. The scale above reaches from the lowest to the highest one. With very
many cells the numbers are left out, and only some columns have a name. `focus` and `shown` count
the rows.

#### Funnel

`funnel` shows how many remain from step to step, such as from the visit to the purchase:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "Vom Besuch zum Kauf",
  "chart": { "kind": "funnel", "values": [
    { "label": "Besuche", "value": 12400 }, { "label": "Warenkorb", "value": 3100 },
    { "label": "Kasse", "value": 1240 }, { "label": "Kauf", "value": 868 }] } } }'
```

Every `value` is the amount at this step, not the change. Between two steps stands which share goes
on. A funnel has 2 to 8 steps and only values from 0.

#### Scatter plot

`scatter` shows whether two quantities belong together and what stands out, such as price and rating:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "Teuer heißt nicht besser",
  "chart": { "kind": "scatter", "series": ["Preis in €", "Bewertung", "Verkäufe"], "values": [
    { "label": "Alpha", "values": [199, 3.1, 420] }, { "label": "Beta", "values": [349, 3.9, 310] },
    { "label": "Gamma", "values": [499, 4.4, 280] }, { "label": "Delta", "values": [1199, 3.2, 60] }] } } }'
```

Every entry is a point, there is room for 2 to 24. `series` names the axis to the right first, then the
one upwards. A third name is optional: its number from 0 is the area of the point. Units belong to the
names, there is no `unit` here. If it gets crowded, some names are left out. With `focus`, the name of
the chosen point is always visible, and its values stand at both axes.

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

#### Calls between systems

`sequence` shows who calls whom in which order, for example during a sign-in:

```sh
hyprmacctl avatar display set '{ "size": "large", "shown": 2, "card": { "title": "How the app signs in", "sequence": {
  "actors": ["App", "Sign-in", "API"], "messages": [
    { "from": "App", "to": "Sign-in", "text": "Fetch a token" },
    { "from": "Sign-in", "to": "App", "text": "Short-lived token", "reply": true },
    { "from": "App", "to": "API", "text": "Read the list with the token" },
    { "from": "API", "to": "API", "text": "Check the rights" }] } } }'
```

There is room for 2 to 6 `actors` and 16 `messages`. The stage numbers the messages. `reply` draws an
answer with a dashed line, and the same name in `from` and `to` a step of its own. `rating` colors a
message, for example when it fails. With `shown` you explain one message after the other, and
`focus` makes one stand out.

Instead of the fields, `sequence` also accepts a `sequenceDiagram` of
[Mermaid](https://mermaid.js.org/syntax/sequenceDiagram.html) as text. Its notes, loops and groups
are ignored.

#### Decisions

`decisions` collects what somebody has to decide. Every question has a number, so "1 yes, 2 no"
is enough as an answer. Beside it stands what you recommend:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "What I need from you", "decisions": [
  { "text": "May the new search go live?", "proposal": "Yes, today", "note": "Then the move can begin" },
  { "text": "How long does the old search keep running?", "proposal": "Two weeks" },
  { "text": "What do we call it?" }] } }'
```

| Field | Meaning |
| --- | --- |
| `text` | The question, at most 120 characters. |
| `proposal` | Your proposal with at most 60 characters. Without it an empty frame waits for the answer. |
| `note` | What follows from it, or why. |
| `answer` | The answer. It takes the place of the proposal, and the question gets a tick. |

Send the card again with `answer` after every decision. Everything else stays in its place.

#### Who is next?

`board` sorts tasks or pull requests by who has to act next:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "Who is next?", "board": {
  "lanes": ["You", "CI", "Review"], "entries": [
    { "text": "#12 New search", "lane": "CI", "note": "waits for the Mac build", "rating": "warning" },
    { "text": "#14 Moving the data", "lane": "You", "note": "waits for approval" },
    { "text": "#15 Remove the old search", "lane": "You", "note": "only after #12" }] } } }'
```

`lanes` names the lanes from left to right. Every entry has a `text` and the name of its lane in
`lane`, and optionally `note` and `rating`. Every lane tells how many tasks it has. Send the card
again with another `lane`, and the task glides there while the others close up. With 2 or 3 lanes
everything stays large. If one lane holds very many tasks, there is no room for the notes.

#### Status matrix

`matrix` shows at a glance what has been checked or what runs where:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "What has been checked?", "matrix": {
  "columns": ["Tests", "Lab", "Production"], "rows": [
    { "text": "Sign-in only with a token", "cells": ["yes", "yes", "open"] },
    { "text": "Blocked networks", "cells": ["yes", "partial", "open"] },
    { "text": "Old interface", "cells": ["yes", "no", "none"] }] } } }'
```

| Cell | Sign and meaning |
| --- | --- |
| `yes` | Tick: checked or supported. |
| `partial` | Half a disc: only in part. |
| `no` | Cross: failed or not supported. |
| `open` | Empty ring: not checked yet. |
| `none` | Dash: does not apply. Missing cells at the end of a row count as such. |

The signs also differ without their colors. Up to 8 rows stay large. Send the card again with other
cells, and only their signs change. `focus` and `shown` count the rows.

#### Before and after

`changes` shows what a change has achieved. Every measurement has its own scale, so that seconds
do not hide milliseconds:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "The list opens faster", "changes": [
  { "text": "Opening the list", "before": 1520, "after": 200, "unit": "ms", "goal": 250, "better": "lower" },
  { "text": "Cache hits", "before": 62, "after": 94, "unit": "%", "better": "higher" }] } }'
```

The stage works out the result: a factor such as `7.6×` from twice as much or half on, otherwise
the change as a percentage. For amounts in `%` it shows the difference in percentage points instead
of a percentage, without a unit. If `before` was 0, the result stays empty. `better` says with `lower` or `higher` what counts as an
improvement, which turns green, while the opposite turns red. `goal` adds a target line. Send the
card again with new measurements, and the bars and the result glide there.

#### Course of a song

`song` shows how a song is built: its loudness as a wave with the sections above. This way you can
talk about a place instead of only describing it:

```sh
hyprmacctl avatar display set '{ "size": "large", "focus": 3, "card": { "title": "The build-up is too long", "song": {
  "file": "/Users/me/Music/song.mp3", "at": 70, "sections": [
    { "text": "Intro", "from": 0 }, { "text": "Verse", "from": 18 },
    { "text": "Build-up", "from": 62, "rating": "warning" }, { "text": "Drop", "from": 78 }] } } }'
```

HyprAvatar reads the loudness from the file itself, such as MP3, M4A or WAV, and plays no sound.
`from` is the beginning of a section in seconds. It lasts until the next one, and there is room for
up to 16. `at` marks a second. Send the card again with another `at`, and the mark glides there.
`focus` and `shown` count the sections. There is no room for `picture` or `qr` beside it.

#### Countdown

A countdown keeps running while you change other things on the stage, even across a
restart. At its end it lights up and a wave runs through the grid. In a talk with
`autoplay`, the slide waits until it is over.

## Talks

A talk is a row of slides on a large display. The easiest way is a PDF, for example
from Keynote or PowerPoint: Choose **Open Presentation…** in the **Presentation** menu or
pass the absolute path. Every page becomes a slide. A line below the display shows how far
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

### Talks from Markdown

You can also write a talk as text and open the file in the same way:

````markdown
---
projection: line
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
| Code block `mermaid` | A `flowchart` is drawn as a [flow](#processes-and-architecture), a `sequenceDiagram` as [calls between systems](#calls-between-systems) if it fits on a card. Other diagrams appear as source code. |
| `<!-- text -->` | Notes for you. |
| `<!-- say: text -->` | The figure [speaks](#speech) this text. |
| Code block `slide` | All other fields of a slide as JSON, such as gestures, effects and `commands`. |

Between two `---` at the beginning of the file you set values for the whole talk, one
per line: `design`, `size`, `side`, `projection`, `transition`, `autoplay`, `loop` and `seconds`. `title`,
`author` and `date` may stand there too and have no effect. A card shows only one kind
of content, for example a list or a table. A slide holds up to 8 points of 160
characters each, 8 steps of 100 characters each, 8 table rows with 6 columns, 20 lines
of source code or 500 characters of text. Pictures have to be on this Mac. If something
does not fit, the reply names the affected slides. An example to adapt is
[`Examples/avatar-talk.md`](../../../Examples/avatar-talk.md).

### Your own slides

For full control, pass a list. Every slide has the fields of the
[presentation display](#presentation-display):

```sh
hyprmacctl avatar deck open '{ "projection": "unfold", "transition": "slide", "slides": [
  { "projection": "line", "card": { "label": "Willkommen", "title": "Unser Jahr" }, "notes": "Alle begrüßen.", "gesture": "wave" },
  { "card": { "title": "Drei Ziele", "items": ["Messen", "Verstehen", "Handeln"] }, "shown": 1 },
  { "file": "/Users/me/Slides/sales.png", "notes": "Erst das ganze Bild zeigen." },
  { "point": { "x": 0.8, "y": 0.4 }, "zoom": 2, "notes": "Dann das vierte Quartal." }] }'
```

| Field | Meaning |
| --- | --- |
| `file` | Absolute path of a PDF with up to 200 pages, of a Markdown file or of a JSON file with these fields. |
| `slides` | Up to 200 slides instead of a file. |
| `notes` | The text you want to say for a slide. The stage does not show it, `avatar.deck.go` returns it. |
| `gesture`, `effect` | A gesture and an [effect](HyprAvatar.md#effects) for a slide. Both play once when it appears. |
| `say` | The text the figure [speaks](#speech) when a slide appears. |
| `silent`, `subtitles` | For a slide with `say`: `"silent": true` only moves the lips, without a sound and without costs for the voice. `"subtitles": false` does not show the words. |
| `blank` | `true` closes the display until a slide has `file` or `card` again. |
| `cut` | `true` turns the change to this slide into a [hard cut](#hard-cut). |
| `commands` | Up to 12 stage commands for a slide, run when it appears. |
| `autoplay` | `true` turns the pages by itself. |
| `take` | The ID of a figure from a recording that [gives the talk](#a-talk-for-a-recording). `at` of each slide tells the place. |
| `slide` | Number of the slide to begin with, for example to go on after a correction. Light, camera and props are then as the slides before leave them. |
| `loop` | `true` begins again after the last slide, for example at a stand. |
| `seconds` | How long a slide stays when the talk runs by itself, 0.5 to 600. Applies to all slides without `say`, a countdown or a movie and can be set per slide. Points that appear one by one share the time. |
| `size` | `normal`, `large` or `cinema`. The default is `large`. A slide can have its own size. |
| `side`, `projection`, `transition` | As for the presentation display, for all slides without their own value. |
| `design` | ID of an installed [company design](AvatarAddons.md#a-company-design) with colours, logo and font for all cards of the talk. `hologram` is the usual look. |

- If a card starts with `"shown": 1`, `next` first reveals its other entries. The
  figure points at the new entry.
- A slide without `file` and `card` continues the previous one, for example with a
  detail or only with directions such as `commands`, `gesture` or `seconds`. There is no
  display before the first slide with content.
- `avatar.display.set` shows something in between, `avatar.display.remove` hides the
  display. `next` then continues the talk.

With `commands`, a slide directs the stage: light, scene, camera, walks, gestures, mood,
effects, figures, rooms, props and [notices](HyprAvatar.md#notices). Each command is a list of its name and values:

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

For automatic page turns, `avatar.status` lists up to ten recent distinct messages
in `problems`. Ending or replacing the talk clears this list.

#### Hard cut

`"transition": "cut"` only changes the picture on the display. With `"cut": true` the whole stage
jumps: room, figure, props, camera and display are ready in the first picture, in a [film](#film)
from its very beginning. Only then `gesture`, `effect` and `say` begin. What `commands` start,
such as a lucky wheel, has already come to rest in that picture. If people should see it, put it
into the next slide. Only on a way of more than about seven metres the figure is still walking.

```sh
hyprmacctl avatar deck open '{ "autoplay": true, "slides": [
  { "cut": true, "seconds": 3, "gesture": "wave", "commands": [["avatar.light", "day"], ["avatar.camera", "half"]] },
  { "cut": true, "seconds": 3, "commands": [["avatar.light", "night"], ["avatar.camera", "wide"]] },
  { "say": "La la la la la.", "silent": true, "subtitles": false }] }'
```

Live, the last picture stays until everything has loaded, for about five seconds at most. A film
shows nothing of that.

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

A status report with a [board](#who-is-next), a [status matrix](#status-matrix),
[measurements](#before-and-after) and [decisions](#decisions) is in
[`Examples/avatar-status.json`](../../../Examples/avatar-status.json). An agent can present the
state of its work with it. It does not run by itself, you turn the pages with `next`.

`playing` in the reply shows that the talk is running, and `seconds` tells its length when
it opens. Five seconds after the last slide it ends by itself and tidies up the stage. With
`pause` it stops, and so it does after a restart. With `"loop": true` it begins again instead
and runs until you stop it. If you turn a page yourself, it continues from there. `play` on
the last slide starts the talk over.

The reply names the place in the talk with `slide`, `of` and `notes`, and so does
`scene.deck` in `avatar.status`. While a slide reveals its entries one by one, `step`
and `steps` are added. `last` is there when nothing follows. The talk survives a restart. Set the keys in
the [configuration](HyprAvatar.md#lua-configuration) of HyprAvatar:

```lua
bind("right", "avatar.deck.go", "next")
bind("pagedown", "avatar.deck.go", "next")
```

Inside the stage window, keys also work without a modifier. Most presenter remotes
send `pagedown` and `pageup`.

### A talk for a recording

A [recording of you](HyprAvatar.md#recording-as-a-figure) can give the talk itself. You speak in the movie,
and the slides appear with your words:

```sh
hyprmacctl avatar deck open '{ "take": "speaker", "slides": [
  { "card": { "title": "Unser Jahr" } },
  { "card": { "title": "Zwei Ziele", "items": ["Schneller", "Einfacher"] }, "shown": 1,
    "at": ["Zuerst werden wir schneller", "danach einfacher"] },
  { "card": { "title": "Danke" }, "at": 24.5 }] }'
```

`take` is the ID of the figure. It comes on the stage and speaks with its own sound and with subtitles.
`at` tells when a slide appears:

- A text is the first words to which it belongs, exactly as in `avatar.take.transcript`. Punctuation and
  case do not matter. HyprAvatar searches for them after the place of the slide before.
- A number is the second of the recording.
- With `"shown": 1`, a list gives the place of every entry that appears one after the other.

The first slide begins with the recording and needs no `at`, the last one stays until its end. Two places are
at least half a second apart. The talk always turns its own pages, and it has no `say` or `seconds`. If
HyprAvatar does not find the words, the error names the slide.

If you turn the pages yourself, the recording follows. `pause` stops both, `play` goes on from the beginning of
the current slide. Live, put the figure on the stage with `avatar.use` beforehand, otherwise its sound begins while it
still appears. A film shows it from the beginning. For a talk without subtitles, put
`"commands": [["avatar.addon.call", "speaker", "subtitles", { "shown": false }]]` into the first slide. You export
it as a [film](#film) like any other talk.

Ask an agent, for example: “Read the transcript of speaker and build matching slides.”

## Film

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
| `file` | Absolute path of the new file, ending in `.mp4`, or in `.pdf` for [slides](#slides-as-a-pdf). Its folder must exist. |
| `deck` | A talk with the fields of `avatar.deck.open`. Without it, the open talk is filmed from its first slide. |
| `width`, `height` | Size in pixels, even numbers from 240 to 3840. 1920 × 1080 by default. |
| `fps` | Pictures per second, 12 to 60. 30 by default. |
| `replace` | `true` replaces an existing file. Otherwise HyprAvatar rejects the request. |
| `check` | `true` only checks: the reply names the length and `problems`, and no file is made. |

The film is made in the background on a stage of its own that has no window. You can keep using
the visible stage meanwhile. The command replies at once. `seconds` tells the length and
`problems` lists the commands of the slides that won't work. After that, `film` in
`avatar.status` shows `state` (`running`, `done`, `failed` or `cancelled`), `progress` from 0
to 1, `file` and, after a failure, `error`. At the end, a notice appears on the stage. Only then
is the file in its place.

- In a film the talk always runs by itself, even without `autoplay`, and only once, even with
  `loop`. The time of each slide follows the same rules as live.
- The film of an open talk starts on slide 1. If you also started there live,
  the film reuses the projection actually shown for that slide, even if the glass
  was already open when the talk began. If you started later live, the film uses
  the choice for slide 1 or starts automatically with `unfold`.
  If slide 1 shows nothing on the display, the film uses the choice of the first slide
  with content or `unfold`.
- A separate deck starts its own sequence with `unfold` or the specified projection
  and can start later with `slide`. Skipping slides live or closing the display
  during the talk can change the sequence of openings.
- The film begins with the room, the light and the props that were on stage before the talk.
  Open notices stay out of it. It ends with the last slide.
- With a [voice](#voice), the export waits until every sentence is there. If one fails, it
  stops and tells the reason. Without a voice, the film gets a silent audio track. If you
  choose another voice on the stage meanwhile, the film keeps the one from the start of the export.
  While macOS still asks whether HyprAvatar may read the key, the film waits for your answer.
- Movies on the display play along, but without sound, as on the stage.
- Only one film or PDF is made at a time. If you quit the app, the unfinished one is lost.

On an Apple Silicon Mac, an export in 1920 × 1080 with 30 pictures per second takes about half
as long as the talk. In the menu it is under **Presentation → Export as Film…**.

## Slides as a PDF

If `file` ends in `.pdf`, the same command writes the slides of the talk into a PDF:

```sh
hyprmacctl avatar film export '{ "file": "/Users/me/Documents/jahr.pdf" }'
hyprmacctl avatar film export '{ "file": "/Users/me/Documents/jahr.pdf", "replace": true,
  "deck": { "file": "/Users/me/Slides/jahr.md" } }'
```

Every slide gets a page in 16:9, without the figure and the room. `deck` and `replace` work as
for a film, while `width`, `height` and `fps` only exist there. Instead of `seconds`, the reply
tells the number of `pages`. `avatar.status`, the notice at the end and `avatar.film.cancel`
also work as for a film.

HyprAvatar checks slide commands against the film’s timeline even when you export a PDF.
If you try to refill the lucky wheel with `fill` while it’s still spinning, the reply lists
the error in `problems` even if the PDF page shows only the card.

- A card shows all its entries at once and in full brightness, even if the talk reveals them
  one by one with `shown` or highlights one with `focus`.
- Slides without a display have no page.
- Slides that only show another detail of the same slide share a page. If the values of a card
  or the design change, the new state gets a page of its own.
- A picture appears as a whole, even if the talk zooms in. A movie leaves its first picture, and
  a timer shows its full time.
- The text of the cards can be searched and copied in the PDF.
- `say`, `notes` and `commands` are not in the PDF, so the export does not wait for the voice.

In the menu it is under **Presentation → Export Slides as PDF…**.

## Speech

The figure speaks with moving lips and small gestures. The text appears sentence by
sentence as subtitles, and the current word lights up. With a [voice](#voice) it speaks
aloud, and lips and subtitles follow the sound.

```sh
hyprmacctl avatar say 'Hallo zusammen! Heute zeige ich euch drei Dinge.'
hyprmacctl avatar silence
```

`avatar.say` takes up to 4,000 characters and returns the duration as `seconds`. A new
text replaces the old one. [Directions](#directions) such as `[whispering]` change the manner
of speaking. Gestures, slides and effects can play at the same time.

### Speak through the figure

The figure can also move its lips to your own voice, for example in a video call or a
recording. Choose **Figure → Lips Follow the Microphone** in the menu or call the
command:

```sh
hyprmacctl avatar microphone on
hyprmacctl avatar microphone off
```

`toggle` switches between the two and goes well with a [shortcut](Lua.md#hypravatar). The first
time, macOS asks whether HyprAvatar may use the microphone. HyprAvatar takes the microphone that
is selected as input in System Settings. If you change it, turn the mode off and on again.

The mouth shapes are made on your Mac from sound and loudness alone, in any language. **The
sound is neither recorded nor sent**, and there are no subtitles. Sounds such as A, E, I, O, U
and S look different. The figure recognizes an M or N only because it is quieter. It gets used to
steady noise, but music or other voices in the room move its lips too.

While the figure speaks by itself with `avatar.say`, it does not listen, so that it does not
repeat itself through the loudspeaker. The mode ends with `avatar.scene.reset` and when the app
quits. It also ends without a microphone or permission, and a notice names the reason. A
[film](#film) moves the lips only to the words of its slides.

With [Mirror Me](HyprAvatar.md#mirror-me) the figure also copies your head, your blinking and your smile.

## Voice

The figure speaks with a speech model of Google, with a voice from your account at
[ElevenLabs](#elevenlabs) or with an [own voice](#own-voices) from OpenAI. Choose the model, the voice and the language
in the **Voice** menu, by command or in the Lua file:

| Model | Character | Key |
| --- | --- | --- |
| `Chirp3-HD` | Natural and even. By default, “Kore” speaks the language of the app. | Google Cloud |
| `gemini-3.8-flash-tts` | Follows [directions](#directions) with the most expressive acting. | Gemini API |
| `gemini-3.8-flash-lite-tts` | Also follows directions, faster and cheaper. | Gemini API |
| `openai-sound` | Speaks with [voices that you describe yourself](#own-voices) and follows directions. | None, uses your ChatGPT plan |
| `eleven_v4` | The most expressive model of [ElevenLabs](#elevenlabs), follows directions. | ElevenLabs |
| `eleven_flash_v2_5` | Faster and cheaper, but always speaks in the same manner. | ElevenLabs |

```sh
hyprmacctl avatar voice list
hyprmacctl avatar voice set '{ "model": "gemini-3.8-flash-tts", "voice": "Puck" }'
hyprmacctl avatar voice set '{ "language": "en-GB", "style": "ruhig und freundlich" }'
```

| Field | Meaning |
| --- | --- |
| `figure` | The figure that gets this voice, such as `axo`. Without it, the one on the stage. |
| `model` | One of the six models. |
| `voice` | One of 30 voices that all Google models share, or the ID of an own one or of one from ElevenLabs. An ID also chooses its model. `avatar.voice.list` names all of them with their character. |
| `language` | A language with its region, such as `en-GB`. The text is not translated. |
| `style` | The usual manner of speaking in a few words, for Gemini, Eleven v4 and own voices. An empty text removes it. |

Omitted values stay. The choice survives a restart and lasts until `avatar.scene.reset` or
until you change the voice in the Lua file. If you choose in the menu, the figure speaks a
sample at once.

For a lasting choice, put the voice into the
[configuration](HyprAvatar.md#lua-configuration). `option("voice", "off")` turns the sound off:

```lua
voice({ model = "gemini-3.8-flash-tts", voice = "Puck", language = "de-DE", style = "ruhig" })
```

Name other [voices of Google Cloud](https://docs.cloud.google.com/text-to-speech/docs/list-voices-and-types)
there in full, such as `option("voice", "de-DE-Neural2-B")`.

### A voice for every figure

Every figure has its own voice. The menu and `avatar.voice.set` change only the figure on the
stage, and with `figure` any other one:

```sh
hyprmacctl avatar voice set '{ "figure": "axo", "voice": "Puck" }'
```

In the Lua file, `voice({ … })` without `figure` applies to all of them. An entry with
`figure` changes only what it names:

```lua
voice({ model = "gemini-3.8-flash-tts", voice = "Puck", language = "de-DE" })
voice({ figure = "tin-robot", voice = "Fenrir", style = "blechern und knapp" })
```

If a slide changes the figure with `["avatar.use", "tin-robot"]`, that figure's voice speaks
from there on, live and in a [film](#film). So two figures can hold a conversation. HyprAvatar
fetches every sentence in the right voice before the talk begins. If the voices need different
[keys](#keys), a film needs all of them. `avatar.voice.list` tells under `figures` who speaks
how.

### Own voices

With OpenAI Sound you describe a voice in words and give a figure a sound of its own. That
uses your ChatGPT plan instead of an API key. You need:

- a paid ChatGPT plan
- [Codex](https://learn.chatgpt.com/docs) on this Mac, for example with `brew install codex`,
  and a sign-in with `codex login`

```sh
hyprmacctl avatar voice create '{ "description": "Alter Kapitän mit tiefer, knarzender Stimme. Spricht langsam und trocken, norddeutsches Hochdeutsch.", "sample": "Klar zum Ablegen, ihr Landratten! Der Wind steht günstig, und wer jetzt noch an Land ist, der schwimmt uns eben hinterher." }'
hyprmacctl avatar voice list
hyprmacctl avatar voice set '{ "voice": "voice_abc123", "language": "de-DE" }'
```

`description` tells the age, timbre, pace and temperament of a fictional person and names the
language. `sample` is something this person would say, in that language and with about 25 to 30
words. Creating takes up to a minute. Then a notice appears on the stage, and the figure
that was on the stage at the command speaks with its new voice.

- **The voice is saved in your ChatGPT account.** HyprAvatar cannot delete it there.
- Your voices are in the menu under **Voice → Own**. **Reload Own Voices** reads the list from
  ChatGPT again, and so does `avatar.voice.list`.
- Recordings cannot become a voice here. OpenAI does not allow imitating real people.
- The voice speaks numbers as words. The subtitles still show the digits.

HyprAvatar calls the tool “Sound” through the app server of Codex, and no model reads along.
OpenAI calls this interface experimental, so an update of Codex may change it. HyprAvatar does
not start your other plugins and MCP servers for it.

### ElevenLabs

At [ElevenLabs](https://elevenlabs.io), the voices speak that you have collected, designed or
cloned in your account there. HyprAvatar does not bring any of them along.

```sh
hyprmacctl avatar voice connect elevenlabs
hyprmacctl avatar voice list
hyprmacctl avatar voice set '{ "voice": "21m00Tcm4TlvDq8ikWAM", "language": "de-DE" }'
hyprmacctl avatar voice set '{ "model": "eleven_flash_v2_5", "voice": "21m00Tcm4TlvDq8ikWAM" }'
```

The first command asks on the Mac for the [key](#keys), in the menu that is **Voice → Key for
ElevenLabs…**. Then your voices are in the menu under **Voice → ElevenLabs** and in
`avatar.voice.list` under `elevenLabsVoices`. After you have added a voice at ElevenLabs,
**Reload Own Voices** or `avatar.voice.list` brings it over.
If loading them from the menu fails, a notice on the stage names the reason, such as a missing permission of the key.

- A voice of ElevenLabs speaks with `eleven_v4` until you give it the other model. Name the
  model and the voice together for that.
- With a free account, the API does not offer the voices of the Voice Library. ElevenLabs turns
  off its old default voices on December 31, 2026.
- HyprAvatar fetches at most two sentences at once, because the smallest plan allows no more. So
  a long talk takes a little longer when it opens for the first time.

### Directions

With a Gemini model, Eleven v4 or an own voice, the text itself tells how the figure speaks. That works wherever it
speaks: in `avatar.say`, in `say` of a slide and in Markdown with `<!-- say: … -->`.

```sh
hyprmacctl avatar say '[flüsternd, geheimnisvoll] Ich verrate euch etwas. [begeistert] Es ist fertig! <laugh> [] Und jetzt der Reihe nach.'
```

- **The manner of speaking in square brackets**, such as `[slow and serious]`. It applies to
  all sentences until the next direction. `[]` returns to the usual manner.
- **Sounds and pauses in angle brackets**, right where they happen: `<laugh>`, `<chuckle>`,
  `<sigh>`, `<gasp>`, `<breath>`, `<cough>`, `<short pause>` and `<long pause>`. Google
  understands them best in English, whatever the language of the text. A sound needs a
  sentence to which it belongs.

The subtitles show neither. Chirp and Eleven Flash leave out the directions and speak only the text, and the
reply says so in `note`. Brackets without letters such as `[1]`, right after a word or in
front of a link remain part of the text.

### Keys

ElevenLabs and each of the two services of Google need their own API key. Own voices need none, because Codex
is signed in there.

- **Google Cloud** for Chirp: a project with the Text-to-Speech API enabled. Restrict the key
  to this one API in the Google console.
- **Gemini API** for the Gemini models: a key from
  [Google AI Studio](https://aistudio.google.com/apikey). Without a billing account, Google may
  use the texts to improve its products.
- **ElevenLabs** for the Eleven models: a key from the
  [settings of your account](https://elevenlabs.io/app/settings/api-keys). If you restrict it, it
  needs Text to Speech and reading the voices. You can also set a limit there.

1. Choose the model, then **Voice → Key for the Voice…** in the menu or call
   `hyprmacctl avatar voice key`. It asks for the key of the chosen model.
   `hyprmacctl avatar voice connect` asks for the one of `cloud`, `gemini` or `elevenlabs`
   instead.
2. Paste the key. It stays in the keychain of this Mac unless you write it into the Lua file
   yourself. There is no command that takes it, on purpose.
3. The figure introduces itself with its voice. If that fails, a notice names the reason.

With your own builds, macOS asks after every restart whether HyprAvatar may read the key.
If you deny it or the entry cannot be read, `avatar.status` gives the reason in `error` under `voice`.
macOS no longer asks if the key is in the Lua file. That key then replaces the one from the
keychain and the menu:

```lua
option("voice_key", "AIza...") -- Google Cloud
option("gemini_key", "AQ....") -- Gemini API
option("elevenlabs_key", "sk_...") -- ElevenLabs
```

There it is readable text. Protect the file with
`chmod 600 ~/.config/hypravatar/config.lua` and keep it out of Git and shared folders.
The key appears neither in the status nor in error messages.

### Costs and timing

**Everything the figure says goes to Google, ElevenLabs or OpenAI and may cost money.** Own voices use the
allowance of your ChatGPT plan, and OpenAI keeps finished sentences in your private history. ElevenLabs
charges by the character and also keeps the sentences in its history. A sentence takes about ten
seconds with OpenAI, with Google mostly just one. Each sentence is fetched
only once while HyprAvatar is running and the voice stays the same. A talk fetches the
sentences of all slides when it opens, so that nothing stalls later. If that takes longer than
four seconds, the reply asks for the same command again. If the voice fails, the figure goes on
without sound but with subtitles, and `avatar.status` names the error in `voice`. That also
happens when a long talk exceeds the requests per minute of your Gemini account. Send the
command again a little later, finished sentences are kept.

HyprAvatar gets only the sound from the services, not the time of each word. So macOS listens to every sentence once on
your Mac before the figure says it. Subtitles and lips then follow the real words and
pauses. The sound waits for this for half a second at most. On a slower Mac, or without a
matching Apple speech model, HyprAvatar estimates the time of each word from its length.
You can download the speech model with [HyprVoice](HyprVoice.md), for example.
