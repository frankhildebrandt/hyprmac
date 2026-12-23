# HyprAvatar

HyprAvatar ist eine Bühne für Vorträge, Hinweise und kleine Shows. **Axo**, ein
Axolotl im Hoodie, steht im Holodeck, spricht mit Untertiteln, zeigt auf Folien und
Diagramme und reagiert auf das, was passiert. Du oder dein Agent steuern alles über MCP,
CLI, Lua oder das App-Menü.

![Axo zeigt auf ein Liniendiagramm, oben links steht ein Hinweis](../assets/avatar-stage.jpg)

- [Zeigen](#präsentationsdisplay): Bilder, Videos und gezeichnete [Karten](#karten) mit
  Listen, Zahlen, Diagrammen, Abläufen, Tabellen oder Quelltext
- [Vortragen](#vorträge): PDF, Markdown oder eigene Folien, auch von selbst mit
  [Sprache](#sprechen) und Regie
- [Filmen](#film): einen Vortrag als MP4 mit Ton speichern
- [Benachrichtigen](#hinweise): Hinweise mit Fortschritt, auch aus Skripten und Claude Code
- [Ausstatten](#add-ons): weitere Figuren, Räume und Requisiten mit eigenen Funktionen

Die App läuft auf Apple Silicon ab macOS 26 und braucht keine andere App.
Ist [HyprMac](GettingStarted.md) aktiv und kachelt das Fenster, verschwindet
die Titelzeile und die Bühne füllt die ganze Kachel.

## Bauen und starten

HyprAvatar ist noch nicht in der gemeinsamen DMG enthalten. Für den eigenen
Build brauchst du Xcode mit dem macOS-26-SDK, Node.js ab 24, XcodeGen und für
die Lua-Datei LuaJIT unter `/opt/homebrew/opt/luajit/bin/luajit`.

```sh
brew install node xcodegen luajit
bash scripts/build.sh HyprAvatar
open .build/xcode/Build/Products/Release/HyprAvatar.app
.build/release/hyprmacctl avatar status
```

Node.js ist nur für den Build nötig. Die fertige App enthält die gebündelte
Bühne. Entpacke `.build/HyprAvatar-arm64.zip` und ziehe `HyprAvatar.app` nach
**Programme**. Das Archiv enthält auch `hyprmacctl`, diese Anleitung und
`avatar.lua`.

### Kurz ausprobieren

Starte die App, wechsle in den Ordner des Repositorys und schicke Axo auf die Bühne:

```sh
hyprmacctl avatar say "Hallo! Ich bin Axo."
hyprmacctl avatar notice set '{ "title": "Tee ist fertig", "kind": "reminder" }'
hyprmacctl avatar display set '{ "card": { "title": "Heute", "items": ["Bauen", "Testen", "Feiern"] } }'
hyprmacctl avatar deck open "$(cat Examples/avatar-show.json)"
```

Der letzte Befehl startet eine Show, die von selbst läuft und fast alles einmal zeigt.
`hyprmacctl avatar deck close` beendet sie. `hyprmacctl` liegt nach dem Build in
`.build/release`.

## Mit CLI und MCP steuern

Die App muss laufen. Das MCP-Werkzeug heißt wie der Befehl mit Unterstrichen,
aus `avatar.scene.set` wird `avatar_scene_set`. Lies zuerst `avatar.status`.

| Aktion | Wirkung |
| --- | --- |
| `avatar.status` | Szene, Figur, Kamera, verfügbare Lichtstimmungen, Kachelstatus und Fehler lesen. |
| `avatar.scene.set <scene>` | Licht, Hintergrund und Scheinwerfer in einem Schritt ändern. |
| `avatar.scene.reset` | Zur Szene aus der Lua-Datei zurückkehren. |
| `avatar.light <light>` | Eine benannte Lichtstimmung wählen. Sie ersetzt das bisherige Licht vollständig. |
| `avatar.photo.set <photo>` | Ein Foto hinter die Szene legen oder seinen Ausschnitt ändern. |
| `avatar.photo.remove` | Zum Hintergrund ohne Foto zurückkehren. |
| `avatar.display.set <display>` | Eine Folie oder eine gezeichnete Karte neben der Figur zeigen oder auf ein Detail deuten. |
| `avatar.display.remove` | Die Anzeige schließen. |
| `avatar.deck.open <deck>` | Einen Vortrag aus einem PDF, einer Markdown-Datei oder eigenen Folien beginnen. |
| `avatar.deck.go <slide>` | Blättern: `next`, `previous`, `first`, `last` oder eine Zahl. `play` und `pause` steuern den Ablauf von selbst. |
| `avatar.deck.close` | Den Vortrag beenden und die Bühne aufräumen. |
| `avatar.film.export <film>` | Den offenen oder einen angegebenen Vortrag als [Film](#film) speichern. |
| `avatar.film.cancel` | Den laufenden Film abbrechen und seine halbe Datei löschen. |
| `avatar.notice.set <notice>` | Einen Hinweis einblenden oder einen sichtbaren ändern. |
| `avatar.notice.remove <notice>` | Einen Hinweis vorzeitig wegnehmen. |
| `avatar.gesture <gesture>` | Eine Geste einmal abspielen: `wave`, `nod`, `shake`, `present`, `think`, `cheer`, `bow`, `welcome`, `clap`, `shrug` oder `surprise`. |
| `avatar.mood <mood>` | Der Figur eine bleibende [Stimmung](#stimmung) geben. |
| `avatar.say <text>` | Die Figur mit [Untertiteln](#sprechen) sprechen lassen. |
| `avatar.silence` | Das Sprechen beenden. |
| `avatar.voice.key` | Am Mac nach dem Schlüssel für die [Stimme](#stimme) fragen. |
| `avatar.effect <effect>` | Einen [Effekt](#effekte) einmal abspielen. |
| `avatar.move <x> <z>` | Zu einer Stelle gehen. Ein Raum kann den Bereich begrenzen. |
| `avatar.turn <yaw>` | Die Figur in Grad drehen. `0` blickt ins Publikum, `90` nach rechts. |
| `avatar.camera <shot>` | Bildausschnitt wählen: `auto`, `full`, `half`, `close`, `wide` oder `side`. |
| `avatar.use <addon>` | Eine installierte Figur oder einen Raum zeigen. Eingebaut sind `axo` und `construct`. |
| `avatar.prop.list` | Alle Requisiten mit kurzem Prompt, Funktionen, Werten und aufgestellten IDs lesen. |
| `avatar.prop.set <prop>` | Eine Requisite aufstellen oder verschieben. |
| `avatar.prop.call <prop> <function> <values>` | Eine Funktion einer Requisite aufrufen. |
| `avatar.prop.remove <prop>` | Eine Requisite von der Bühne nehmen. |
| `avatar.addon.list` | Installierte Figuren, Räume und Requisiten lesen, bei Figuren und Räumen mit Funktionen. |
| `avatar.addon.call <addon> <function> <values>` | Eine Funktion der Figur oder des Raums auf der Bühne aufrufen. |
| `avatar.addon.install <folder>` | Ein Add-on aus einem Ordner einspielen oder erneuern. |
| `avatar.addon.remove <addon>` | Ein Add-on von Bühne und Mac entfernen. |
| `avatar.picture` | Das aktuelle Bild als PNG speichern und den Pfad nennen. |
| `avatar.activate` | Das Bühnenfenster öffnen und nach vorn holen. |
| `avatar.reload` | Die Lua-Datei neu laden. |
| `avatar.quit` | HyprAvatar beenden. |

`accepted` bestätigt, dass die Bühne den neuen Zustand übernommen hat. Eine
Bewegung läuft danach noch. `stage` im Status meldet `loading`, `ready` oder
`failed`, den Grund nennt `stageError`.

### Kamera und Fenster

`auto` ist die Voreinstellung. Der Ausschnitt richtet sich nach der Größe der
Figur, nach Anzeige und Requisiten und nach der Form des Fensters. Kommt etwas dazu,
wächst es oder wandert es, zieht die Kamera weich nach. Kulissen von Räumen
zählen nicht mit. Alle anderen Ausschnitte bleiben bei der Figur und können die Anzeige
abschneiden. Während eines
[Vortrags](#vorträge) gleitet die Kamera langsam ein kleines Stück hin und her, vor
einem Foto oder Video steht sie still.

Du verschiebst das Fenster, indem du irgendwo auf der Bühne ziehst. Das geht
auch gekachelt ohne Titelzeile und ohne das Fenster vorher zu aktivieren.

### Neu laden und neu starten

HyprAvatar merkt sich die Szene mit Licht, Foto, Folie, Figur, Raum, Position, Kamera und
allen Requisiten samt ihren zuletzt gesetzten Werten. Nach einem Neustart oder
Neuladen steht alles wieder da. Gesten und Bewegungen laufen dabei nicht erneut
ab. `avatar.scene.reset` kehrt zur Szene aus der Lua-Datei zurück.

### Szene ändern

`avatar.scene.set` nimmt ein JSON-Objekt an. Angegebene Werte ändern sich,
alles andere bleibt. Ist ein Wert ungültig, ändert sich nichts.

```sh
hyprmacctl avatar scene set '{
  "backdrop": "#142f4d", "ambient": 0.4,
  "spots": [{ "id": "key", "x": -2, "z": 2.4, "color": "#ffe2bd", "beam": 0.4 }]
}'
```

| Feld | Bedeutung |
| --- | --- |
| `ambient` | Grundlicht von `0` bis `1.5`. |
| `backdrop` | Farbe von Wand und Boden, etwa `#142f4d`, oder `holodeck` für das leere Raster. Ein Foto verdeckt sie. Beim Wechsel zerbricht die alte Farbe, und die neue baut sich vor dem Holodeck auf. |
| `spots` | Bis zu drei Scheinwerfer. Eine bekannte `id` ändert den vorhandenen, eine neue fügt einen hinzu. |
| `removeSpots` | IDs der Scheinwerfer, die ausgehen sollen. |
| `duration` | Dauer des Übergangs von `0` bis `5` Sekunden. Ohne Angabe 1, bei neuer Farbe 2,4 Sekunden. |

Ein Scheinwerfer hat eine Position `x`, `y`, `z`, ein Ziel `targetX`,
`targetY`, `targetZ`, eine Farbe `color`, die Helligkeit `intensity`
(`0` bis `1`), den Öffnungswinkel `angle` (`12` bis `80` Grad) und den
sichtbaren Lichtkegel `beam` (`0` bis `1`). Positionen gelten in Metern vom
Bühnenmittelpunkt: `x` nach rechts, `y` nach oben, `z` zum Publikum. Zielt ein
Scheinwerfer auf die Mitte, geht er mit der Figur mit.

### Holodeck

HyprAvatar startet im leeren Holodeck: ein leuchtendes Raster auf Boden und
Rückwand, ohne jede Projektion. Ab und zu läuft ein Licht durch die Linien.

Das Holodeck steht immer. Farben, Fotos und Räume sind Projektionen davor. Endet eine,
zerbricht sie in Kacheln und stürzt ab, dahinter kommt das Holodeck zum Vorschein. Folgt
eine neue, baut sie sich danach vom Boden her auf. Die Rückwand steht 2,5 Meter hinter der
Mitte und rückt nur weiter weg, wenn die Figur ihren Platz zu weit hinten hat.

Mit der Lichtstimmung `holodeck` kehrst du jederzeit dorthin zurück, ein Foto
verschwindet dabei. Für eigenes Licht nimm das Raster als Hintergrund:

```sh
hyprmacctl avatar light holodeck
hyprmacctl avatar scene set '{ "backdrop": "holodeck", "ambient": 0.3 }'
```

### Foto als Hintergrund

Ein Foto füllt Wand und Boden hinter der Szene, ohne sich zu verzerren. Wähle im
Menü **Szene** den Eintrag **Foto als Hintergrund …** oder nenne den absoluten
Pfad:

```sh
hyprmacctl avatar photo set '{ "file": "/Users/me/Pictures/bay.jpg" }'
hyprmacctl avatar photo set '{ "x": 0.6, "y": 0.4, "zoom": 1.3 }'
hyprmacctl avatar photo remove
```

Der alte Hintergrund zerbricht und fällt, dann baut sich das Foto hinter einer Lichtlinie
vom Boden her auf. Figur und Requisiten bleiben dabei stehen.

| Feld | Bedeutung |
| --- | --- |
| `file` | Absoluter Pfad eines Bildes, etwa JPEG, PNG oder HEIC, oder eines Videos, etwa MP4 oder MOV. |
| `x`, `y` | Wichtigster Punkt des Fotos von links oben, `0` bis `1`. Er bleibt im Bild, wenn das Fenster etwas abschneidet. |
| `zoom` | Vergrößerung von `1` bis `4`. |
| `duration` | Dauer des Übergangs von `0` bis `5` Sekunden, ohne Angabe 2,4. |

Ein Video läuft in einer Schleife und ohne Ton. Am schönsten wirkt eines, dessen Ende
zum Anfang passt.

Ein anderer Ausschnitt desselben Fotos gleitet direkt an seinen Platz. Eine
neue Lichtstimmung behält das Foto und macht es heller oder dunkler. HyprAvatar
legt eine auf 4K verkleinerte Kopie in `~/.hypravatar/photos` ab und behält nur
die des aktuellen Fotos. Bei geschützten Ordnern wie **Downloads** fragt macOS
beim ersten Mal, ob HyprAvatar zugreifen darf.

Das Foto bleibt flach und bewegt sich bei einer Kamerafahrt nicht mit. Mit der
Kamera `auto` stehen alle nahe am unteren Rand. Am besten passt ein Bild mit
freiem Boden im Vordergrund. Ein Raum-Add-on mit eigener Rückwand verdeckt es.

### Präsentationsdisplay

Eine Glasplatte neben der Figur zeigt Folien, Diagramme und Screenshots in ihren
eigenen Farben. In einem hochkanten Fenster schwebt sie über der Figur. Wähle im
Menü **Szene** den Eintrag **Folie zeigen …** oder nenne den absoluten Pfad:

```sh
hyprmacctl avatar display set '{ "file": "/Users/me/Slides/sales.png" }'
hyprmacctl avatar display set '{ "zoom": 2, "point": { "x": 0.8, "y": 0.4, "width": 0.2, "height": 0.5 } }'
hyprmacctl avatar display set '{ "zoom": 1, "point": null }'
hyprmacctl avatar display remove
```

Die Figur wendet sich mit dem ganzen Körper der Anzeige zu, ihr Gesicht bleibt beim
Publikum. Sie schaut kurz zu jeder neuen Folie und weist mit dem Arm darauf, wenn sie nicht gerade eine Geste spielt. Mit `point` zeigt sie auf das Detail,
und eine Umrandung hebt es hervor. Das können auch Figuren aus Add-ons. Bei einer
Geste oder auf dem Weg zu einer anderen Stelle nimmt sie den Arm so lange zurück.

| Feld | Bedeutung |
| --- | --- |
| `file` | Absoluter Pfad eines Bildes, etwa PNG, JPEG oder HEIC, oder eines Videos, etwa MP4 oder MOV. |
| `loop` | `true` spielt ein Video immer wieder ab. |
| `card` | Statt eines Bildes eine [Karte](#karten) aus Text und Werten. |
| `focus` | Eintrag der Karte, auf den die Figur zeigt, ab `1`. `0` beendet das. |
| `shown` | Wie viele Einträge der Karte zu sehen sind. Ohne Angabe alle. |
| `point` | Mitte des Details mit `x` und `y` von links oben, `0` bis `1`. Mit `width` und `height` wird die Umrandung eckig, ohne sie ist sie rund. `null` nimmt sie weg. |
| `zoom` | Vergrößerung von `1` bis `6` um das Detail. |
| `side` | `left` oder `right`. Ohne Angabe öffnet sich die Anzeige dort, wo Requisiten weniger Platz einnehmen, und bleibt dann auf ihrer Seite. |
| `size` | `normal`, `large` oder `cinema`. Mit `large` wird die Anzeige zur Leinwand für [Vorträge](#vorträge). Mit `cinema` füllt sie fast das ganze Fenster, und die Figur steht klein davor. |
| `transition` | Wechsel zur nächsten Folie: `dissolve`, `wipe`, `slide` oder `cut`. Ohne Angabe `dissolve`. |

Ein Video läuft los, sobald es erscheint, und zeigt danach sein letztes Bild. Es
hat noch keinen Ton. In einem Vortrag mit `autoplay` wartet die Folie auf sein Ende.
Videos in H.264 sind sofort bereit, andere Formate wandelt HyprAvatar vorher in Full
HD um. Dauert das oder das Lesen vieler Bilder länger, bittet die Antwort um einen neuen
Versuch nach ein paar Sekunden.

Positionen gelten immer für die ganze Folie, auch wenn sie vergrößert ist. Eine
andere Folie beginnt ohne Detail und Vergrößerung. HyprAvatar legt eine auf 4K
verkleinerte Kopie in `~/.hypravatar/slides` ab und behält nur die der gezeigten
Folien. Hast du die Datei geändert, nenne sie noch einmal in `file`.

### Karten

Für eine Karte brauchst du kein Bild. Du schickst Text und Werte, die Bühne
zeichnet sie scharf und bewegt: Zeilen steigen auf, Listen erscheinen Punkt für
Punkt, Zahlen zählen hoch, Balken wachsen und Linien ziehen sich durch das Bild.

```sh
hyprmacctl avatar display set '{ "card": {
  "label": "Quartalsbericht", "title": "Umsatz je Quartal",
  "chart": { "kind": "bars", "unit": "Mio. €", "values": [
    { "label": "Q1", "value": 2.1 }, { "label": "Q2", "value": 2.6 }] },
  "text": "Das zweite Quartal lief besser." } }'
hyprmacctl avatar display set '{ "focus": 2 }'
```

| Feld | Bedeutung |
| --- | --- |
| `label` | Kurze Zeile über dem Titel. |
| `title` | Titel. Allein ergibt er eine Titelfolie. |
| `text` | Allein ein Zitat, mit Titel ein Absatz, unter anderem Inhalt eine Bildunterschrift. Zeilenumbrüche bleiben erhalten, wenn Platz ist. Beginnt bei einem Zitat die letzte Zeile mit `—`, steht dort klein, von wem es ist. |
| `lead` | Ein einleitender Satz zwischen Titel und Inhalt. |
| `items` | Nummerierte Liste mit bis zu 8 Punkten. Mit `"bullets": true` stehen Punkte statt Zahlen davor. |
| `number` | Eine große Zahl mit `value` und `unit`. |
| `chart` | Diagramm mit `kind`, `values` und `unit`: `bars` bis 12, `line` bis 31 oder `ring` bis 8 Werte. In der Mitte eines Rings steht außer bei Prozent die Summe, mit `focus` der Anteil. Eine kurze Einheit wie `%` oder `km` steht an jedem Betrag, eine längere einmal über dem Diagramm, bei mehr als acht Säulen auch die kurze. Eine lange Linie nennt den Betrag des letzten oder gewählten Punkts. Mit `series` zeigt es [mehrere Datenreihen](#mehrere-datenreihen). |
| `tiles` | Bis zu 6 Kacheln mit `label` und `value`, dazu `unit`, `trend`, `rating` und `history`. |
| `steps` | Bis zu 8 Arbeitsschritte mit `text`, `state` und `note`. |
| `columns` | Gegenüberstellung aus 2 oder 3 Spalten mit `title`, `items` und `rating`. |
| `table` | Tabelle mit bis zu 8 Zeilen in `rows` und 6 Spalten, dazu Überschriften in `columns`. Zahlen stehen rechtsbündig. |
| `flow` | [Ablauf oder Architektur](#abläufe-und-architektur) aus bis zu 12 Kästen in `nodes` und Pfeilen in `links`. |
| `timeline` | [Zeitstrahl oder Projektplan](#zeitstrahl-und-projektplan) aus bis zu 10 `entries` mit Datum. |
| `code` | Quelltext mit bis zu 20 Zeilen, farbig hervorgehoben. |
| `timer` | Countdown über `seconds`, höchstens 24 Stunden. |
| `pictures` | 2 bis 4 Bilder nebeneinander, etwa Vorher und Nachher. Jedes ist ein absoluter Pfad oder ein Objekt aus `file` und `label`. |
| `picture` | Absoluter Pfad eines Bildes, das rechts neben den übrigen Teilen steht. |
| `qr` | Link oder Text bis 500 Zeichen als QR-Code, neben den übrigen Teilen oder allein. |
| `accent` | Farbe, etwa `#46d6ff`. |

Eine Karte enthält höchstens eines von `items`, `number`, `chart`, `tiles`, `steps`,
`columns`, `table`, `flow`, `timeline`, `code`, `timer` und `pictures`, dazu entweder
`picture` oder `qr`.
Neben `pictures` ist dafür kein Platz. Mit `focus`
zeigt die Figur auf einen Eintrag, etwa einen Punkt, eine Kachel oder eine Codezeile,
die anderen treten zurück. Mit `"shown": 1`, dann `2` und so weiter deckst du sie beim
Erzählen auf.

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

**Live-Werte:** Schickst du dieselbe Karte mit anderen Werten, gleiten Zahlen, Balken
und Kurven an ihre neue Stelle, Arbeitsschritte haken sich ab, und Kästen wechseln ihre Farbe. Auch `text` darf
sich dabei ändern, etwa für die Uhrzeit. Titel und Beschriftungen bleiben gleich,
sonst beginnt eine neue Karte.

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

- `state` ist `open`, `active`, `done` oder `failed`, ohne Angabe `open`.
- `rating` färbt mit `good`, `warning` oder `bad`. In Spalten bekommt jeder Punkt das
  passende Zeichen. Ein Punkt aus `text` und `rating` hat seine eigene Bewertung.
- `trend` ist die Veränderung und bekommt einen Pfeil. `history` zeichnet 2 bis 24
  frühere Werte als kleine Kurve, der älteste zuerst.

#### Mehrere Datenreihen

Balken und Linien vergleichen bis zu 5 Reihen, etwa zwei Jahre oder mehrere Regionen.
`series` nennt ihre Namen, und jeder Eintrag hat statt `value` in `values` eine Zahl je Reihe:

```sh
hyprmacctl avatar display set '{ "card": { "title": "Umsatz je Region", "chart": {
  "kind": "bars", "unit": "Mio. €", "series": ["Nord", "Süd"], "stacked": true, "values": [
    { "label": "Q1", "values": [2.1, 1.4] }, { "label": "Q2", "values": [2.6, 1.2] },
    { "label": "Q3", "values": [2.4, 1.9] }, { "label": "Q4", "values": [4.3, 2.2] }] } } }'
```

Ohne `stacked` stehen die Balken nebeneinander, mit `"stacked": true` übereinander und mit
ihrer Summe. Linien werden damit zu gestapelten Flächen. Über dem Diagramm stehen die Namen
in ihren Farben. Mit `focus` wählst du einen Eintrag, dann nennt jeder Name auch seinen
Betrag. Gestapelte Werte beginnen bei 0, und ein Ring hat nur eine Reihe.

#### Abläufe und Architektur

`flow` zeichnet Kästen mit Pfeilen, etwa für einen Prozess, eine Entscheidung, ein
Organigramm oder die Architektur eines Systems. Du nennst nur, was wohin führt. Die Bühne
ordnet alles so an, dass die Schrift möglichst groß bleibt.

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

| Feld | Bedeutung |
| --- | --- |
| `nodes` | Bis zu 12 Kästen, am besten nicht mehr als 8. Ein Kasten ist ein Text oder ein Objekt aus `text`, `id`, `note`, `shape` und `rating`. |
| `links` | Bis zu 24 Pfeile mit `from` und `to`, dazu `text` und `active`. Fehlt `links`, führt jeder Kasten zum nächsten. |
| `id` | Kurzer Name für die Pfeile. Ohne `id` gilt der Text des Kastens. |
| `note` | Kleine Zeile unter dem Text, etwa eine Technik oder eine Dauer. |
| `shape` | `box`, `round` für Anfang und Ende, `decision` für eine Frage oder `store` für einen Datenspeicher. |
| `rating` | Färbt den Kasten mit `good`, `warning` oder `bad`. |
| `active` | `true` lässt Licht den Pfeil entlanglaufen. |

Die Kästen erscheinen in der Reihenfolge von `nodes`, ein Pfeil kommt mit seinem zweiten
Kasten. Mit `shown` und `focus` erklärst du sie nacheinander. Schickst du die Karte mit
anderen Werten in `note`, `rating` oder `active`, bleibt alles an seinem Platz. So zeigt
ein Architekturbild auch, wo es gerade klemmt.

Statt des Objekts nimmt `flow` auch ein `flowchart` in der Schreibweise von
[Mermaid](https://mermaid.js.org/syntax/flowchart.html). Richtung, Farben und Gruppen darin
haben keine Wirkung, `note`, `rating` und `active` gibt es nur im Objekt.

#### Zeitstrahl und Projektplan

`timeline` zeigt bis zu 10 Einträge mit Datum. Haben alle nur einen Anfang, stehen sie als
Ereignisse auf einer Linie, etwa für eine Geschichte oder einen Fahrplan. Sobald ein
Eintrag mit `to` ein Ende hat, wird daraus ein Projektplan mit einem Balken je Zeitraum.
Einträge ohne `to` sind darin Meilensteine:

```sh
hyprmacctl avatar display set '{ "card": { "title": "Der Umzug", "timeline": {
  "today": "2026-03-10", "entries": [
    { "text": "Planung", "from": "2026-01-12", "to": "2026-02-13", "state": "done" },
    { "text": "Umzug der Daten", "from": "2026-02", "to": "2026-04", "state": "active" },
    { "text": "Alles läuft", "from": "2026-05-04", "state": "open", "note": "Feiern!" }] } } }'
```

| Feld | Bedeutung |
| --- | --- |
| `text` | Name des Eintrags. |
| `from` | Ein Tag wie `2026-03-14`, ein Monat wie `2026-03` oder ein Jahr wie `2026`. |
| `to` | Letzter Tag, Monat oder letztes Jahr eines Zeitraums, in derselben Schreibweise. |
| `state` | Färbt den Eintrag als `open`, `active`, `done` oder `failed`. |
| `note` | Kurze Bemerkung, etwa ein Ort oder eine Dauer. |
| `today` | Neben `entries`: Eine Marke zeigt dieses Datum als heute. |

Ereignisse stehen in der Reihenfolge ihrer Daten. Liegen sie dicht beieinander, rücken sie
auseinander, bis alle Texte Platz haben. Die Zeilen eines Plans behalten deine Reihenfolge.
Schickst du die Karte mit anderen Daten, Zuständen oder einem neuen `today`, gleiten Balken
und Marke an ihren neuen Platz.

#### Countdown

Ein Countdown läuft weiter, während du anderes auf der Bühne änderst, auch über
einen Neustart hinweg. Am Ende leuchtet er auf, und eine Welle läuft durch das Raster.
In einem Vortrag mit `autoplay` wartet die Folie, bis er abgelaufen ist.

### Vorträge

Ein Vortrag ist eine Reihe von Folien auf einer großen Anzeige. Am einfachsten
nimmst du ein PDF, etwa aus Keynote oder PowerPoint: Wähle im Menü **Szene** den
Eintrag **Vortrag öffnen …** oder nenne den absoluten Pfad. Jede Seite wird eine
Folie. Eine Linie unter der Anzeige zeigt, wie weit du bist.

```sh
hyprmacctl avatar deck open '{ "file": "/Users/me/Slides/talk.pdf" }'
hyprmacctl avatar deck go next
hyprmacctl avatar deck go 7
hyprmacctl avatar deck close
```

`next` und `previous` blättern, `first`, `last` oder eine Zahl springen.

`close` räumt die Bühne auf: Alles, was die Folien an Licht, Kamera, Figur, Requisiten und
Hinweisen verändert haben, ist wieder wie vor dem Vortrag. Was du währenddessen selbst
änderst, bleibt. Auch ein neuer Vortrag beginnt auf der aufgeräumten Bühne.

#### Vorträge aus Markdown

Du kannst einen Vortrag auch als Text schreiben und die Datei genauso öffnen:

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

| Markdown | Auf der Bühne |
| --- | --- |
| Überschrift oder `---` | Beginnt eine Folie. Die Überschrift ist ihr Titel. |
| Absatz oder Zitat | Text der Karte. Vor einer Liste, einer Tabelle oder Quelltext steht er darüber, danach darunter. |
| Text zwischen zwei Listen | Meldet einen Fehler. Rücke die Punkte unter eigene Punkte ein oder beginne eine neue Folie. |
| Neuer Absatz, `<br>`, zwei Leerzeichen am Zeilenende | Neue Zeile. |
| Liste mit `-` oder Zahlen | Alle Punkte auf einmal, mit Zahlen nur bei einer nummerierten Liste. |
| Liste mit `*` | Die Punkte erscheinen mit `next` nacheinander. |
| Eingerückte Punkte | Haben 2 oder 3 Punkte mit `-` oder `*` alle eigene Unterpunkte, stehen sie als Spalten nebeneinander. Sonst folgen die Unterpunkte in derselben Zeile. |
| `- [x]` und `- [ ]` | Erledigte und offene Schritte. |
| Tabelle, Codeblock | Tabelle und Quelltext auf der Karte. |
| `![](bild.png)` | Allein füllt das Bild oder Video die Anzeige, sonst steht das Bild auf der Karte neben dem Text. Der Pfad gilt ab dem Ordner der Datei. |
| Mehrere Bilder | 2 bis 4 stehen nebeneinander. Der Text in `![Vorher](a.png)` ist die Beschriftung. |
| Codeblock `mermaid` | Ein `flowchart` wird als [Ablauf](#abläufe-und-architektur) gezeichnet, andere Diagramme erscheinen als Quelltext. |
| `<!-- Text -->` | Notizen für dich. |
| `<!-- say: Text -->` | Diesen Text [spricht](#sprechen) die Figur. |
| Codeblock `slide` | Alle weiteren Felder einer Folie als JSON, etwa Gesten, Effekte und `commands`. |

Zwischen zwei `---` am Anfang der Datei stehen Angaben für den ganzen Vortrag, je
Zeile eine: `size`, `side`, `transition`, `autoplay`, `loop` und `seconds`. `title`,
`author` und `date` dürfen dort auch stehen und haben keine Wirkung. Eine Karte zeigt
nur einen Inhalt, also etwa eine Liste oder eine Tabelle. Auf eine Folie passen bis zu
8 Punkte mit je 160 Zeichen, 8 Schritte mit je 100 Zeichen, 8 Tabellenzeilen mit
6 Spalten, 20 Zeilen Quelltext oder 500 Zeichen Text. Bilder müssen auf diesem Mac
liegen. Passt etwas nicht, nennt die Antwort die betroffenen Folien. Ein
Beispiel zum Abwandeln ist [`Examples/avatar-talk.md`](../Examples/avatar-talk.md).

#### Eigene Folien

Für volle Kontrolle übergibst du eine Liste. Jede Folie hat die Felder des
[Präsentationsdisplays](#präsentationsdisplay):

```sh
hyprmacctl avatar deck open '{ "transition": "slide", "slides": [
  { "card": { "label": "Willkommen", "title": "Unser Jahr" }, "notes": "Alle begrüßen.", "gesture": "wave" },
  { "card": { "title": "Drei Ziele", "items": ["Messen", "Verstehen", "Handeln"] }, "shown": 1 },
  { "file": "/Users/me/Slides/sales.png", "notes": "Erst das ganze Bild zeigen." },
  { "point": { "x": 0.8, "y": 0.4 }, "zoom": 2, "notes": "Dann das vierte Quartal." }] }'
```

| Feld | Bedeutung |
| --- | --- |
| `file` | Absoluter Pfad eines PDF mit bis zu 200 Seiten, einer Markdown-Datei oder einer JSON-Datei mit diesen Feldern. |
| `slides` | Statt einer Datei bis zu 200 Folien. |
| `notes` | Je Folie der Text, den du sagen willst. Die Bühne zeigt ihn nicht, `avatar.deck.go` gibt ihn zurück. |
| `gesture`, `effect` | Je Folie eine Geste und ein [Effekt](#effekte), die beim Erscheinen einmal laufen. |
| `say` | Je Folie der Text, den die Figur beim Erscheinen [spricht](#sprechen). |
| `commands` | Je Folie bis zu 12 Bühnenbefehle, die beim Erscheinen laufen. |
| `autoplay` | `true` blättert von selbst weiter. |
| `slide` | Nummer der Folie, mit der es losgeht, etwa um nach einer Korrektur weiterzumachen. Licht, Kamera und Requisiten stehen dann so, wie die Folien davor sie hinterlassen. |
| `loop` | `true` beginnt nach der letzten Folie von vorn, etwa für einen Messestand. |
| `seconds` | Dauer einer Folie beim Ablauf von selbst, 0,5 bis 600. Gilt für alle Folien ohne `say`, Countdown und Video und lässt sich je Folie setzen. Punkte, die nacheinander erscheinen, teilen sich die Zeit. |
| `size` | `normal`, `large` oder `cinema`. Ohne Angabe `large`. Eine Folie kann für sich eine andere Größe haben. |
| `side`, `transition` | Wie beim Präsentationsdisplay, für alle Folien ohne eigene Angabe. |

- Beginnt eine Karte mit `"shown": 1`, deckt `next` erst ihre übrigen Einträge auf.
  Die Figur zeigt dabei auf den neuen Eintrag.
- Eine Folie ohne `file` und `card` setzt die vorige fort, etwa mit einem Detail.
- Mit `avatar.display.set` schiebst du etwas ein, mit `avatar.display.remove`
  blendest du die Anzeige aus. `next` macht danach im Vortrag weiter.

Mit `commands` führt eine Folie Regie: Licht, Szene, Kamera, Wege, Gesten, Stimmung,
Effekte, Figuren, Räume, Requisiten und [Hinweise](#hinweise). Jeder Befehl ist eine Liste aus Name und Werten:

```sh
hyprmacctl avatar deck open '{ "slides": [
  { "card": { "title": "Guten Abend" }, "commands": [["avatar.light", "stage"], ["avatar.gesture", "bow"]] },
  { "card": { "number": { "value": 1000, "unit": "Gäste" } }, "effect": "fireworks",
    "commands": [["avatar.light", "holodeck"], ["avatar.move", -0.4, 0.6]] }] }'
```

Klappt ein Befehl nicht, etwa weil eine Requisite fehlt, geht der Vortrag trotzdem
weiter. Schon beim Öffnen probiert HyprAvatar alle Befehle auf einer Kopie der Szene
und nennt in `problems`, was nicht klappen wird. Blätterst du zurück oder springst du,
steht die Bühne wieder so da, wie sie zu der Folie gehört. Gesten, Effekte und Hinweise
übersprungener Folien bleiben aus.

Mit `autoplay` läuft der Vortrag ohne dich. Eine Folie bleibt so lange stehen, wie
die Figur spricht. Ohne `say` und `seconds` richtet sich die Dauer nach der Zahl der
Einträge:

```sh
hyprmacctl avatar deck open '{ "autoplay": true, "seconds": 6, "slides": [
  { "card": { "title": "Unser Jahr" }, "say": "Willkommen! Hier ist unser Jahr in einer Minute.", "gesture": "wave" },
  { "card": { "title": "Drei Ziele", "items": ["Messen", "Verstehen", "Handeln"] }, "shown": 1 },
  { "card": { "title": "Eure Bewertung", "number": { "value": 4.8, "unit": "Sterne" } }, "say": "Und so zufrieden seid ihr.", "effect": "sparkle" }] }'
hyprmacctl avatar deck go pause
hyprmacctl avatar deck go play
```

Eine fertige Show von einer Minute zum Ansehen und Abwandeln liegt in
[`Examples/avatar-show.json`](../Examples/avatar-show.json). Du öffnest sie im
Menü, mit `file` oder so:

```sh
hyprmacctl avatar deck open "$(cat Examples/avatar-show.json)"
```

`playing` in der Antwort zeigt, dass der Vortrag läuft, `seconds` beim Öffnen nennt seine
Länge. Fünf Sekunden nach der letzten Folie endet er von selbst und räumt die Bühne auf.
Mit `pause` bleibt er stehen, ebenso nach einem Neustart. Mit `"loop": true` beginnt er
stattdessen von vorn und läuft, bis du ihn anhältst. Blätterst du selbst, läuft er von dort
weiter. `play` auf der letzten Folie startet den Vortrag noch einmal.

Die Antwort nennt mit `slide`, `of` und `notes` die Stelle im Vortrag, ebenso
`scene.deck` in `avatar.status`. Deckt eine Folie ihre Einträge nacheinander auf, kommen
`step` und `steps` dazu. `last` steht dabei, wenn nichts mehr folgt. Der Vortrag übersteht einen Neustart. Die
Tasten legst du in der [Konfiguration](#lua-konfiguration) von HyprAvatar fest:

```lua
bind("right", "avatar.deck.go", "next")
bind("pagedown", "avatar.deck.go", "next")
```

Im Bühnenfenster gehen auch Tasten ohne Zusatztaste. `pagedown` und `pageup`
senden die meisten Presenter-Klicker.

### Film

`avatar.film.export` macht aus einem Vortrag ein MP4 mit Bild und Ton (H.264 und AAC):

```sh
hyprmacctl avatar film export '{ "file": "/Users/me/Movies/jahr.mp4" }'
hyprmacctl avatar film export '{ "file": "/Users/me/Movies/hochformat.mp4", "width": 1080, "height": 1920, "fps": 60,
  "deck": { "file": "/Users/me/Slides/jahr.md" } }'
hyprmacctl avatar status
hyprmacctl avatar film cancel
```

| Feld | Bedeutung |
| --- | --- |
| `file` | Absoluter Pfad der neuen Datei mit der Endung `.mp4`. Der Ordner muss schon da sein. |
| `deck` | Ein Vortrag mit den Feldern von `avatar.deck.open`. Ohne Angabe wird der offene Vortrag von der ersten Folie an gefilmt. |
| `width`, `height` | Größe in Bildpunkten, gerade Zahlen von 240 bis 3840. Ohne Angabe 1920 × 1080. |
| `fps` | Bilder je Sekunde, 12 bis 60. Ohne Angabe 30. |
| `replace` | `true` ersetzt eine vorhandene Datei. Sonst lehnt HyprAvatar den Auftrag ab. |

Der Film entsteht auf einer eigenen Bühne im Hintergrund, die kein Fenster hat. Die sichtbare
Bühne kannst du währenddessen weiter benutzen. Der Befehl antwortet sofort und nennt mit
`seconds` die Länge und in `problems`, welche Befehle der Folien nicht klappen werden.
`film` in `avatar.status` zeigt danach `state` (`running`, `done`, `failed` oder `cancelled`),
`progress` von 0 bis 1, `file` und bei einem Fehler `error`. Am Ende erscheint ein Hinweis auf
der Bühne. Erst dann liegt die Datei an ihrem Platz.

- Der Vortrag läuft im Film immer von selbst, auch ohne `autoplay`, und nur einmal, auch
  mit `loop`. Wie lange eine Folie steht, richtet sich nach denselben Regeln wie live.
- Der Film beginnt mit dem Raum, dem Licht und den Requisiten, die vor dem Vortrag auf der
  Bühne standen. Offene Hinweise kommen nicht hinein. Er endet mit der letzten Folie.
- Mit einer [Stimme](#stimme) wartet der Export, bis alle Sätze da sind. Fehlt einer, bricht
  er mit dem Grund ab. Ohne Stimme bekommt der Film eine stumme Tonspur.
- Videos auf dem Display laufen mit, aber wie auf der Bühne ohne Ton.
- Es entsteht immer nur ein Film. Beendest du die App, geht der halbe verloren.

Auf einem Apple-Silicon-Mac dauert der Export in 1920 × 1080 mit 30 Bildern je Sekunde etwa
halb so lange wie der Vortrag. Im Menü findest du ihn unter **Szene → Als Film exportieren…**.

### Sprechen

Die Figur spricht mit Lippenbewegung und kleinen Gesten. Der Text erscheint Satz für
Satz als Untertitel, das aktuelle Wort leuchtet auf. Mit einer [Stimme](#stimme) spricht
sie laut, Lippen und Untertitel folgen dann dem Ton.

```sh
hyprmacctl avatar say 'Hallo zusammen! Heute zeige ich euch drei Dinge.'
hyprmacctl avatar silence
```

`avatar.say` nimmt bis zu 4.000 Zeichen und nennt mit `seconds` die Dauer. Ein neuer
Text löst den alten ab. Währenddessen kannst du Gesten, Folien und Effekte abspielen.

### Stimme

Die Figur spricht mit Google Cloud Text-to-Speech. Du brauchst dafür ein eigenes
Google-Cloud-Projekt, in dem die Text-to-Speech API aktiv ist, und einen API-Schlüssel.
Beschränke ihn in der Google-Konsole auf diese eine API.

1. Wähle im Menü **HyprAvatar → Schlüssel für die Stimme …** oder rufe
   `hyprmacctl avatar voice key` auf.
2. Füge den Schlüssel ein. Er bleibt im Schlüsselbund dieses Macs. Einen Befehl, der ihn
   entgegennimmt, gibt es absichtlich nicht.
3. Die Figur stellt sich mit ihrer Stimme vor. Klappt das nicht, nennt ein Hinweis den Grund.

Ohne Angabe spricht Chirp 3 HD „Kore“ in der Sprache der App. Eine andere
[Stimme](https://docs.cloud.google.com/text-to-speech/docs/chirp3-hd) wählst du in der
[Konfiguration](#lua-konfiguration), `off` schaltet den Ton aus:

```lua
option("voice", "de-DE-Chirp3-HD-Puck")
```

**Alles, was die Figur sagt, geht an Google und kann Geld kosten.** Jeder Satz wird nur
einmal geholt, solange HyprAvatar läuft. Ein Vortrag holt beim Öffnen die Sätze aller
Folien, damit später nichts stockt. Dauert das länger als vier Sekunden, bittet die Antwort
darum, denselben Befehl gleich noch einmal zu senden. Fällt die Stimme aus, spricht die
Figur stumm mit Untertiteln weiter, und `avatar.status` nennt unter `voice` den Fehler.

Google nennt nicht, wann welches Wort fällt. Deshalb hört macOS jeden Satz einmal auf
deinem Mac ab, bevor die Figur ihn spricht. Untertitel und Lippen folgen dann den echten
Wörtern und Pausen. Der Ton wartet darauf höchstens eine halbe Sekunde. Auf einem
langsameren Mac oder ohne passendes Apple-Sprachmodell schätzt HyprAvatar die Zeit der
Wörter aus ihrer Länge. Das Sprachmodell lädst du zum Beispiel mit
[HyprVoice](HyprVoice.md) herunter.

### Stimmung

Eine Stimmung verändert Gesicht und Haltung, bis eine andere folgt. Gesten und
Sprechen laufen darüber weiter. `neutral` beendet sie.

```sh
hyprmacctl avatar mood happy
```

Zur Wahl stehen `neutral`, `happy`, `curious`, `serious`, `sad` und `sleepy`. In einem
Vortrag gehört die Stimmung in `commands`, etwa `["avatar.mood", "serious"]`.

Wartet die Figur, verlagert sie ab und zu ihr Gewicht, sieht sich um oder legt
den Kopf schief. Beim Sprechen, Gehen und bei Gesten lässt sie das sein.

Hat Axo mehrere Minuten nichts zu tun, geht die Figur los: Sie schlendert über die Bühne,
denkt nach und setzt sich für eine Weile auf einen Würfel aus Licht. Danach kommt sie an ihren
Platz zurück und begrüßt dich mit einem Lächeln. Um Requisiten geht sie herum, und in einem
Raum bleibt sie in dessen Grenzen. Jede Änderung an der Szene ruft sie zurück. Solange sie
spricht oder eine Anzeige oder ein Hinweis zu sehen ist, bleibt sie da, ebenso bei jedem
anderen Bildausschnitt als `auto`.

Andere Figuren bringen ihren eigenen [Zeitvertreib](AvatarAddons.md#zeitvertreib) mit oder
bleiben an ihrem Platz.

### Effekte

Effekte setzen einen Höhepunkt. Jeder läuft einmal für einige Sekunden, auch
mehrere gleichzeitig, und passt sich dem Bildausschnitt an.

```sh
hyprmacctl avatar effect confetti
```

| Effekt | Wirkung |
| --- | --- |
| `confetti` | Zwei Kanonen schießen Papier ins Bild, das langsam herabflattert. |
| `fireworks` | Raketen steigen auf, der Raum wird dunkler. |
| `sparkle` | Licht steigt um die Figur herum auf. Gut für einen Auftritt. |
| `pulse` | Drei Wellen laufen von der Figur durch das Raster. Vor einer Farbe oder einem Foto scheint es dabei kurz durch. Ein Raum-Add-on verdeckt sie. |
| `spotlight` | Das Licht geht aus, zwei Scheinwerfer suchen die Figur und finden sie. |
| `beam` | Die Figur verschwindet in einem Lichtstrahl und kommt daraus zurück, etwa für ihren Auftritt. |
| `snow` | Es schneit durch das ganze Bild. Die Flocken bleiben kurz am Boden liegen und schmelzen. |

Papier, Funken und Flocken sind vor der Anzeige fast durchsichtig, die Folie
bleibt lesbar.

### Hinweise

Hinweise schweben vor der Bühne und bleiben bei jeder Kamera gleich groß. Sie
schwenken von der Seite herein und stapeln sich. Die Kamera macht Platz, damit sie
nichts verdecken. Neben Anzeige und Requisiten stehen der dritte und vierte dafür auf der
anderen Seite. In einem hohen, schmalen Fenster stehen alle untereinander. Im Holodeck
läuft dabei eine Welle in ihrer Farbe durch das Raster. Die Figur wirft einen Blick auf
jeden neuen, und ihre Miene passt für einen Moment dazu: Sie freut sich über einen
Erfolg und ist bei einem Fehler betrübt. Ändert ein Hinweis seine Art, meldet er sich
ebenso.

```sh
hyprmacctl avatar notice set '{ "title": "Tee ist fertig", "kind": "reminder" }'
hyprmacctl avatar notice set '{ "id": "upload", "title": "Upload", "text": "3 von 5 Dateien", "progress": 0.6 }'
hyprmacctl avatar notice set '{ "id": "upload", "text": "Fertig", "progress": 1, "kind": "success" }'
hyprmacctl avatar notice remove upload
```

| Feld | Bedeutung |
| --- | --- |
| `title` | Wenige Worte. Nur bei einem neuen Hinweis nötig. |
| `text` | Eine oder zwei kurze Zeilen. Längere Texte werden kleiner. |
| `kind` | `info`, `success`, `warning`, `error`, `reminder` oder `message`. Bestimmt Farbe und Zeichen. |
| `progress` | Balken von `0` bis `1`. Der Hinweis bleibt, bis er voll ist. |
| `seconds` | Dauer, ohne Angabe 8 Sekunden. `0` lässt ihn stehen. Der Ring um das Zeichen zeigt, wie viel davon noch bleibt. |
| `id` | Dieselbe ID ändert einen sichtbaren Hinweis. Ohne Angabe vergibt HyprAvatar eine und nennt sie in `notice`. |

Es sind höchstens vier Hinweise gleichzeitig zu sehen, ein weiterer verdrängt den
ältesten. Fehler bleiben dabei am längsten. Nach einem Neustart kommen sie nicht wieder.

#### Hinweise von Programmen

Zwei Skripte in [Examples](../Examples) melden sich auf der Bühne. Beide brauchen
`hyprmacctl` im Suchpfad. Läuft HyprAvatar nicht, bleibt der Hinweis einfach aus.

[avatar-run.sh](../Examples/avatar-run.sh) führt einen Befehl aus und zeigt danach, ob er
geklappt hat und wie lange er gedauert hat:

```sh
Examples/avatar-run.sh swift build
```

[avatar-claude-hook.sh](../Examples/avatar-claude-hook.sh) zeigt, wenn Claude Code auf dich
wartet oder fertig ist. Jede Sitzung hat einen eigenen Hinweis mit dem Namen ihres Ordners.
Trage das Skript mit seinem ganzen Pfad in `~/.claude/settings.json` ein:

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

Ein Add-on ist eine Figur, ein Raum oder eine Requisite. Im Repository liegen
drei [Beispiele](../Examples/avatar-addons): ein Glücksrad, ein Blechroboter und
eine Galerie. Wähle im Menü **Add-ons** den Eintrag **Add-on installieren …**
oder nenne den absoluten Pfad des Ordners:

```sh
hyprmacctl avatar addon install "$PWD/Examples/avatar-addons/lucky-wheel"
hyprmacctl avatar prop set '{ "id": "lucky-wheel" }'
hyprmacctl avatar prop call lucky-wheel spin '{ "field": 3 }'
```

Ein neues Add-on bestätigst du einmal am Mac. Kommen inzwischen weitere dazu, fragt
HyprAvatar danach für alle zusammen. Spätere Versionen derselben ID
gelten danach ohne Rückfrage. Add-ons führen eigenen Code aus, erreichen aber
weder das Netz noch deine Dateien. Sie liegen in `~/.hypravatar/addons`.

`avatar.prop.set` nimmt ein JSON-Objekt mit `id`, `addon`, `x`, `y`, `z`, `yaw`
und `scale` an. Ohne `addon` gilt die `id` als Name des Add-ons. Dieselbe
Requisite kann unter verschiedenen IDs mehrfach auf der Bühne stehen.

Ohne `x` und `z` sucht sich eine neue Requisite selbst einen freien Platz neben der Figur:
Sie steckt in keiner anderen, verdeckt keine und bleibt in kleinen Räumen innerhalb der
Wände. Öffnet sich dort später die Anzeige, macht sie ihr Platz. Eine Position, die du
selbst angibst, bleibt immer. Stehen dabei zwei Dinge ineinander, nennt `avatar.status` sie
unter `overlaps`.

Requisiten kommen und gehen in einem Lichtstrahl, ebenso wechseln Figuren. Räume bauen sich vor dem
[Holodeck](#holodeck) auf und zerbrechen, wenn sie gehen. Ein Wechsel beginnt erst, wenn
das Neue vollständig geladen ist. Bis dahin bleibt das Alte stehen, das Bild läuft weiter und
unten rechts zeigen kleine Kacheln, dass etwas unterwegs ist. Ein großer Raum braucht ein paar
Sekunden. Beim allerersten Mal dauert es länger, danach hat macOS seine Shader gespeichert.

Auch Figuren und Räume können eigene Funktionen haben, etwa besondere Gesten. Sie
gelten, solange die Figur oder der Raum auf der Bühne ist:

```sh
hyprmacctl avatar use tin-robot
hyprmacctl avatar addon call tin-robot glow '{ "level": 0.2 }'
```

### Requisiten für Agents

Der MCP-Server sagt dem Modell beim Verbinden, dass es Requisiten gibt.
`avatar_prop_list` stellt dann jede mit einem kurzen Prompt vor und beschreibt
ihre Funktionen mit allen Werten und Grenzen. Für Figuren und Räume tut das
`avatar_addon_list`. So bleiben es immer dieselben
wenigen Werkzeuge, auch bei vielen Requisiten.

Wie ein Agent eigene Add-ons baut, steht in der
[Anleitung für Add-ons](AvatarAddons.md). Er findet sie auch über die
Agents-Seite, `agents.json` und `llms.txt`.

## Lua-Konfiguration

Die eigene Datei ist `~/.config/hypravatar/config.lua`. Kopiere die
[Vorlage](../Examples/avatar.lua) dorthin. Änderungen gelten beim Speichern.
Enthält die Datei einen Fehler, bleibt die letzte gültige Konfiguration aktiv
und `avatar.status` nennt den Grund unter `configError`.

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

`light` legt eine eigene Lichtstimmung mit denselben Feldern wie
`avatar.scene.set` an oder ersetzt eine der eingebauten: `holodeck`, `day`, `studio`,
`evening`, `stage` und `night`. Sie erscheint im Menü, im Status und ist über
`avatar.light` wählbar. Ist sie gerade zu sehen, zeigt die Bühne jede
gespeicherte Änderung sofort.

Installierte Add-ons stehen mit `option("avatar", "tin-robot")`,
`option("room", "gallery")` und `prop("lucky-wheel", { x = 1.2 })` schon in der
ersten Szene bereit. Sie gilt beim ersten Start und nach `avatar.scene.reset`.

Ein einfaches `bind` gilt nur im aktiven Bühnenfenster. Mit `{ global = … }`
gilt das Kürzel in jeder App, solange HyprAvatar läuft. Ohne `bind` bleiben
alle Tasten frei.

Verwendest du HyprMac, kannst du dieselben Befehle auch in
`~/.config/hyprmac/config.lua` [belegen](Lua.md#hypravatar). `avatar.activate`
startet dort die App, falls sie noch nicht läuft. Vergib jedes globale Kürzel
nur in einer der beiden Dateien.

## Aufbau

Der Swift-Teil besitzt den gesamten Zustand. `HyprAvatarControl` enthält die
Befehle, die Szene mit ihren Grenzwerten und das daraus erzeugte MCP-Schema.
`HyprAvatarApp` verwaltet Konfiguration, Socket und Fenster. Nach jeder
Änderung erhält die Bühne den vollständigen Zustand und zeichnet ihn nur.

Die Bühne in `AvatarStage/` nutzt [Three.js](https://threejs.org) in WebKit.
Sie wird aus dem App-Bundle über ein eigenes URL-Schema geladen und hat
keinen Zugriff auf Netz oder Dateien. Add-ons laufen in derselben Seite unter
denselben Regeln. `AddonDesk` prüft und kopiert sie, die Bühne lädt nur ihre
Module. Jedes Bild folgt allein aus Zustand und
Uhrzeit. Deshalb erzeugt derselbe Code auch einen Film Bild für Bild: `Director` spielt den
Vortrag mit einer Filmuhr vorab durch, eine zweite Bühne ohne Fenster zeichnet und
komprimiert die Bilder, `FilmFile` legt sie mit dem Ton in das MP4.

```sh
bash scripts/check-avatar-stage.sh
```

Der Befehl testet die Bühne, bündelt sie und lässt WebKit sie mit den
Beispiel-Add-ons ohne Fenster rendern. Er filmt auch kurze Vorträge und liest die Dateien wieder ein. `swift test` prüft Szene, Konfiguration und Socket. Beide
öffnen kein Fenster.

## Noch offen

- Updates und Aufnahme in die gemeinsame DMG
