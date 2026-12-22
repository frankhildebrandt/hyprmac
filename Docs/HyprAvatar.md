# HyprAvatar

HyprAvatar ist eine Bühne für eine sprechfähige 3D-Figur. **Axo**, ein
Axolotl im Hoodie, steht in einem nahtlosen Raum. Licht, Scheinwerfer,
Hintergrund, Gesten, Position und Kamera steuerst du über MCP, CLI, Lua oder
das App-Menü. Die Stimme, Add-ons, Präsentationen und Filme folgen in
[eigenen Schritten](#noch-offen).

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

## Mit CLI und MCP steuern

Die App muss laufen. Das MCP-Werkzeug heißt wie der Befehl mit Unterstrichen,
aus `avatar.scene.set` wird `avatar_scene_set`. Lies zuerst `avatar.status`.

| Aktion | Wirkung |
| --- | --- |
| `avatar.status` | Szene, Figur, Kamera, verfügbare Lichtstimmungen, Kachelstatus und Fehler lesen. |
| `avatar.scene.set <scene>` | Licht, Hintergrund und Scheinwerfer in einem Schritt ändern. |
| `avatar.scene.reset` | Zu Licht, Kamera und Position vom Start zurückkehren. |
| `avatar.light <light>` | Eine benannte Lichtstimmung wählen. Sie ersetzt das bisherige Licht vollständig. |
| `avatar.gesture <gesture>` | Eine Geste einmal abspielen: `wave`, `nod`, `shake`, `present`, `think`, `cheer` oder `bow`. |
| `avatar.move <x> <z>` | Zu einer Stelle gehen. |
| `avatar.turn <yaw>` | Die Figur in Grad drehen. `0` blickt ins Publikum, `90` nach rechts. |
| `avatar.camera <shot>` | Bildausschnitt wählen: `full`, `half`, `close`, `wide` oder `side`. |
| `avatar.activate` | Das Bühnenfenster öffnen und nach vorn holen. |
| `avatar.reload` | Die Lua-Datei neu laden. |
| `avatar.quit` | HyprAvatar beenden. |

`accepted` bestätigt, dass die Bühne den neuen Zustand übernommen hat. Eine
Bewegung läuft danach noch. `stage` im Status meldet `loading`, `ready` oder
`failed`, den Grund nennt `stageError`.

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
| `backdrop` | Farbe von Wand und Boden, etwa `#142f4d`. Beim Wechsel baut die Holowand kurz ein Raster auf. |
| `spots` | Bis zu drei Scheinwerfer. Eine bekannte `id` ändert den vorhandenen, eine neue fügt einen hinzu. |
| `removeSpots` | IDs der Scheinwerfer, die ausgehen sollen. |
| `duration` | Dauer des Übergangs von `0` bis `5` Sekunden. Ohne Angabe 1, bei neuer Farbe 2,4 Sekunden. |

Ein Scheinwerfer hat eine Position `x`, `y`, `z`, ein Ziel `targetX`,
`targetY`, `targetZ`, eine Farbe `color`, die Helligkeit `intensity`
(`0` bis `1`), den Öffnungswinkel `angle` (`12` bis `80` Grad) und den
sichtbaren Lichtkegel `beam` (`0` bis `1`). Positionen gelten in Metern vom
Bühnenmittelpunkt: `x` nach rechts, `y` nach oben, `z` zum Publikum.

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
`avatar.scene.set` an oder ersetzt eine der eingebauten: `day`, `studio`,
`evening`, `stage` und `night`. Sie erscheint im Menü, im Status und ist über
`avatar.light` wählbar. Ist sie gerade zu sehen, zeigt die Bühne jede
gespeicherte Änderung sofort.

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
keinen Zugriff auf Netz oder Dateien. Jedes Bild folgt allein aus Zustand und
Uhrzeit. Deshalb kann später derselbe Code einen Film Bild für Bild erzeugen.

```sh
bash scripts/check-avatar-stage.sh
```

Der Befehl testet die Bühne, bündelt sie und lässt WebKit ein Bild ohne
Fenster rendern. `swift test` prüft Szene, Konfiguration und Socket. Beide
öffnen kein Fenster.

## Noch offen

- Räume, Figuren, Requisiten und Funktionen als Add-ons
- Fotos auf der Holowand und das Präsentationsdisplay
- Sprachausgabe über Cloudmodelle mit Lippenbewegung
- Export als Film
- Updates und Aufnahme in die gemeinsame DMG
