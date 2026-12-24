# Add-ons für HyprAvatar bauen

Diese Anleitung richtet sich an **AI-Agents**. Sie beschreibt, wie du für die
Bühne von [HyprAvatar](HyprAvatar.md) eine Requisite mit eigenen Funktionen,
eine Figur, einen Raum oder ein Design für Folien erzeugst und einspielst. Der Code auf dieser Seite
ist mit den [Beispielen im Repository](../Examples/avatar-addons) identisch und
wird bei jeder Prüfung der Bühne im echten Lader ausgeführt.

## Auf einen Blick

Ein Add-on ist ein Ordner mit `addon.json` und einem JavaScript-Modul. Nur ein
Design kommt ohne Code aus. Ein Add-on ist genau eines von vieren:

| `kind` | Ergebnis | Benutzen |
| --- | --- | --- |
| `prop` | Requisite mit eigenen Funktionen, auch mehrfach auf der Bühne | `avatar_prop_set`, `avatar_prop_call` |
| `avatar` | Figur, die alle Gesten und Wege übernimmt, auch mit eigenen Funktionen | `avatar_use`, `avatar_addon_call` |
| `room` | Kulisse mit eigenem Licht, auch mit eigenen Funktionen | `avatar_use`, `avatar_addon_call` |
| `design` | [Firmendesign](#ein-firmendesign) für alle Karten: Farben, Logo und Schrift | `design` in `avatar_deck_open`, `avatar_use` |

Das Modul exportiert eine Funktion und liefert `{ root, update }`. `root` ist
ein Three.js-Objekt, `update` zeichnet den Zustand zu einer bestimmten Zeit.
Den Zustand besitzt die App. Sie prüft jeden Aufruf gegen `addon.json` und gibt
dem Modul nur gültige Werte.

## Ablauf

1. Lies `avatar_status`. HyprAvatar muss laufen und `stage` muss `ready` sein.
2. Lege einen Ordner mit `addon.json` und `main.js` an.
3. Spiele ihn mit `avatar_addon_install` und dem absoluten Pfad ein. Ein neues
   Add-on bestätigt der Benutzer am Mac. Bitte ihn darum und warte, solange
   `avatar_status` die ID unter `pendingAddons` nennt. Du darfst inzwischen weitere
   einspielen, sie kommen gesammelt in die nächste Rückfrage. Eine neue Version
   einer installierten ID gilt sofort. Klappt das Einspielen nach der Zustimmung
   nicht, nennt ein Hinweis auf der Bühne den Grund.
4. Prüfe mit `avatar_prop_list`, wie die Requisite einem anderen Modell
   vorgestellt wird. Figuren und Räume stehen in `avatar_addon_list`.
5. Platziere die Requisite mit `avatar_prop_set` oder zeige Figur und Raum mit
   `avatar_use`. Rufe dann die Funktionen auf.
6. Lies `addonErrors` in `avatar_status`. Dort steht der Grund, wenn das Modul
   nicht lädt oder beim Zeichnen scheitert.
7. Sieh dir mit `avatar_picture` das Ergebnis an. Der Befehl speichert ein PNG
   und nennt den Pfad in `file`. Verbessere den Ordner und spiele ihn erneut ein.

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

## Glücksrad befüllen und ziehen

Jede Instanz von `lucky-wheel` startet mit den Feldern 1 bis 8, oben beginnend im
Uhrzeigersinn. `avatar_prop_list` beschreibt die Funktionen. Über MCP sind `prop`
in `avatar_prop_set` und `values` in `avatar_prop_call` JSON-Objekte. Sende die
beiden Aufrufe nacheinander.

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

- `fill` ersetzt alle Felder dieses Rads und stellt Feld 1 ohne Drehung nach oben.
  Sende `entries` jedes Mal als **einen Text mit 2 bis 12 Zeilen**. In jede Zeile
  gehört ein Kurztext oder Emoji. Schreibe Zeilenumbrüche in JSON als `\n`.
  Der Text darf mit Leerzeichen und Zeilenumbrüchen höchstens 500 UTF-8-Byte
  umfassen. HyprAvatar entfernt Leerzeichen am Zeilenanfang und -ende und erlaubt
  dann bis zu 12 Zeichen pro Eintrag. Ein zusammengesetztes Emoji zählt als ein
  Zeichen. Leere Zeilen, auch am Ende, sind ungültig.
- `draw` mit `{}` lässt HyprAvatar genau einmal ziehen. Jedes Feld ist gleich
  wahrscheinlich, auch wenn Texte mehrfach vorkommen. CLI und MCP liefern das
  Ergebnis sofort, zum Beispiel `{"accepted":true,"field":3,"text":"Burger"}`.
  Das erste Feld hat die Nummer 1. Das Modul erhält den fertigen `spin`.
  Ein Standbild, ein Film oder das Wiederherstellen der Szene zieht kein neues Los.
- Mit `spin` und `{"field":3,"turns":2}` wählst du selbst Feld 3 und zwei volle
  Umdrehungen. `turns` erlaubt 0 bis 10, `draw` verwendet immer den Standard 5.
  Die Drehung dauert auch bei `turns: 0` **vier Sekunden**. Erst danach sind
  `fill`, `spin` und `draw` wieder möglich. `light` mit `{"on":true}` funktioniert
  jederzeit. Bei `busy`, ungültigem Text oder einem Ziel außerhalb der aktuellen
  Feldzahl bleibt das Rad unverändert.

### Auf Folien und im Film

Stelle das Rad vor dem Vortrag oder auf einer früheren Folie auf. Beim ersten
Erscheinen zeigt die Bühne schon die Endstellung. Verwende in `commands` nur
feste Ziele mit `spin`. Gib `field` und `turns` für eine reproduzierbare Drehung
explizit an. `draw` ist ein Live-Aufruf. Bei gleicher Belegung bleibt eine
Live-Auswahl nach dem Vortrag erhalten. Mit einer anderen Folienbelegung kehrt
das ursprüngliche Rad mit seinem bisherigen Ziel zurück. Ein erst im Vortrag
aufgestelltes Rad verschwindet beim Schließen.

`fill` und danach `spin` dürfen auf derselben Folie stehen. Alle Befehle einer
Folie beginnen gleichzeitig. Plane nach `spin` mindestens vier Sekunden bis zur
nächsten Änderung ein. Probe, übersprungene Folien und Film berücksichtigen die
Schritte und die Sprechdauer. Beim manuellen Blättern zählt die verstrichene
Zeit. Eine übersprungene Drehung erscheint auf der Zielfolie in ihrer Endstellung.
Konflikte stehen mit Foliennummer und Grund in `problems`. Während des Vortrags
nennt `avatar_status` die letzten zehn unterschiedlichen Probleme des automatischen
Blätterns. Ein neuer Vortrag oder das Schließen löscht diese Liste.

## Eine Requisite mit Funktionen

`addon.json` beschreibt die Requisite für die App und für andere Modelle:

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

| Feld | Bedeutung |
| --- | --- |
| `format` | Immer `1`. |
| `id` | Kleinbuchstaben, Ziffern und `-`, bis 48 Zeichen. Bleibt bei neuen Versionen gleich. |
| `name` | Name für Menschen, bis 60 Zeichen. |
| `kind` | `prop`, `avatar`, `room` oder `design`. |
| `behavior` | Optional. `wheel` aktiviert die Regeln des Glücksrads für eine Requisite. |
| `main` | Pfad des Moduls im Ordner, `.js` oder `.mjs`. |
| `prompt` | Kurzer Prompt bis 400 Zeichen: Was ist es, was kann es und wann passt es? |
| `functions` | Bis zu 32 Funktionen, bei jeder Art mit Code erlaubt. |
| `scene` | Nur bei `room`: das Licht, mit dem der Raum erscheint. |
| `space` | Nur bei `room`: der [freie Platz](#enge-räume) zwischen Wänden und Möbeln. |
| `gestures`, `moods` | Nur bei `avatar`: die gemeinsamen Gesten und Stimmungen, die zur Figur passen, etwa `["nod", "wave"]`. Ohne Angabe sind es alle. |
| `design` | Nur bei `design`, dann ohne `main` und `functions`: das [Aussehen der Karten](#ein-firmendesign). |

Schreibe `prompt` für ein Modell, das die Requisite noch nie gesehen hat. Es
entscheidet allein anhand dieses Textes, der Funktionen und ihrer Werte, ob und
wie es sie benutzt. Nenne auch, was es selbst bestimmen muss.

Jede Funktion braucht eine `description`. Ihre `parameters` nutzen einen kleinen
Teil von JSON Schema:

| `type` | Weitere Felder |
| --- | --- |
| `number`, `integer` | `minimum`, `maximum` |
| `boolean` | keine |
| `string` | `enum`, sonst bis 500 Byte Text |

`default` ist Pflicht. Es ist der Wert vor dem ersten Aufruf und damit das
Aussehen beim Aufstellen. Eine `description` je Parameter ist möglich. Lässt ein
Aufruf einen Wert weg, bleibt der zuletzt gesetzte erhalten. Namen beginnen mit
einem Kleinbuchstaben und enthalten Buchstaben, Ziffern oder `_`.

Nur mit `"behavior": "wheel"` übernimmt HyprAvatar die Feldprüfung und Ziehung.
Dafür braucht das Add-on `kind: "prop"`, `draw` ohne Parameter, `fill` mit genau
einem freien String `entries` und `spin` mit `field` als `integer` von 1 bis 12
und Standardwert 1. Der Standard für `entries` muss bereits gültig sein, ohne
Randabstände und mit `\n` als Trenner. `fill` benötigt bei jedem Aufruf die
vollständige Liste. Ohne `behavior` behalten gleichnamige Funktionen ihre
bisherige Bedeutung.

### Knöpfe in Menü und Regie

Was auf der Bühne steht, bringt seine Funktionen in Menü und
[Regie](HyprAvatar.md#regie) mit. Die Parameter bestimmen, wie sie aussehen:

| Parameter | Darstellung |
| --- | --- |
| Genau ein `enum`, sonst höchstens Zahlen | Ein Knopf je Wert. Die Zahlen behalten ihren letzten Wert. |
| Nur ein `boolean` | Ein Schalter. |
| Keine | Ein Knopf. |
| Alles andere | Ein Formular, nur in der Regie unter **Feineinstellung**. |

Bei einer Figur stehen die Werte eines `enum` mit dem Namen `gesture` bei den Gesten und
die von `mood` bei den Stimmungen, jeweils vor den gemeinsamen. Eine eigene Geste ersetzt
die gemeinsame mit demselben Namen. Passt eine gemeinsame nicht zur Figur, lass sie in
`gestures` oder `moods` weg. Die beiden Listen ordnen nur die Auswahl und stehen auch in
`avatar.addon.list`. `avatar.gesture` und `avatar.mood` nehmen weiterhin jeden Namen an.

### Das Modul

`main.js` baut die Requisite einmal auf und zeichnet danach nur noch:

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

### Aufrufe zeichnen

`update` erhält für jede Funktion ihren letzten Aufruf und die Uhrzeit der Bühne
in Sekunden:

```js
function update({ light }, time) {
  light.values.on      // the value of the last call, or the default before the first one
  light.previous.on    // the value before that call
  light.since          // seconds since the call, Infinity before the first one
  ease(light, 'on', .4) // from previous to values within 0.4 seconds
}
```

Leite jede Bewegung allein aus diesen Werten und `time` ab. Dasselbe Bild muss
bei derselben Zeit wieder entstehen, denn Filme werden Bild für Bild gerendert.
Deshalb gilt:

- Verwende weder `Math.random()` noch `Date`, `setTimeout` oder
  `requestAnimationFrame`. Das Modul zeichnet das gewählte Ziel. Beim Glücksrad
  legt es der Aufrufer mit `spin` oder HyprAvatar mit `draw` fest.
- Zähle nichts von Bild zu Bild hoch. Berechne die Stellung aus `since`.
- Behandle `since === Infinity` als fertige Bewegung. `ease` und
  `Math.min(since / 4, 1)` tun das von selbst.
- Nach einem Neuladen gilt der letzte Aufruf als abgeschlossen. Zeichne dann den
  Endzustand.
- Ein Aufruf mit denselben Werten spielt die Bewegung erneut ab.

## Was das Modul erhält

| Name | Inhalt |
| --- | --- |
| `THREE` | Three.js 0.183. Importiere es nicht selbst. |
| `ease(call, name, seconds)` | Weicher Übergang von `previous` nach `values`, auch für `boolean`. |
| `load.model(file)` | GLB laden. Liefert `scene` und `animations`. |
| `load.texture(file)` | PNG, JPEG oder WebP als Farbtextur laden. |
| `load.json(file)` | Daten aus dem eigenen Ordner lesen. |
| `pause()` | Mit `await` die Bühne ein Bild zeichnen lassen, bevor lange Arbeit weitergeht. |
| `shape.part(parent, name, geometry, material, [x, y, z])` | Körper mit Schatten anfügen. |
| `shape.joint(parent, name, [x, y, z])` | Leeres Gelenk zum Drehen anfügen. |
| `shape.oval(parent, name, material, center, size)` | Ellipsoid mit drei Halbachsen anfügen. |
| `shape.turned(profile, depth)` | Drehkörper aus `[Höhe, Radius]` von oben nach unten. |
| `shape.taper(points, radius)` | Schlauch entlang von Punkten, `radius(t)` für `t` von 0 bis 1. |

Dateipfade gelten relativ zum Modul. Eigene Module bindest du mit
`import … from './teil.js'` ein. Die Funktion darf `async` sein:

```js
export default async function statue({ load }) {
  const { scene, animations } = await load.model('statue.glb')
  return { root: scene }
}
```

Spiele Animationen aus einer GLB-Datei mit einem `THREE.AnimationMixer` und
`mixer.setTime(time)` ab. Komprimierte Netze (Draco, Meshopt) und
KTX2-Texturen werden nicht unterstützt.

## Maße und Schatten

- Einheiten sind Meter. `x` zeigt nach rechts, `y` nach oben, `z` zum Publikum.
- Der Ursprung von `root` liegt auf dem Boden, die Vorderseite zeigt nach `+z`.
  Position, Drehung und Größe setzt die Bühne auf einer Gruppe um `root`.
- Axo ist 1,5 Meter groß und steht beim Start in der Mitte. Ohne Angabe
  erscheint eine Requisite bei `x = 1`.
- Baue eine Requisite in ihrer echten Größe. Die Kamera misst sie nach dem
  Laden und nimmt sie mit ins Bild.
- `castShadow = true` erzeugt weiche Bodenschatten bis etwa zwei Meter um die
  Figur. `shape.part`, `shape.oval` und `load.model` setzen es für deckende
  Körper selbst.
- Nutze `MeshStandardMaterial` oder `MeshPhysicalMaterial`. Eigene Lichter und
  Kameras gehören nicht in ein Add-on, dafür gibt es `avatar_scene_set`.

## Eine Figur

Eine Figur erhält in jedem Bild `pose`, `step` und `calls`. Alle Gesten, Blicke
und Wege kommen fertig gemischt an. Du überträgst sie auf deine Gelenke oder
Knochen. `calls` enthält die Aufrufe ihrer eigenen Funktionen in derselben Form
wie bei einer [Requisite](#aufrufe-zeichnen).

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

Eigene Funktionen eignen sich für alles, was die gemeinsamen Gesten nicht können:
besondere Gesten, Haltungen, Kopfbedeckungen oder Mechanik. Mische sie im Modul
mit `pose`. Fasse ähnliche Gesten in einer Funktion mit einem `enum` zusammen, so
bleibt die Liste kurz. Die Funktionen gelten, solange die Figur auf der Bühne ist:

```sh
hyprmacctl avatar use tin-robot
hyprmacctl avatar addon call tin-robot glow '{ "level": 0.2 }'
```

Winkel gelten in Grad, Verschiebungen in Metern. `R` ist die rechte Hand der
Figur, sie liegt bei negativem `x`.

| Kanal | Werte |
| --- | --- |
| `hips` | Verschiebung `x`, `y`, `z`. Bei negativem `y` und kleinem `x` stehen die Füße weiter am Boden, die Beine geben nach. |
| `spine`, `head` | Drehung um `x`, `y`, `z` |
| `armL`, `armR` | nach vorn, nach außen, Drehung, Ellbogen |
| `handL`, `handR` | Finger krümmen, spreizen, Handgelenk beugen, drehen |
| `mouth` | Öffnung ab 0, Breite um 1, Lächeln von -1 bis 1 |
| `visemes` | Beim Sprechen Gewichte von 0 bis 1 je Mundform, sonst leer. Aus dem Mikrofon kommen nur `aa`, `E`, `I`, `O`, `U` und `SS`. Namen: `aa`, `E`, `I`, `O`, `U`, `AE`, `OE`, `UE`, `PP`, `FF`, `TH`, `DD`, `kk`, `CH`, `SS`, `nn`, `RR` |
| `lids` | Schließen von 0 bis 1, Neigung in Grad |
| `gills`, `tail` | Ausdruck von Axo: Heben und Spreizen, Schwingen und Heben |

`step` enthält `phase` (Winkel des Schritts in Radiant) und `stride` (0 im
Stand, 1 im Gehen). Die Bühne bewegt und dreht die Figur selbst, etwa zu ihrer Anzeige.
Verschiebe und drehe `root` daher nicht. `height` ist die Größe in Metern, danach
richten sich die Kameraausschnitte. Ohne Angabe gilt 1,5.

### Zeitvertreib

Was eine Figur tut, wenn sie lange nichts zu tun hat, bringt sie selbst mit. Gib dafür
neben `root` auch `pastime` zurück. Ohne diese Angabe bleibt sie an ihrem Platz.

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

| Feld | Inhalt |
| --- | --- |
| `wait` | So viele Sekunden wartet sie vor jedem Weg, mindestens und höchstens. Ohne Angabe 120 bis 240. |
| `ways` | Ihre Wege, einer nach dem anderen. Jeder ist eine Liste von Stationen, danach geht sie an ihren Platz zurück. |
| `greetings` | Gesten, mit denen sie danach das Publikum begrüßt. Dabei lächelt sie. |

Jede Station hat bis zu drei Felder. Eine leere Station `{}` ist eine Pause.

| Feld | Inhalt |
| --- | --- |
| `at` | Ort als `[x, z]` in Metern von ihrem Platz. `[0, 0]` ist der Platz selbst, dort bleibt auch die Kamera nah. Ohne Angabe sucht die Bühne einen freien Ort. |
| `act` | `sit`, eine Geste oder eine eigene Beschäftigung mit eigenem Namen |
| `seconds` | So lange bleibt sie, mindestens und höchstens. Für eine eigene Beschäftigung ist das Pflicht. |

Eine eigene Beschäftigung zeichnest du selbst. `step.act` enthält dann `name`, `time` in
Sekunden und `amount`. `amount` steigt von 0 auf 1 und fällt am Ende wieder. Multipliziere
deine Bewegung damit, dann beginnt und endet sie weich, auch wenn die Figur gerufen wird.
Der Blechroboter oben sucht so die Bühne ab und lädt sich auf.

Bei `sit` lässt die Bühne einen Würfel aus Licht wachsen, und `step.sit` steigt von 0
(steht) bis 1 (sitzt). Die Oberschenkel zeigen dann nach vorn, die Sitzfläche liegt 32 cm
über dem Boden, und die Füße können mit `phase` baumeln.

Die Wege führen um Requisiten herum und bleiben im Raum. Ist ein Ort nicht frei, entfällt
die Station. Jede Änderung an der Szene ruft die Figur zurück.

## Ein Raum

Ein Raum steht um die Figur herum. `scene` hat dieselben Felder wie
[`avatar.scene.set`](HyprAvatar.md#szene-ändern) und gilt, sobald der Raum
gewählt wird.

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

- Lege den Boden auf `y = -0.005` und setze `castShadow = false` bei Boden und
  Wänden. Die Bühne zeichnet Schatten und Lichtflecken bei `y = 0`.
- Bei der Voreinstellung `auto` richtet sich die Kamera nach Figur und
  Requisiten, nicht nach der Kulisse.
- Halte die Mitte und die Seite zum Publikum frei. Dort steht die Kamera, bei
  `wide` rund sieben Meter vor der Figur, in schmalen Fenstern weiter weg. Für
  geschlossene Räume gibt es `space`.
- `update(calls, time)` ist optional, etwa für Wasser oder Wolken. `calls` enthält
  die Aufrufe seiner Funktionen wie bei einer Requisite. Du benutzt sie mit
  `avatar_addon_call`. Das Licht der Bühne ändern sie nicht, dafür gibt es
  `avatar_scene_set`.
- `avatar_use` mit `construct` kehrt zur leeren Bühne zurück, `axo` zur
  eingebauten Figur.

### Projektor des Raums

Ohne `projector` bleibt der cyanfarbene Standardprojektor. Für eine andere Farbe
von Linse, Leuchten und Strahlen reicht `projector: { color }` im Rückgabewert
des Moduls. Ändere die `THREE.Color` in `update` mit der Uhr des Raums
(lineares RGB von 0 bis 1). Dieses Beispiel wechselt zwischen Cyan und Orange
und liefert ein eigenes Gehäuse.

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

Die Lichtkante aller vier [Projektionen](AvatarTalks.md#präsentationsdisplay)
übernimmt beim Öffnen und Schließen die Farbe des Projektors. Die offene
Folie behält ihre eigenen Farben. Der Raum braucht dafür keinen weiteren Code.

`model` und `outlet` sind zusammen optional. Baue das Gehäuse in Metern um
einen unveränderten Ursprung. Der Boden liegt bei `y = 0`, der Lichtaustritt
oben bei `y = 0.04` bis `0.14`. Vom Austritt aus muss der Begrenzungsrahmen
in beide x-Richtungen 5,6 bis 21 cm und in beide z-Richtungen 5,6 bis 16 cm
reichen. Die Bühne setzt dort eine Linse mit 11,2 cm Durchmesser ein und
bestimmt Position und Größe. Der Projektor erscheint und verschwindet mit der Glasplatte.

Erzeuge für jede Rauminstanz ein separates Modell mit frischen Geometrien und
Materialien. Hänge es nicht an `root`. Die Bühne übernimmt es, wärmt es nicht
separat vor und gibt es beim Wechsel frei. Lass Modell und Austritt unverändert.
Mit eigenem Modell erscheinen Gehäuse und Glas vor der Kulisse. Figur und
Requisiten können sie weiterhin verdecken. Die Bühne zeichnet die Kulisse
zuerst. Projektionen in Spiegeln und brechendem Glas des Raums enthalten
deshalb weder Gehäuse noch Anzeige.

Verwende höchstens 128 sichtbare Gruppen und Meshes mit insgesamt höchstens
100.000 Eckpunkten. Für das Gehäuse gelten eigene Materialregeln. Nutze
statische Geometrien und je Mesh ein deckendes `MeshStandardMaterial` oder
`MeshBasicMaterial` mit normalem Tiefentest, ohne Texturen, eigene Shader
oder Renderfunktionen.

Bei ungültigen Angaben oder einem Fehler beim Zeichnen meldet die Bühne
`Projector: …` unter der Raum-ID in `addonErrors` und verwendet für diesen
Raum bis zum nächsten Laden den Standardprojektor. Der Raum läuft weiter.
Der Modulcode selbst läuft ohne eigene Sandbox.

### Enge Räume

`space` sagt der Bühne, wo Platz ist. Alle Felder sind optional und gelten in
Metern:

| Feld | Bedeutung |
| --- | --- |
| `minX`, `maxX`, `minZ`, `maxZ` | Bereich, in dem die Figur stehen darf. Ein Ziel außerhalb lehnt `avatar_move` mit den erlaubten Werten ab. `avatar_addon_list` nennt sie. |
| `cameraDistance` | Größter Abstand der Kamera zu dem, was sie zeigt, von `1` bis `40`. |

Betritt die Figur den Raum außerhalb des Bereichs, geht sie an den nächsten
freien Platz. Würde die Kamera hinter einer Wand stehen, bleibt sie im erlaubten
Abstand und nutzt einen größeren Blickwinkel. Ab etwa zwei bis drei Metern sieht
das noch natürlich aus. Requisiten dürfen überall stehen.

Liegt die Displaymitte außerhalb des Bewegungsbereichs oder liefert der Raum
ein eigenes Projektormodell, zeichnet die Bühne transparente Requisiten vor
der Folie mit einer festen Kontur. Bei `depthWrite: false` verdecken Pixel ab
50 % Deckkraft die Folie vollständig.
Das gilt für Basic-, Standard-, Lambert- und Phong-Materialien mit normaler
Alpha-Mischung ohne Transmission. Schwächere Pixel und eigene Shader können
hinter der Folie verschwinden.

Kommt oder geht der Raum, zeigt die Bühne anderthalb Sekunden lang sein Bild auf der
Holowand: Es baut sich auf oder zerbricht. Das klappt mit jedem Material, auch mit einem
eigenen `ShaderMaterial`. Teile, die näher an der Kamera stehen als die Figur, liegen
während dieser Zeit hinter ihr.

## Ein Firmendesign

Ein Design gibt allen [Karten](AvatarTalks.md#karten) das Aussehen einer Firma. Es
besteht nur aus `addon.json`, dem Logo und bei Bedarf Schriften. Weil es keinen Code
enthält, installiert HyprAvatar es ohne Rückfrage. Dateien, die `design` nicht nennt,
werden nicht mitinstalliert. Das Beispiel gehört zu einer erfundenen Firma:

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

| Feld in `design` | Bedeutung |
| --- | --- |
| `colors` | 1 bis 8 Farben der Firma, die wichtigste zuerst. Sie färbt Überschriften, Nummern und einfache Diagramme. Hat ein Diagramm mehr Teile, entstehen passende hellere und dunklere Töne. |
| `background` | Eine Farbe oder zwei für einen Verlauf. Ohne Angabe Weiß. |
| `ink`, `soft` | Farbe des Textes und der leisen Texte. Ohne Angabe passend zum Hintergrund. |
| `logo` | `svg`, `png`, `jpg` oder `webp` im Ordner. Es muss sich vom Hintergrund abheben. Ein `svg` darf kein `foreignObject` enthalten. |
| `font` | Name einer Schrift von macOS oder eine Datei im Ordner (`woff2`, `woff`, `ttf`, `otf`). |
| `boldFont` | Eigene Datei für Titel und andere fette Texte. |
| `footer` | Eine Zeile am unteren Rand, bis 80 Zeichen. |

- Texte bleiben lesbar: Hebt sich eine Farbe zu wenig vom Hintergrund ab, benutzt die
  Bühne für Texte einen dunkleren oder helleren Ton davon. Flächen behalten die genaue Farbe.
- Auf einer Eröffnung, also einer Karte nur mit Titel und höchstens einem kurzen Text,
  steht das Logo groß über dem Titel, sonst klein unten rechts.
- `accent` einer Karte wirkt mit einem Design nicht. Grün, Gelb und Rot für gut,
  Warnung und schlecht bleiben, auf hellem Grund etwas dunkler.
- Fertige Bilder und PDF-Seiten bleiben, wie sie sind.
- Lässt sich eine Datei des Designs nicht laden, geht ein Vortrag ohne sie weiter und
  `addonErrors` nennt sie. Film und PDF brechen mit einer Meldung ab.

```sh
hyprmacctl avatar addon install "$PWD/nordlicht"
hyprmacctl avatar deck open '{ "design": "nordlicht", "file": "/Users/me/Slides/jahr.md" }'
hyprmacctl avatar use nordlicht
hyprmacctl avatar use hologram
```

`design` in einem Vortrag gilt nur für ihn, auch im [Film](AvatarTalks.md#film) und im
[PDF](AvatarTalks.md#folien-als-pdf). `avatar_use` gilt, bis ein anderes Design kommt.
`hologram` ist das gewohnte Aussehen.

## Vor dem ersten Bild

Die Bühne lädt alle Texturen und Shader deines Add-ons im Hintergrund auf die
Grafikkarte, bevor es jemand sieht. Das Bild läuft dabei weiter. Dafür muss alles in
`root` stecken, wenn deine Funktion fertig ist. Unsichtbare Teile zählen mit. Was du
erst in `update` erzeugst, kann beim ersten Bild ruckeln. Ändere dort auch nicht
`visible` von Lichtern, sondern ihre `intensity`: Mit der Anzahl der Lichter entstehen
alle Shader neu.

Nur deine eigene Funktion hält die Bühne an, solange sie rechnet. Braucht sie länger als
ein paar hundertstel Sekunden, teile die Arbeit mit `await pause()`:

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

## Grenzen und Fehler

Add-ons laufen abgeschottet. Netz, andere Dateien, `eval`, Worker und Frames
sind gesperrt. Lege alles, was du brauchst, in den Ordner.

- Bis zu 256 Dateien und 64 MiB. Erlaubt sind `js`, `mjs`, `json`, `glb`, `png`,
  `jpg`, `jpeg`, `webp`, `svg`, `woff2`, `woff`, `ttf`, `otf`, `md` und `txt`. Verknüpfungen werden abgelehnt.
- Bis zu 24 Requisiten stehen gleichzeitig auf der Bühne.
- Ein Fehler in `update` hält nur dieses Add-on an und erscheint in
  `addonErrors`. Lässt es sich danach nicht zeichnen, etwa ohne Material, blendet
  die Bühne es aus und meldet es ebenso. Eine Endlosschleife hält die ganze Bühne an. Entferne das
  Add-on dann mit `avatar_addon_remove` und starte HyprAvatar neu.
- Ist ein installiertes Add-on beschädigt, überspringt HyprAvatar es beim Start.
  `avatar_addon_list` nennt es unter `damaged` mit seinem Ordner und dem Grund, etwa
  `{"lamp":"Missing main.js"}`. Spiele es erneut ein oder entferne es.
- Verwende nur Modelle, Bilder, Logos und Schriften, die der Benutzer nutzen darf.

## Dauerhaft einrichten

HyprAvatar stellt Figur, Raum, Design und Requisiten samt ihren letzten Aufrufen
nach einem Neustart wieder her. Erst
`avatar_scene_reset` kehrt zur Szene des Benutzers zurück. Was darin immer
stehen soll, trägt er in `~/.config/hypravatar/config.lua` ein:

```lua
option("avatar", "tin-robot")
option("room", "gallery")
option("design", "nordlicht")
prop("lucky-wheel", { x = 1.2, z = -0.3, yaw = -14 })
bind("cmd+r", "avatar.prop.call", "lucky-wheel", "spin", '{"field":3}')
```

Installierte Add-ons liegen in `~/.hypravatar/addons`. Ändere sie dort nicht,
sondern spiele den bearbeiteten Ordner neu ein.
