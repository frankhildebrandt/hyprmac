# HyprAvatar

HyprAvatar ist eine Bühne für Vorträge, Hinweise und kleine Shows. **Axo**, ein
Axolotl im Hoodie, steht im Holodeck, spricht mit Untertiteln, zeigt auf Folien und
Diagramme und reagiert auf das, was passiert. Du oder dein Agent steuern alles über MCP,
CLI, Lua oder das App-Menü.

![Axo zeigt auf ein Liniendiagramm, oben links steht ein Hinweis](../assets/avatar-stage.jpg)

- [Zeigen](AvatarTalks.md#präsentationsdisplay): Bilder, Videos und gezeichnete [Karten](AvatarTalks.md#karten) mit
  Listen, Zahlen, Diagrammen, Abläufen, Tabellen oder Quelltext
- [Vortragen](AvatarTalks.md#vorträge): PDF, Markdown oder eigene Folien, auch von selbst mit
  [Sprache](AvatarTalks.md#sprechen) und Regie
- [Filmen](AvatarTalks.md#film): einen Vortrag als MP4 mit Ton speichern
- [Folien weitergeben](AvatarTalks.md#folien-als-pdf): die Folien eines Vortrags als PDF speichern
- [Benachrichtigen](#hinweise): Hinweise mit Fortschritt, auch aus Skripten und Claude Code
- [Beobachten](#ein-projekt-beobachten): der Stand deiner Pull Requests und Tickets, der sich selbst aktuell hält
- [Ausstatten](#add-ons): weitere Figuren, Räume und Requisiten mit eigenen Funktionen
- [Firmendesign](AvatarAddons.md#ein-firmendesign): Karten mit eigenen Farben, Logo und Schrift

Die App läuft auf Apple Silicon ab macOS 26, unabhängig von [HyprBrowser](BrowserGettingStarted.md),
[HyprTerm](HyprTerm.md) und [HyprVoice](HyprVoice.md). Auch HyprMac ist nicht nötig.
Ist [HyprMac](GettingStarted.md) aktiv und kachelt das Fenster, verschwindet
die Titelzeile und die Bühne füllt die ganze Kachel.

## Bauen und starten

HyprAvatar ist noch nicht in der gemeinsamen DMG enthalten. Für den eigenen Build
brauchst du Xcode mit dem macOS-26-SDK, Node.js ab 24, XcodeGen und für die Lua-Datei
LuaJIT unter `/opt/homebrew/opt/luajit/bin/luajit`.

```sh
brew install node xcodegen luajit
bash scripts/build.sh HyprAvatar
open .build/xcode/Build/Products/Release/HyprAvatar.app
.build/release/hyprmacctl avatar status
```

Node.js ist nur für den Build nötig. Die fertige App enthält die gebündelte
Bühne. Entpacke `.build/HyprAvatar-arm64.zip` und ziehe `HyprAvatar.app` nach
**Programme**. Das Archiv enthält auch `hyprmacctl`, diese Anleitung, das
[Kapitel zu Vorträgen](AvatarTalks.md) und `avatar.lua`.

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

Die Beschreibung von `avatar_display_set` in `tools/list` hilft bei der Wahl der
[Karte](AvatarTalks.md#karten). Für einen einzelnen Wert wie 75 % nimm `number`
mit `{"value":75,"unit":"%"}`, für mehrere Kennzahlen `tiles`. Läuft im Hintergrund
ein Auftrag, zeigt `avatar_notice_set` mit `progress` von `0.75` denselben Stand,
ohne die Folie zu ersetzen. Für eine beschreibbare Tafel prüfe die Funktionen
installierter Requisiten mit `avatar_prop_list`.

In `deck.slides` füllt eine Folie mit `file` oder `card` die Anzeige. Ohne sie setzt
eine Folie die vorige fort, etwa mit `zoom` oder nur mit Regieangaben wie `commands`.
Vor dem ersten `file` oder `card` gibt es keine Anzeige. Bis zu zwölf Befehle laufen beim
Erscheinen der Folie. Schreibe die Befehlsnamen mit Punkten und setze auch einen
einzelnen Befehl in die Liste, etwa `{"commands":[["avatar.light","stage"]]}`.

| Aktion | Wirkung |
| --- | --- |
| `avatar.status` | Szene, Figur, Kamera, verfügbare Lichtstimmungen, Kachelstatus und Fehler lesen. |
| `avatar.scene.set <scene>` | Licht, Hintergrund und Scheinwerfer in einem Schritt ändern. |
| `avatar.scene.reset` | Zur Szene aus der Lua-Datei zurückkehren. |
| `avatar.light <light>` | Eine benannte Lichtstimmung wählen. Sie ersetzt das bisherige Licht vollständig. |
| `avatar.photo.set <photo>` | Ein Foto hinter die Szene legen oder seinen Ausschnitt ändern. |
| `avatar.photo.remove` | Zum Hintergrund ohne Foto zurückkehren. |
| `avatar.display.set <display>` | Eine Folie oder eine gezeichnete Karte neben der Figur zeigen oder auf ein Detail deuten. `projection` bestimmt die Öffnung, `transition` den Folienwechsel. |
| `avatar.display.remove` | Die Anzeige schließen. |
| `avatar.deck.open <deck>` | Einen Vortrag aus einem PDF, einer Markdown-Datei oder eigenen Folien beginnen. |
| `avatar.deck.go <slide>` | Blättern: `next`, `previous`, `first`, `last` oder eine Zahl. `play` und `pause` steuern den Ablauf von selbst. |
| `avatar.deck.close` | Den Vortrag beenden und die Bühne aufräumen. |
| `avatar.film.export <film>` | Den offenen oder einen angegebenen Vortrag als [Film](AvatarTalks.md#film) oder seine Folien als [PDF](AvatarTalks.md#folien-als-pdf) speichern. |
| `avatar.film.cancel` | Den laufenden Export abbrechen und seine halbe Datei löschen. |
| `avatar.notice.set <notice>` | Einen Hinweis einblenden oder einen sichtbaren ändern. |
| `avatar.notice.remove <notice>` | Einen Hinweis vorzeitig wegnehmen. |
| `avatar.recap` | Der [Rückblick](#rückblick) auf das beobachtete Projekt seit gestern. |
| `avatar.watch <project>` | Ein [Projekt beobachten](#ein-projekt-beobachten), mit `off` damit aufhören. |
| `avatar.gesture <gesture>` | Eine Geste einmal abspielen: `wave`, `nod`, `shake`, `present`, `think`, `cheer`, `bow`, `welcome`, `clap`, `shrug` oder `surprise`. |
| `avatar.mood <mood>` | Der Figur eine bleibende [Stimmung](#stimmung) geben. |
| `avatar.say <text>` | Die Figur mit [Untertiteln](AvatarTalks.md#sprechen) sprechen lassen. |
| `avatar.silence` | Das Sprechen beenden. |
| `avatar.microphone <mode>` | Die Lippen mit `on` deiner [Stimme im Mikrofon](AvatarTalks.md#selbst-durch-die-figur-sprechen) folgen lassen, mit `off` damit aufhören. `toggle` wechselt. |
| `avatar.mirror <mode>` | Mit `on` macht die Figur [Kopf, Blinzeln und Lächeln nach](#mach-mich-nach), mit `off` hört sie damit auf. `toggle` wechselt. |
| `avatar.voice.list` | Modelle, Stimmen und Sprachen lesen, dazu die [Regieanweisungen](AvatarTalks.md#regieanweisungen). |
| `avatar.voice.set <voice>` | Modell, [Stimme](AvatarTalks.md#stimme), Sprache und gewohnte Sprechweise einer Figur wählen. |
| `avatar.voice.create <voice>` | Eine [eigene Stimme](AvatarTalks.md#eigene-stimmen) beschreiben und in ChatGPT speichern. |
| `avatar.voice.key` | Am Mac nach dem [Schlüssel](AvatarTalks.md#schlüssel) für das gewählte Modell fragen. |
| `avatar.voice.connect <service>` | Nach dem Schlüssel für `cloud`, `gemini` oder `elevenlabs` fragen, auch bevor eine Stimme davon spricht. |
| `avatar.effect <effect>` | Einen [Effekt](#effekte) einmal abspielen. |
| `avatar.move <x> <z>` | Zu einer Stelle gehen. Ein Raum kann den Bereich begrenzen. |
| `avatar.turn <yaw>` | Die Figur in Grad drehen. `0` blickt ins Publikum, `90` nach rechts. |
| `avatar.camera <shot>` | Bildausschnitt wählen: `auto`, `full`, `half`, `close`, `wide` oder `side`. |
| `avatar.use <addon>` | Eine installierte Figur, einen Raum oder ein [Firmendesign](AvatarAddons.md#ein-firmendesign) zeigen. Eingebaut sind `axo`, `construct` und `hologram`. |
| `avatar.prop.list` | Alle Requisiten mit kurzem Prompt, Funktionen, Werten und aufgestellten IDs lesen. Eingebaut ist [`open-points`](#offene-punkte). |
| `avatar.prop.set <prop>` | Eine Requisite aufstellen oder verschieben. |
| `avatar.prop.call <prop> <function> <values>` | Eine Funktion einer Requisite aufrufen. |
| `avatar.prop.remove <prop>` | Eine Requisite von der Bühne nehmen. |
| `avatar.addon.list` | Installierte Figuren, Räume, Requisiten und Designs lesen, bei Figuren und Räumen mit Funktionen, bei Räumen mit dem Platz für die Figur in `space`. |
| `avatar.addon.call <addon> <function> <values>` | Eine Funktion der Figur oder des Raums auf der Bühne aufrufen. |
| `avatar.addon.install <folder>` | Ein Add-on aus einem Ordner einspielen oder erneuern. |
| `avatar.addon.remove <addon>` | Ein Add-on von Bühne und Mac entfernen. |
| `avatar.take.import <take>` | Aus dem Video einer Person eine [Figur](#aufnahme-als-figur) machen. |
| `avatar.take.transcript <addon>` | Lesen, was die Person in einer Aufnahme wann sagt. |
| `avatar.picture` | Das aktuelle Bild als PNG speichern und den Pfad nennen. |
| `avatar.activate` | Das Bühnenfenster öffnen und nach vorn holen. |
| `avatar.console <mode>` | Die [Regie](#regie) mit `on` öffnen und nach vorn holen, mit `off` schließen. `toggle` wechselt. |
| `avatar.reload` | Die Lua-Datei neu laden. |
| `avatar.quit` | HyprAvatar beenden. |

`accepted` bestätigt, dass die Bühne den neuen Zustand übernommen hat. Eine
Bewegung läuft danach noch. `stage` im Status meldet `loading`, `ready` oder
`failed`, den Grund nennt `stageError`. Steht `stageError` neben `ready`, ließ sich nur die
letzte Änderung nicht zeichnen. Die [Regie](#regie) zeigt das ebenfalls an, und die nächste
Änderung beginnt neu.

Folien, Karten, Vorträge, Sprache und Film beschreibt das Kapitel
[Vorträge mit HyprAvatar](AvatarTalks.md).

### Menü

Das Menü ist nach den Dingen auf der Bühne geordnet. Es liest beim Öffnen den aktuellen
Zustand: Ein Häkchen zeigt, was gerade gilt, und was gerade nicht geht, ist grau.

| Menü | Inhalt |
| --- | --- |
| **HyprAvatar** | Add-ons installieren, Konfiguration, Beenden. |
| **Bühne** | [Regie](#regie), Licht, Kamera, Raum, Requisiten, Effekte, [Projekte](#ein-projekt-beobachten), Foto und Zurücksetzen. Eine Requisite mit Häkchen steht auf der Bühne, ein Klick nimmt sie wieder weg. |
| **Figur** | Aussehen, Stimmung, Gesten, Blickrichtung, [Live-Kamera](#live-kamera), [Aufnahme als Figur](#aufnahme-als-figur), [Mach mich nach](#mach-mich-nach), Mikrofon und Sprechen beenden. |
| **Stimme** | [Modell, Sprache und Stimme](AvatarTalks.md#stimme) wählen, Schlüssel eingeben. |
| **Vortrag** | Öffnen, blättern, abspielen, beenden, einzelne Folien, Design und Export. |

Gesten, Stimmungen und Einstellungen von Räumen und Requisiten kommen aus den Add-ons, die
gerade auf der Bühne stehen. Hat ein Raum eigene Lichtstimmungen, stehen sie unter **Bühne**. Wechselst
du die Figur, wechseln auch ihre Gesten. Wie ein Add-on das festlegt, steht unter
[Knöpfe in Menü und Regie](AvatarAddons.md#knöpfe-in-menü-und-regie).

### Regie

Die Regie ist ein eigenes Fenster neben der Bühne. Lege die Bühne auf den Beamer oder in
die Videokonferenz und behalte die Regie auf deinem Bildschirm. Im Bild der Bühne und in
Filmen kommt sie nie vor.

```sh
hyprmacctl avatar console on
```

Im Menü findest du sie unter **Bühne → Regie**. Sie zeigt immer den aktuellen Zustand, auch
wenn ein Agent oder die CLI ihn ändert:

- **Vortrag**: Notizen, nächste Folie, Blättern und Abspielen. Ein Klick auf den Titel
  springt zu jeder anderen Folie.
- **Sprechen**: Text eingeben, und die Figur sagt ihn sofort.
- **Bühnenplan**: die Bühne von oben, das Publikum sitzt unten. Ziehe Figur und Requisiten an
  ihren Platz oder klicke dorthin, wo die Figur stehen soll.
- **Figur, Raum und Requisiten**: Was auf der Bühne steht, bringt seine eigenen Knöpfe mit, etwa
  Gesten, Posen oder das Licht eines Raums. Was sich nur mit Reglern einstellen lässt, liegt
  darunter in der **Feineinstellung**.
- **Alles andere**: Licht, Kamera, Effekte und das Wechseln von Figur, Raum und Requisiten.

Klappt ein Befehl nicht, steht der Grund am unteren Rand. Nach einem Neustart bleibt die Regie
geschlossen.

### Kamera und Fenster

`auto` ist die Voreinstellung. Der Ausschnitt richtet sich nach der Größe der
Figur, nach Anzeige und Requisiten und nach der Form des Fensters. Kommt etwas dazu,
wächst es oder wandert es, zieht die Kamera weich nach. Kulissen von Räumen
zählen nicht mit. Alle anderen Ausschnitte bleiben bei der Figur und können die Anzeige
abschneiden. Während eines
[Vortrags](AvatarTalks.md#vorträge) gleitet die Kamera langsam ein kleines Stück hin und her, vor
einem Foto oder Video steht sie still.

Du verschiebst das Fenster, indem du irgendwo auf der Bühne ziehst. Das geht
auch gekachelt ohne Titelzeile und ohne das Fenster vorher zu aktivieren.

### Neu laden und neu starten

HyprAvatar merkt sich die Szene mit Licht, Foto, Folie, Figur, Raum, Position, Kamera und
allen Requisiten samt ihren zuletzt gesetzten Werten. Nach einem Neustart oder
Neuladen steht alles wieder da. Gesten und Bewegungen laufen dabei nicht erneut
ab. `avatar.scene.reset` kehrt zur Szene aus der Lua-Datei zurück.

## Bühne und Figur gestalten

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
Menü **Bühne** den Eintrag **Foto als Hintergrund …** oder nenne den absoluten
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
spricht, dem Mikrofon folgt, dich nachmacht oder eine Anzeige oder ein Hinweis zu sehen ist, bleibt sie da, ebenso bei jedem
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

## Hinweise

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

### Hinweise von Programmen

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

## Ein Projekt beobachten

HyprAvatar zeigt den Stand deiner Pull Requests auf GitHub und deiner Tickets in Jira und hält ihn
selbst aktuell. Dafür braucht es weder einen Agenten noch ein Skript. Installiere einmal die
Werkzeuge [gh](https://cli.github.com) und [acli](https://developer.atlassian.com/cloud/acli/) und
melde dich an. Nutzt dein Projekt nur einen der beiden Dienste, reicht dessen Werkzeug.

```sh
brew install gh
gh auth login

brew tap atlassian/homebrew-acli
brew install acli
acli jira auth login
```

Nenne danach dein Projekt in der [Lua-Datei](#lua-konfiguration), mit seinen Repositories und den
Kürzeln seiner Jira-Projekte:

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

Im Menü findest du deine Projekte unter **Bühne → Projekt beobachten**. Nach einem Neustart
beobachtet HyprAvatar dasselbe Projekt weiter.

### Was die Projektwand zeigt

| Spur | Aufgaben |
| --- | --- |
| **In Arbeit** | Laufende Tickets ohne offenen Pull Request, Entwürfe und fremde Pull Requests, an denen noch etwas zu tun ist. |
| **In Prüfung** | Der Build läuft noch, oder jemand anderes soll prüfen. |
| **Wartet auf dich** | Dein Review ist gefragt, oder dein eigener ist bereit, hat einen Konflikt, einen roten Build oder Änderungswünsche. |
| **Fertig** | In den letzten 24 Stunden erledigt oder gemergt. |

Nennt ein Pull Request in Titel oder Branch ein Ticket, etwa `TEA-12`, stehen beide als eine Aufgabe
auf der Wand. Titel und Nummer kommen vom Ticket. In welcher Spur es steht, entscheidet sein
dringendster offener Pull Request. Ist alles gemergt, zählt wieder der Status in Jira. Tickets, die
noch niemand begonnen hat, fehlen.

Zwölf Aufgaben haben Platz. Jede Spur bekommt zuerst ihre drei zuletzt geänderten, die übrigen Plätze
gehen an das, was auf dich wartet. Wie viele fehlen, steht unter der Wand.

Schlägt ein Build fehl oder kommt ein Review von jemand anderem dazu, zeigt die Figur für eine Minute
darauf. Sonst bleibt es ruhig.

Unter der Wand steht immer, von wann die Angaben sind. Erreicht HyprAvatar einen Dienst mehrmals
nicht, bleibt dessen letzter Stand stehen. Seine Aufgaben verlieren ihre Farbe und nennen ihre
Uhrzeit, der andere Dienst bleibt aktuell. Antwortet keiner mehr, wird die ganze Wand grau.
HyprAvatar fragt dann seltener nach, spätestens alle 15 Minuten. Das Alter jedes Dienstes und den
Grund nennt `avatar.status` unter `watch`.

Eigene Anzeigen und Vorträge gehen vor. Sind sie vorbei, kommt die Wand mit der nächsten Abfrage
zurück. Schließt du die Wand selbst, endet das Beobachten.

### Rückblick

Was ist seit gestern passiert? `hyprmacctl avatar recap` oder **Bühne → Was seit gestern passiert
ist** erzählt es in einem kurzen Vortrag: erst die Zahlen, dann was in den letzten 24 Stunden fertig
wurde, wozu es neue Reviews gibt und was auf dich wartet. Danach kommt die Projektwand zurück. Eine
Liste zeigt bis zu acht Aufgaben und nennt, wie viele fehlen.

Ist eine Stimme eingerichtet, spricht die Figur nur feste Sätze wie „Das wartet auf dich.“ Titel,
Nummern und Namen stehen allein auf dem Display und gehen nicht an den Sprachdienst.

### Was gelesen wird

HyprAvatar liest nur und fragt einmal pro Minute. Deine Anmeldungen bleiben bei `gh` und `acli`. Die Titel
erscheinen auf der Bühne, gesprochen werden sie nicht.

## Add-ons

Ein Add-on ist eine Figur, ein Raum, eine Requisite oder ein Firmendesign. Im
Repository liegen [Beispiele](../Examples/avatar-addons) für jede Art. Wähle im
Menü **HyprAvatar** den Eintrag **Add-on installieren …** oder nenne den absoluten Pfad des Ordners:

```sh
hyprmacctl avatar addon install "$PWD/Examples/avatar-addons/lucky-wheel"
hyprmacctl avatar prop list
hyprmacctl avatar prop set '{ "id": "lucky-wheel" }'
hyprmacctl avatar prop call lucky-wheel fill '{"entries":"Pizza\nSushi\nBurger\nSalat\nPasta"}'
hyprmacctl avatar prop call lucky-wheel draw '{}'
```

Das [Glücksrad](AvatarAddons.md#glücksrad-befüllen-und-ziehen) zeigt zunächst
die Zahlen 1 bis 8. `fill` ersetzt sie durch 2 bis 12 kurze Texte oder Emoji,
einen pro Zeile. `draw` lost ein Feld aus und liefert sofort dessen Nummer ab 1
und den Text. Mit `spin '{"field":3}'` wählst du selbst das dritte Feld, hier
Burger. Warte nach jeder Drehung vier Sekunden, bevor du das Rad erneut befüllst
oder drehst. Jedes Rad hat seine eigene Belegung.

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

### Offene Punkte

Das Hologramm `open-points` ist eingebaut und zeigt dauerhaft, was auf jemanden wartet, auch
während die Folien wechseln. Über einem Projektor im Boden steht eine Lichtsäule, darin
schwebt jeder offene Punkt mit großer Nummer und Stichwort. Im Menü **Bühne** heißt es
**Hologramm für offene Punkte**. Du musst nichts installieren und kannst es nicht deinstallieren.

![Vier offene Punkte in jeder eingebauten Lichtstimmung](../assets/avatar-open-points.jpg)

```sh
hyprmacctl avatar prop set '{ "id": "open-points" }'
hyprmacctl avatar prop call open-points show '{"entries":"1 Colour\n2 Room\n3 Date"}'
hyprmacctl avatar prop call open-points show '{"entries":"1 Colour\n2 ✓ Room\n3 Date"}'
```

![Ein entschiedener Punkt wird grün und löst sich auf, darunter das Hologramm ohne offene Punkte und neben einer Anzeige](../assets/avatar-open-points-states.jpg)

`show` ersetzt immer die ganze Liste, mit einem Punkt pro Zeile:

- Bekommt ein Punkt ein `✓`, ist er entschieden: Er wird grün, löst sich nach gut einer Sekunde
  auf, und die übrigen rücken zusammen. Markiere mehrere entschiedene in einem Aufruf, denn der nächste
  beendet eine laufende Bewegung.
- Ein Punkt, der nur in der neuen Liste fehlt, blendet ohne Grün aus. Ohne `✓` kommt ein
  entschiedener zurück.
- Ein leerer Text bedeutet, dass nichts offen ist. Dann bleibt ein ruhiges Leuchten.
- Stichwörter bis etwa 14 Zeichen erscheinen groß, längere kleiner und irgendwann gekürzt.
  Bis zu 6 offene Punkte haben Platz. Sind es mehr, zählt die letzte Zeile den Rest, etwa `+3`.

Verwende dieselben Nummern wie auf der Folie mit den [Entscheidungen](AvatarTalks.md#entscheidungen). Neben einer großen
Anzeige hilft ein größerer Maßstab, etwa `"scale": 1.4`.

### Aufnahme als Figur

Aus dem Video einer Person wird eine Figur: HyprAvatar schneidet sie aus dem Hintergrund aus und
stellt sie auf die Bühne. Wähle **Figur → Aufnahme als Figur …** oder lass einen Agent
importieren:

```sh
hyprmacctl avatar take import '{ "file": "/Users/me/talk.mov", "id": "speaker" }'
hyprmacctl avatar status
hyprmacctl avatar use speaker
hyprmacctl avatar addon call speaker play '{}'
hyprmacctl avatar addon call speaker look '{ "style": "hologram" }'
```

- Ist die Person nicht bis zu den Füßen zu sehen, sitzt sie hinter einem Pult, das den
  unteren Rand verdeckt. Sonst steht sie frei auf dem Boden.
- Der Import dauert höchstens etwa so lange wie das Video. `take` in `avatar.status` nennt Stand und
  Fortschritt, am Ende erscheint ein Hinweis. Die Bühne wechselt die Figur nicht von selbst.
- `play` startet die Aufnahme mit ihrem Ton von vorn. Davor steht das erste Bild, danach bleibt das
  letzte. `seek '{ "at": 12.5 }'` springt an eine Sekunde und spielt von dort, `pause` hält das Bild an.
- Die Worte laufen als Untertitel mit. `subtitles '{ "shown": false }'` blendet sie ab dem nächsten Start aus.
- `avatar.silence` und `avatar.say` halten die Aufnahme an, damit nie zwei Stimmen zugleich sprechen.
- `look` wechselt zwischen `natural`, dem gewohnten Aussehen, und `hologram`.
- Ohne `id` entsteht sie aus dem Dateinamen. Mit der ID einer früheren Aufnahme ersetzt du
  diese, andere Add-ons bleiben geschützt. `name` ist der Name im Menü.
- `avatar.addon.remove` löscht die Figur wieder.

Schneide das Video vorher selbst. Es darf bis zu fünf Minuten lang sein, weil die Bühne es ganz im
Speicher hält. Alles, was im Vordergrund steht, bleibt erhalten, also auch ein Mikrofon. Am
besten wird das Ergebnis mit gleichmäßigem Licht und etwas Abstand zur Wand.

Das Ausschneiden läuft auf deinem Mac, nichts wird hochgeladen. Der Hintergrund ist danach nur
unsichtbar: In der Datei der Figur bleibt er enthalten. Gib ihren Ordner deshalb nur
weiter, wenn man dein Zimmer sehen darf.

Beim Import erkennt macOS auch die Worte, ebenfalls auf dem Mac:

```sh
hyprmacctl avatar take transcript speaker
```

Die Antwort nennt jeden Satz mit Anfang und Ende in Sekunden. Damit baut ein Agent einen
[Vortrag, der deiner Aufnahme folgt](AvatarTalks.md#vortrag-zu-einer-aufnahme). HyprAvatar selbst enthält dafür
kein KI-Modell.

- `language` beim Import nennt die gesprochene Sprache, etwa `de-DE`. Sonst gilt die Sprache der
  Stimme deiner Figur.
- Fehlt macOS das Sprachmodell dafür, entsteht die Figur ohne Worte. Lade die Sprache in
  [HyprVoice](HyprVoice.md) und importiere das Video noch einmal.
- Namen und Fachwörter versteht macOS manchmal falsch. Sie stehen dann auch so im Untertitel.

### Live-Kamera

Du stehst selbst auf der Bühne: [BetterCam](https://github.com/frankhildebrandt/better-cam-filter)
schneidet dich live aus deinem Kamerabild aus, und HyprAvatar setzt dich hinter ein Pult. Wähle **Figur →
Aussehen → Live-Kamera** oder den Befehl:

```sh
hyprmacctl avatar use live
hyprmacctl avatar addon call live align '{}'
hyprmacctl avatar addon call live look '{ "style": "hologram" }'
```

- BetterCam muss laufen, und dort muss eine Kamera gewählt sein. Fehlt das Bild, erscheint
  nach einigen Sekunden ein Hinweis.
- Die Figur `live` ist eingebaut. Die Bühne sucht beim Start deinen Kopf und wählt danach Größe und Platz.
  Hast du Stuhl oder Kamera verschoben, richtet `align` dich neu aus.
- `look` wechselt zwischen `natural` und `hologram`.
- `liveCamera` in `avatar.status` ist `waiting`, solange die Verbindung zu BetterCam fehlt, und `running`,
  sobald Bilder angekommen sind.
- Mikrofon und Ton gehören nicht dazu. In einer Videokonferenz zeigst du die Bühne [als Kamera](#bühne-als-kamera)
  oder teilst das Fenster von HyprAvatar und sprichst über dein gewohntes Mikrofon.
- Ist das Fenster ganz verdeckt, zeichnet macOS es unter Umständen nicht weiter. Lass beim Teilen einen Teil sichtbar.

Deine Kamera ist nur an, solange die Figur auf der Bühne und das Fenster offen ist. Etwa drei Sekunden nach
einem Wechsel der Figur geht sie aus, nach einem Neustart steht wieder Axo da. Stoppst du die Kamera in
BetterCam, verschwindest du nach einer Sekunde auch von der Bühne. In einem [Film](AvatarTalks.md#film)
steht Axo an deiner Stelle.

Die Bilder bleiben auf deinem Mac. BetterCam gibt sie nur an ein HyprAvatar, das vom selben Entwicklerteam
signiert ist. Eine selbst gebaute App ohne Signatur zeigt deshalb kein Live-Bild. Auch dein Zimmer
wird übertragen und erst auf der Bühne ausgeblendet, gespeichert wird nichts.

### Bühne als Kamera

Video-Apps können die ganze Bühne statt deiner Webcam zeigen, mit jeder Figur und jeder Folie. Schalte im
Hauptfenster von [BetterCam](https://github.com/frankhildebrandt/better-cam-filter) **HyprAvatar-Bühne als Kamera**
ein und wähle in der Video-App wie gewohnt die Kamera **BetterCam**.

- Beide Apps müssen laufen, und das Fenster von HyprAvatar muss offen sein. Es darf verdeckt sein. Ohne
  Bühne sehen die anderen das Abwesenheitsbild von BetterCam, nie deine Webcam.
- Das Bild hat 1920 × 1080 Pixel. Solange es übertragen wird, zeigt auch das Fenster die Bühne im Format 16:9.
- Mit der [Live-Kamera](#live-kamera) stehst du selbst im Bild. Der Weg von BetterCam über die Bühne und zurück
  dauert im Test auf einem Mac etwa 30 Millisekunden.
- Übertragen wird nur das Bild. Die Stimme der Figur hören die anderen darüber nicht.
- `cameraOutput` in `avatar.status` ist `waiting`, solange keine Video-App die Bühne zeigt, und sonst `running`.

Die Bilder bleiben auf deinem Mac und gehen nur an BetterCam. Beide Apps müssen vom selben Entwicklerteam signiert sein.

### Mach mich nach

Axo bewegt sich wie du: Er dreht und neigt den Kopf, blinzelt und lächelt mit, wie dein Spiegelbild. Wähle
**Figur → Mach mich nach** oder den Befehl:

```sh
hyprmacctl avatar mirror on
hyprmacctl avatar mirror off
```

- [BetterCam](https://github.com/frankhildebrandt/better-cam-filter) muss laufen, und dort muss eine Kamera
  gewählt sein. Fehlt sie, erscheint nach einigen Sekunden ein Hinweis.
- Schau in der ersten Sekunde geradeaus und entspannt. Diese Haltung gilt als deine normale. Sitzt du danach
  anders, schalte den Modus aus und wieder an.
- Der Mund lächelt nur mit. Sprechen soll er über das [Mikrofon](AvatarTalks.md#selbst-durch-die-figur-sprechen),
  beides zusammen geht. Arme, Gesten und Wege bleiben Sache der Figur.
- Sind mehrere Menschen im Bild, zählt das größte Gesicht. Ist keines zu sehen, bewegt sich die Figur wieder von selbst.
- Eine [Aufnahme](#aufnahme-als-figur) und die Live-Kamera machen niemanden nach. Figuren aus Add-ons machen mit,
  wenn sie [`pose`](AvatarAddons.md) verwenden.
- `mirrorCamera` in `avatar.status` ist `waiting`, solange nichts von BetterCam kommt, und sonst `running`.

HyprAvatar bekommt kein Bild, sondern nur fünf Zahlen: drei Winkel, Augen und Lächeln. Die Kamera ist nur an,
solange der Modus läuft und das Fenster offen ist. Er endet mit `avatar.scene.reset` und beim Beenden der App.
In einem [Film](AvatarTalks.md#film) macht die Figur niemanden nach.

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
und `avatar.status` nennt unter `configError` Zeile, Grund und erlaubte Werte.
Text aus der Datei steht nie darin, denn sie kann den Schlüssel der Stimme enthalten.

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

`light` legt eine eigene Lichtstimmung mit denselben Feldern wie
`avatar.scene.set` an oder ersetzt eine der eingebauten: `holodeck`, `day`, `studio`,
`evening`, `stage` und `night`. Sie erscheint im Menü, im Status und ist über
`avatar.light` wählbar. Ist sie gerade zu sehen, zeigt die Bühne jede
gespeicherte Änderung sofort.

Installierte Add-ons stehen mit `option("avatar", "tin-robot")`,
`option("room", "gallery")`, `option("design", "nordlicht")` und
`prop("lucky-wheel", { x = 1.2 })` schon in der
ersten Szene bereit. Sie gilt beim ersten Start und nach `avatar.scene.reset`.

`voice({ … })` wählt [Modell, Stimme, Sprache und Sprechweise](AvatarTalks.md#stimme), mit
`figure` [für eine einzelne Figur](AvatarTalks.md#eine-stimme-je-figur).

`watch("teashop", { … })` nennt ein [Projekt zum Beobachten](#ein-projekt-beobachten).

Ein einfaches `bind` gilt nur im aktiven Bühnenfenster und in der [Regie](#regie), dort aber
nicht, während du Text eingibst. Mit `{ global = … }`
gilt das Kürzel in jeder App, solange HyprAvatar läuft. Ohne `bind` bleiben
alle Tasten frei.

Verwendest du HyprMac, kannst du dieselben Befehle auch in
`~/.config/hyprmac/config.lua` [belegen](Lua.md#hypravatar). `avatar.activate`
startet dort die App, falls sie noch nicht läuft. Vergib jedes globale Kürzel
nur in einer der beiden Dateien.

## Aufbau

Swift besitzt den Zustand, die Bühne in `AvatarStage/` zeichnet ihn nur. Der
[Systemaufbau](Architecture.md) beschreibt, was welcher Teil übernimmt.

```sh
bash scripts/check-avatar-stage.sh
```

Der Befehl testet die Bühne, bündelt sie und lässt WebKit sie mit den
Beispiel-Add-ons ohne Fenster rendern. Er macht auch kurze Filme und ein PDF und liest die Dateien wieder ein. `swift test` prüft Szene, Konfiguration und Socket. Beide
öffnen kein Fenster.

## Noch offen

- Updates und Aufnahme in die gemeinsame DMG
