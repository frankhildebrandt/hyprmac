# Lua-Konfiguration

Lua ist die Sprache, in der du HyprMac einstellst. Mit zwei Zeilen
wechselst du per Tastatur zwischen **Master** und **Dwindle**. Die
Lua-Beispiele funktionieren einzeln oder der Reihe nach in einer neuen
Datei.

Du hast schon eine Konfiguration? Spring direkt zu den
[Optionen](#optionen-und-animationen), den [Fensterregeln](#fensterregeln)
oder der [Befehlsreferenz](#befehle-für-bind).

Für HyprBrowser liegen [Fenstervorgaben und lokale Kürzel](BrowserInteraction.md#konfiguration-und-start)
in `~/.config/hyprbrowser/config.lua`. Wenn HyprMac den Browser per
Tastendruck starten soll, verwende [ein globales HyprMac-Kürzel](#hyprbrowser).

[HyprVoice](HyprVoice.md#regeln-pro-app) lädt Sprache, Modell und Ersetzungen
aus `~/.config/hyprvoice/config.lua`. Lege auch `bind("rightalt", "voice.hold")`
in dieser Datei an. Nur HyprVoice verarbeitet das Loslassen der Taste.
Das [persönliche Wörterbuch](HyprVoice.md#persönliches-wörterbuch) ergänzt
du dort mit `word("*", "HyprVoice", {"Hyper Voice", "Hyper-Voice", "HyperVoice"})`.
Statt `"*"` kannst du eine genaue Bundle-ID angeben. Ohne Varianten genügt
`word("com.apple.mail", "GitHub")`. Nur die ausdrückliche vierte Angabe
`{cloud=true}` erlaubt dem gewählten Cloud-Sprachanbieter, die Schreibweise
auch dann zu erhalten, wenn du sie nicht aussprichst. Varianten und
`replace`-Regeln bleiben lokal.

Mit `option("context", "off")` schaltest du den [Text vor dem Cursor](HyprVoice.md#text-vor-dem-cursor)
aus. Standard ist `"local"` für Worthinweise in Apple Diktat. Nur App-Regeln
wie `app("com.example.editor", {context="cloud"})` dürfen den Ausschnitt an
den gewählten Cloud-Sprachanbieter freigeben. Eine in den Einstellungen
gespeicherte Regel für diese App hat Vorrang.

Mit `model = "openai-live"` sendest du schon beim Sprechen Audio an die
kostenpflichtige OpenAI-API. `groq-whisper-large-v3` und
`groq-whisper-large-v3-turbo` senden die fertige Aufnahme beim Loslassen an
Groq. Die [Modellübersicht](HyprVoice.md#modelle-und-datenschutz) zeigt
Regeln für einzelne Apps.

Das Terminalprogramm [HyprKeepr](HyprKeepr.md#konfiguration) liest
`~/.config/hyprkeepr/config.lua`.

## Erste Einrichtung

HyprMac liest beim Start und nach dem Speichern die Datei
`~/.config/hyprmac/config.lua`. Die Tilde steht für deinen Benutzerordner.
Du kannst die Datei mit jedem Texteditor bearbeiten. Ohne eigene
Belegungen bleiben alle globalen Tastenkürzel frei.

### 1. Datei öffnen

Die Apps aus der DMG enthalten LuaJIT. Für einen Einzelbuild installiere es
mit `brew install luajit`. Öffne anschließend die Datei im Terminal.

```sh
mkdir -p ~/.config/hyprmac
nano ~/.config/hyprmac/config.lua
```

### 2. Zwei Kürzel einrichten

Füge diese Zeilen ein. Nutzt du schon die [Standardbelegung](GettingStarted.md#tastatursteuerung),
überspringe diesen Schritt. Die Vorlage enthält beide Kürzel bereits.
Jede Kombination darf nur einmal vorkommen.

```lua
bind("ctrl+alt+m", "layout.set", "master")
bind("ctrl+alt+d", "layout.set", "dwindle")
```

Speichere in Nano mit **Ctrl + O**, bestätige mit **Return** und schließe
den Editor mit **Ctrl + X**. HyprMac liest die Änderungen automatisch ein.

### 3. Wechsel ausprobieren

Wähle in der Menüleiste **Tiling starten**, falls HyprMac noch pausiert.
Dafür braucht die App [Zugriff auf Bedienungshilfen](GettingStarted.md#bauen-und-starten).
HyprMac ordnet dabei die Fenster auf allen Monitoren an.

Öffne drei normale Fenster auf demselben Workspace. Mit **Control + Option + M**
(**⌃⌥M**) bekommt ein Fenster die Hauptspalte, daneben liegen die anderen
übereinander. Mit **⌃⌥D** teilt Dwindle die Fläche wieder in Kacheln auf.
Ein Häkchen im Menü zeigt das gewählte Layout auch bei nur einem Fenster an.

## Tastenkürzel mit bind

`bind` bekommt zuerst die Tastenkombination, dann den Befehlsnamen und
anschließend die Werte für diesen Befehl. Beim Laden merkt sich HyprMac
die Belegung. Erst beim Tastendruck führt es die Aktion aus.

```lua
bind("ctrl+alt+return", "window.maximize", "focused", "toggle")
```

- `"ctrl+alt+return"` ist **Control + Option + Return**.
- `"window.maximize"` vergrößert ein Fenster vorübergehend.
- `"focused"` meint das Fenster, das beim Tastendruck den Fokus hat.
- `"toggle"` wechselt zwischen großem Fenster und bisheriger Aufteilung.
  Mit `"on"` oder `"off"` legst du den Zustand ausdrücklich fest.

### Welche Tasten kann ich verwenden?

Verbinde die Namen ohne Leerzeichen mit `+`. Die eigentliche Taste steht
am Ende. Verwende mindestens eine der Zusatztasten `ctrl`, `alt` oder
`cmd` und jede Zusatztaste höchstens einmal.

| Taste am Mac | Name in Lua |
| --- | --- |
| ⌃ Control | `ctrl` |
| ⌥ Option | `alt` oder `option` |
| ⌘ Command | `cmd` |
| ⇧ Umschalt | `shift`, nur zusätzlich |
| Buchstaben und Ziffern | `a` bis `z`, `0` bis `9` |
| Pfeile | `left`, `right`, `up`, `down` |
| Blättern | `pageup`, `pagedown` |
| Eingabe, Tabulator, Leertaste | `return`, `tab`, `space` |

Für Buchstaben zählen die **Positionen der US-Tastatur**. Auf einer
deutschen QWERTZ-Tastatur trifft `y` die mit **Z** beschriftete Taste.
Großschreibung fügt kein Shift hinzu. `ctrl+alt+m` und `Option+Ctrl+M`
bezeichnen dieselbe Kombination.

### Ein Fenster aus dem Raster lösen

Mit **⌃⌥F** kannst du das aktuelle Fenster frei platzieren (Floating).
Mit **⌃⌥T** fügst du es wieder in das Layout ein.

```lua
bind("ctrl+alt+f", "window.set_floating", "focused", true)
bind("ctrl+alt+t", "window.set_floating", "focused", false)
```

### Mit einer Schleife neun Workspaces belegen

```lua
local mod = "ctrl+alt+"

for i = 1, 9 do
  bind(mod .. i, "workspace.focus", i)
  bind(mod .. "shift+" .. i, "window.move", "focused", i)
end
```

`local mod` speichert den gemeinsamen Anfang der Kürzel in einer Variablen.
`..` hängt Text oder Zahlen an.
Die Schleife erzeugt so 18 Belegungen. **⌃⌥⇧3** schickt das fokussierte
Fenster auf Workspace 3. **⌃⌥3** wechselt dorthin. Wenn du bereits die
Vorlage verwendest, ersetze deren Zahlenschleife.

## Optionen und Animationen

`option` setzt jeweils eine Einstellung. Texte stehen in Anführungszeichen,
Zahlen und die Schalter `true` (an) und `false` (aus) kannst du direkt
schreiben. Mit `--` beginnt ein Kommentar bis zum Zeilenende.

```lua
option("gap", 12) -- 12 points between tiles
option("focus_mouse", true)
option("drag_preview", true)
```

Diese Standardwerte gelten für alle Optionen, die du weglässt.

| Option und Standardwert | Wirkung |
| --- | --- |
| `language` · macOS | Sprache der Oberfläche, etwa `option("language", "fr")` für Französisch. |
| `gap` · `8` | Abstand zwischen den Kacheln und zum Rand, 0 bis 128 Punkte. |
| `focus_mouse` · `false` | Aktiviert das Fenster unter dem Mauszeiger, sobald du die Maus darüber bewegst. |
| `drag_preview` · `true` | Zeigt beim Verschieben und Vergrößern die Umrisse der künftigen Kacheln. |
| `move_ms` · `180` | Nur die Position ändert sich. |
| `resize_ms` · `250` | Nur die Größe ändert sich. |
| `layout_ms` · `300` | Position und Größe ändern sich gleichzeitig. |

Die drei Zeiten sind ganze Millisekunden von `0` bis `2000`. Der Wert `0`
schaltet die jeweilige Animation ab. Für sofortige Änderungen setze alle
drei auf `0`. Setzt du dieselbe Option mehrfach, zählt die letzte Angabe.
Jede einzelne Angabe muss gültig sein.

### Sprache der Oberfläche

Ohne Vorgabe gilt die macOS-Sprachwahl für diese App. Für Französisch
füge in ihrer `config.lua` die Zeile `option("language", "fr")` ein.
Erlaubt sind `de` (Deutsch), `en` (Englisch), `fr` (Französisch),
`es` (Spanisch) und `it` (Italienisch). Ohne Lua-Vorgabe verwendet macOS
die erste unterstützte Sprache deiner Liste. Passt keine davon oder fehlt
eine einzelne Übersetzung, erscheint der Text auf Englisch.

Beim Speichern wechseln Menüs und Ansichten die Sprache. Bei ungültigen
Werten bleibt die letzte gültige Konfiguration aktiv. Entferne die Zeile,
um zur macOS-Auswahl zurückzukehren. Andere Apps bleiben unverändert.

### Kürzere, gleichmäßige Bewegungen

```lua
option("move_ms", 100)
option("resize_ms", 120)
option("layout_ms", 160)
bezier(0, 0, 1, 1)
```

`bezier(x1, y1, x2, y2)` bestimmt, wie schnell die Bewegung innerhalb
dieser Zeit voranschreitet. Die beiden x-Werte stehen für Zeit, die y-Werte
für Fortschritt. Alle vier liegen zwischen `0` und `1`. Die Kurve oben
bewegt Fenster gleichmäßig. Mit `bezier(0.25, 0.1, 0.25, 1)` erhältst du
die Standardkurve zurück.

## Workspaces und Monitore

Ein Workspace ist eine Gruppe von Fenstern. Mit `workspace` wählst du den
Monitor für die ganze Gruppe. Das folgende Beispiel legt den Bereich
`code` auf den Hauptmonitor und `chat` auf einen Hochkantmonitor. Über
**⌃⌥C** und **⌃⌥H** holst du jeweils einen davon nach vorn.

```lua
workspace("code", { monitor = "main", layout = "master" })
workspace("chat", { monitor = "portrait" })

bind("ctrl+alt+c", "workspace.focus", "code")
bind("ctrl+alt+h", "workspace.focus", "chat")
```

Der erste Wert ist der **Name**. Er darf eine Zahl oder ein Text mit
bis zu 256 Bytes sein. `7` und `"7"` bezeichnen denselben Workspace.
Pro Name ist eine Deklaration erlaubt. In den geschweiften Klammern
wählst du den Monitor und bei Bedarf das Layout und feste App-Plätze.

- **`monitor`** ist erforderlich. `"main"` wählt den Hauptmonitor,
  `"portrait"` den einzigen Hochkantmonitor. Für ein bestimmtes Gerät
  kopiere einen Schlüssel aus `displays` in [`desktop status`](#fehler-finden)
  und setze ihn in Anführungszeichen. Die Kennungen unter `nativeSpaces`
  bezeichnen macOS-Schreibtische und eignen sich dafür nicht.
- **`layout`** ist optional. Neue Workspaces starten im Hintergrund.
  Ohne Angabe gilt `"dwindle"`. Für eine Hauptspalte wähle `"master"`.
  Bei einem vorhandenen Workspace bleibt die aktuelle Aufteilung erhalten.
  Ändere sie mit `layout.set` oder im Menü.
- **`apps`** legt die Reihen für Dwindle fest. Ohne diese Liste teilt
  Dwindle wie gewohnt die fokussierte Kachel.
- **`weights`** gibt jeder Reihe in `apps` ein relatives Gewicht.
  Ohne Gewichte sind die belegten Reihen gleich hoch.

Fehlt der gewählte Bildschirm oder findet `"portrait"` mehrere passende
Monitore, springt der Hauptmonitor ein. Wird das Ziel wieder eindeutig,
zieht der Workspace zurück. Eine geänderte Regel kann beim Speichern auch
einen **sichtbaren Workspace mitsamt allen Fenstern verschieben**. Entfernst
du die Regel, bleibt die Gruppe an ihrem letzten Ort.

### Feste App-Plätze

Auf Workspace 6 soll eine App oben, eine in der Mitte und ein Paar
nebeneinander unten liegen. Ersetze die vier Beispielkennungen durch
die Bundle-IDs aus `windows[].app` im [Status](#fehler-finden).

```lua
rule("com.example.a", "", true, "Popup")
workspace(6, {
  monitor = "portrait",
  apps = {
    "com.example.a",
    "com.example.b",
    {"com.example.c", "com.example.d"}
  },
  weights = {37, 37, 26}
})
```

Jeder Eintrag in `apps` beginnt eine Reihe. Eine innere Liste teilt die
Reihe von links nach rechts. Schließt du die linke App unten, nutzt die
rechte die ganze Breite. Beim erneuten Öffnen steht die linke wieder
links. Leere Reihen entfallen. HyprMac startet dabei keine Apps.

Die Liste ersetzt die einzelnen Zuweisungen mit `rule`. Setze Ausnahmen
davor. Im Beispiel bleibt ein Fenster mit `Popup` im Titel frei beweglich
auf dem aktuellen Workspace. Das erste passende Fenster pro App erhält
den freien Platz auf Workspace 6. Für weitere Fenster gelten die übrigen
[Fensterregeln](#fensterregeln). Ein Reload holt bereits bekannte Fenster
auf anderen Workspaces nicht herüber.

Verwende jede Bundle-ID nur einmal über alle App-Listen hinweg. Beide
Listen und jede Reihe müssen lückenlos und nicht leer sein. Gibst du
`weights` an, braucht jede Reihe genau eine positive, endliche Zahl.
Die Summe muss nicht 100 ergeben. Bei einem Fehler bleibt die letzte
gültige Konfiguration aktiv. Hinweise zu weiteren Fenstern, Größen und
Layoutwechseln findest du unter [Workspaces](Workspaces.md#feste-app-plätze).

## Fensterregeln

Mit `rule` entscheidest du, wohin ein **neu erkanntes Fenster** gehört
und ob HyprMac es kachelt. Die Bundle-ID ist die eindeutige Kennung
einer App. Du findest sie bei laufendem Tiling im [Status](#fehler-finden)
unter `windows[].app`. Übernimm sie einschließlich Groß- und Kleinschreibung.

```lua
rule("com.apple.Terminal", "", true, "SSH")
rule("com.apple.Terminal", "code", false)
```

HyprMac liest die Regeln von oben nach unten. **Der erste Treffer gewinnt.**
Deshalb steht die Ausnahme vor der allgemeinen Regel.

1. Enthält der Fenstertitel beim Erfassen den Text `SSH`, bleibt das
   Terminal auf dem aktuellen Workspace (`""`) und lässt sich frei
   bewegen (`true`). Der Titelvergleich beachtet Groß- und Kleinschreibung
   und sucht einen wörtlichen Teil des Titels.
2. Alle anderen neuen Terminalfenster landen gekachelt (`false`) auf
   `code`. Das vierte Argument fehlt hier, also ist der Titel egal.
   Mit dem Kürzel aus dem vorigen Abschnitt gelangst du über **⌃⌥C** dorthin.

Ändert sich der Titel erst nach dem Öffnen, greift die Ausnahme zu spät.
Auch ein Reload verteilt bekannte Fenster nicht neu. Teste eine geänderte
Regel mit einem **neuen Fenster**. Liegt das Ziel auf einem inaktiven
macOS-Schreibtisch, bleibt das Fenster auf dem aktuellen Workspace.
Die Wahl zwischen frei und gekachelt gilt trotzdem.

Manche Programme haben keine Bundle-ID, etwa der Android-Emulator. Im
Status steht dann `app: ""`. Lass die Kennung leer und gib einen Teil des
Titels an:

```lua
rule("", "", true, "Android Emulator")
```

Eine leere Kennung trifft nur Fenster **ohne Bundle-ID**. Der Titel ist
dabei Pflicht, sonst lehnt HyprMac die Konfiguration ab.

## Vorschau pro App

Reagiert eine App beim Ziehen einer Trennlinie schnell, kann HyprMac ihr
Fenster direkt mitvergrößern. Für träge Apps gibt es eine Vorschau mit
einem Standbild. Ersetze die Beispielkennungen durch die jeweiligen
Bundle-IDs aus `windows[].app`.

```lua
live_resize("com.example.editor")
stream("com.example.chat")
```

- `live_resize` passt benachbarte Fenster schon während des Ziehens an.
  Dafür reichen die Bedienungshilfen.
- `stream` benötigt zusätzlich die [Freigabe zur Bildschirmaufnahme](GettingStarted.md#scstream-pro-app).
  Bei aktivem Tiling hält HyprMac für passende sichtbare Kacheln ein Bild
  im Arbeitsspeicher. Ist die Freigabe verweigert oder sind alle drei
  Animationszeiten null, arbeitet HyprMac ohne diese Vorschau.

Beide Listen sind anfangs leer. Sie akzeptieren exakte IDs ohne Platzhalter.
Steht dieselbe App in beiden Listen, hat `live_resize` Vorrang. Entferne
die betreffende Zeile, um die Einstellung beim Speichern zurückzunehmen.

## Aktionen für die Suche

Mit `action` gibst du einem oder mehreren Befehlen einen Namen. Du findest
die Aktion danach in der [globalen Suche](GettingStarted.md#globale-suche),
auch ohne eigenes Tastenkürzel.

```lua
bind("ctrl+alt+cmd+p", "launcher.show")

action("Morning", function()
  run("workspace.focus", 1)
  for _, app in ipairs({"com.apple.mail", "com.apple.iCal"}) do
    run("app.open", app)
  end
end)

action("Calendar", "app.open", "com.apple.iCal")
bind("ctrl+alt+cmd+k", "action.run", "Calendar")
```

- In der Funktion startet `run` jeweils einen [Befehl](#befehle-für-bind)
  mit seinen Werten. HyprMac führt sie der Reihe nach aus und hört beim
  ersten Fehler auf. Manche Befehle, etwa `app.open`, bestätigen nur die Annahme.
  Der nächste Befehl wartet dann nicht, bis die App offen ist.
- Für einen einzelnen Befehl genügt die Kurzform wie bei `Calendar`.
- `action.run` startet eine Aktion über ein Kürzel, die CLI oder MCP.
- Jeder Name ist einmalig. Eine Aktion kann keine andere Aktion starten.

HyprMac ruft die Funktion schon beim Laden auf und merkt sich die Befehle.
Tippfehler fallen dadurch sofort auf. Die Funktion kann den Zustand beim
späteren Start nicht abfragen, etwa welches Fenster gerade offen ist.

## Befehle für bind

Die Beispiele zeigen jeweils den Befehlsnamen und alle Argumente.
Setze sie in `bind` hinter die Taste. So belegst du etwa **⌃⌥←** mit
dem ersten Befehl aus der Tabelle.

```lua
bind("ctrl+alt+left", "window.focus", "left")
```

### Fenster

Statt `"focused"` kannst du eine Fenster-ID aus `windows[].id` angeben.
Für eine dauerhafte Belegung ist `"focused"` meist sinnvoller, weil sich
die ID beim erneuten Öffnen ändert. Richtungen heißen `"left"`, `"right"`,
`"up"` und `"down"`.

| Befehl mit Beispielwerten | Wirkung |
| --- | --- |
| `"window.focus", "left"` | Linken Nachbarn fokussieren. Auch `"next"` oder eine Fenster-ID ist möglich. |
| `"window.activate", "4711-1766500000-42"` | Ein beliebiges offenes Fenster über seine ID nach vorn holen, auch minimiert oder bei pausiertem Tiling. |
| `"window.swap", "focused", "up"` | Mit der Kachel darüber tauschen. |
| `"window.move_monitor", "focused", "right"` | Auf den rechten Monitor verschieben und dem Fenster folgen. |
| `"window.move", "focused", "code"` | Auf den Workspace `code` verschieben. |
| `"window.maximize", "focused", "toggle"` | Vorübergehend maximieren. Auch `"on"` und `"off"` sind möglich. |
| `"window.set_floating", "focused", true` | Frei bewegen. Mit `false` wieder einkacheln. |
| `"window.resize_step", "focused", "down", 40` | Um 40 Punkte höher machen. Ganze Schritte ab 2. Rechts und unten vergrößern, links und oben verkleinern. |
| `"window.drop", "focused", 600, 400` | Am Punkt `x, y` ablegen, wie beim Ziehen mit der Maus. |
| `"window.resize", "focused", 80, 60, 900, 600` | Zielrahmen als `x, y, Breite, Höhe` angeben. Breite und Höhe müssen positiv sein. |

Koordinaten sind Punkte, gemessen von der linken oberen Ecke des
Hauptmonitors. Nach rechts wächst x, nach unten y. Auf weiteren Monitoren
können die Werte negativ sein.

### Workspaces und Layouts

| Befehl mit Beispielwerten | Wirkung |
| --- | --- |
| `"workspace.focus", "code"` | Zu `code` wechseln und bei Bedarf anlegen. |
| `"workspace.next"` | Zum nächsten belegten Workspace wechseln. |
| `"workspace.previous"` | Zum vorherigen belegten Workspace wechseln. |
| `"workspace.last"` | Zum zuletzt verlassenen Workspace zurückkehren, auch wenn er leer ist. |
| `"workspace.set_rule", "code", "main", "master"` | Monitor und Startlayout temporär setzen. Alle drei Werte sind Pflicht. |
| `"workspace.clear_rule", "code"` | Monitorbindung und feste App-Plätze temporär entfernen. |
| `"workspace.set_apps", "code", "2:com.example.a,com.example.b+com.example.c"` | App-Reihen einer vorhandenen Workspace-Regel bis zum Reload ersetzen. Komma trennt Reihen, Plus trennt Apps. Hier ist die obere Reihe doppelt so hoch. |
| `"workspace.clear_apps", "code"` | Nur die festen App-Plätze temporär entfernen. |
| `"layout.set", "master"` | `"master"` oder `"dwindle"` auf dem aktiven Workspace wählen. |
| `"layout.ratio", 0.65` | Anteil der Hauptspalte oder der ersten Dwindle-Teilung auf 65 % setzen. Erlaubt sind `0.1` bis `0.9`. |

`next`, `previous` und `last` bleiben auf dem aktiven Monitor und dessen
aktuellem macOS-Schreibtisch. `workspace.focus` mit dem Argument `"last"`
öffnet dagegen einen Workspace mit dem Namen `last`.

### Schreibtisch und Vorschau

| Befehl mit Beispielwerten | Wirkung |
| --- | --- |
| `"desktop.reveal", "toggle"` | Rechten Rand für Schreibtischsymbole freigeben oder schließen. Auch `"on"` und `"off"` sind möglich. |
| `"desktop.preview", false` | Umrisse beim Ziehen ausblenden. `true` blendet sie ein. |
| `"desktop.refresh"` | Fenster neu erfassen. |
| `"desktop.enable", false` | Tiling pausieren. Dabei werden alle Kürzel frei. Zum Fortsetzen im Menü **Tiling starten** wählen oder über die CLI `hyprmacctl desktop enable true` ausführen. |
| `"animation.live_resize", "com.example.editor", true` | Direkte Größenänderung für diese App einschalten, mit `false` ausschalten. |
| `"animation.stream", "com.example.chat", true` | Standbildvorschau für diese App einschalten, mit `false` ausschalten. |

`desktop.preview`, beide `animation`-Befehle und die temporären
Monitorregeln gelten bis zum nächsten erfolgreichen Laden der Datei oder
Neustart. Für dauerhafte Änderungen nutze die Deklarationen oben.

### App und Diagnose

| Befehl mit Beispielwerten | Wirkung |
| --- | --- |
| `"launcher.show"` | Die [globale Suche](GettingStarted.md#globale-suche) öffnen oder schließen. |
| `"launcher.list"` | Einträge der Suche mit ihren Befehlen abfragen. |
| `"action.run", "Calendar"` | Eine [benannte Aktion](#aktionen-für-die-suche) ausführen. |
| `"app.open", "com.apple.mail"` | Eine installierte App über ihre Bundle-ID öffnen oder nach vorn holen. |
| `"config.reload"` | Die Konfiguration sofort neu laden. |
| `"app.login", true` | Bei der Anmeldung öffnen. Mit `false` wieder ausschalten. |
| `"voice.status"` | Diktatstatus ohne Audio oder Text lesen. |
| `"voice.start"` | Diktat bei HyprVoice anfragen und im Overlay bestätigen. |
| `"voice.stop"` | Abschluss und Einfügen anfragen und im Overlay bestätigen. |
| `"voice.cancel"` | Diktat verwerfen oder Rückfrage schließen. |
| `"voice.copy"` | Lokales Kopieren im Overlay bestätigen. |
| `"voice.settings"` | Einstellungen der laufenden Diktier-App öffnen. |
| `"voice.dictionary"` | Wörterbuch lokal öffnen. |
| `"voice.context", "com.example.editor", "local"` | Feldkontext für eine App zur lokalen Bestätigung vorschlagen. Weitere Werte sind `"off"`, `"cloud"` und `"lua"`. |
| `"voice.word.set", "*", "HyprVoice", '["Hyper Voice"]', "local"` | Persönlichen Eintrag zur lokalen Bestätigung vorschlagen. |
| `"voice.word.favorite", "*", "HyprVoice", "on"` | Favoritenstatus anfragen. Mit `"off"` wieder entfernen. |
| `"voice.reset_usage"` | Zurücksetzen aller Wortzähler zur lokalen Bestätigung vorschlagen. |
| `"voice.word.remove", "*", "HyprVoice"` | Entfernen des persönlichen Eintrags anfragen. |
| `"voice.chatgpt"` | ChatGPT-Einstellungen öffnen. Die Anmeldung startest du dort selbst. |
| `"voice.preference", "model", "whisper-base"` | Whisper Base bis zum Beenden oder bis zur Rückkehr zu Lua anfragen. |
| `"voice.reset"` | Rückkehr zur aktuellen Lua-Konfiguration anfragen. |
| `"voice.download", "parakeet"` | Parakeet zum Laden vorschlagen. |
| `"voice.cancel_download"` | Abbruch eines laufenden Modelldownloads anfragen. |
| `"voice.reload"` | Konfiguration von HyprVoice neu laden. |
| `"voice.update.status"` | Update-Einstellungen von HyprVoice abfragen. |
| `"voice.update.check"` | Updates für HyprVoice manuell prüfen. |
| `"voice.update.automatic", true` | Tägliche Prüfung für HyprVoice aktivieren. Mit `false` ausschalten. |
| `"voice.quit"` | Inaktives HyprVoice beenden. |
| `"app.new_terminal"` | Ein neues HyprTerm-Fenster mit eigener Shell öffnen. |
| `"app.open_terminal_tool", "stats"` | Das in HyprTerm definierte Werkzeug starten oder zurückholen. |
| `"app.close_terminal"` | Das aktive HyprTerm-Fenster schließen. Bei laufenden Jobs fragt HyprTerm nach. |
| `"terminal.scroll", "-20"` | Im fokussierten Terminal 20 Zeilen zurückblättern. Auch `"top"` und `"bottom"` sind möglich. |
| `"terminal.session.show"` | Die Sitzungsauswahl öffnen. |
| `"terminal.session.background"` | Das aktive Terminal in den Hintergrund legen. |
| `"terminal.update.status"` | Update-Einstellungen von HyprTerm abfragen. |
| `"terminal.update.check"` | Updates für HyprTerm manuell prüfen. |
| `"terminal.update.automatic", true` | Tägliche Prüfung für HyprTerm aktivieren. Mit `false` ausschalten. |
| `"terminal.session.list"` | ID, Nummer und Status der Sitzungen auflisten. |
| `"terminal.session.activate", "67f69cba-f38b-443e-9573-134b4bfe8362"` | Eine Sitzung über ihre aktuelle ID zurückholen. |
| `"terminal.copy"` | Im aktiven HyprTerm-Fenster um das Kopieren der Auswahl bitten. |
| `"terminal.paste"` | Im aktiven HyprTerm-Fenster um das Einfügen von Text bitten. |
| `"terminal.view.open", "background"` | Die Darstellung des aktiven Fensters öffnen. Bereiche sind `"background"`, `"colors"` und `"font"`. |
| `"terminal.view.set", "font_size", "18"` | Nur in diesem Fenster die Schriftgröße ändern. |
| `"terminal.view.shader", "hot-pink-clouds", "speed", "0.4"` | Einen Regler für ein bestimmtes Motiv ändern. |
| `"terminal.view.save"` | Die Anpassungen dieses Fensters als Standard für neue Fenster speichern. |
| `"terminal.view.restore"` | Den gespeicherten Standard für dieses Fenster laden. |
| `"terminal.view.reset"` | Die beim Start gelesenen Lua-Werte für dieses Fenster verwenden. |
| `"app.permissions"` | Systemeinstellungen für Bedienungshilfen öffnen. |
| `"app.screen_permissions"` | Einstellungen zur Bildschirmaufnahme öffnen. |
| `"app.update.status"` | Update-Einstellungen von HyprMac abfragen. |
| `"app.update.check"` | Updates für HyprMac manuell prüfen. |
| `"app.update.automatic", true` | Tägliche Prüfung für HyprMac aktivieren. Mit `false` ausschalten. |
| `"app.quit"` | HyprMac beenden. |
| `"desktop.status"` | Zustand der laufenden App abfragen. |
| `"events.since", 0` | Verfügbare Ereignisse seit dem angegebenen Zähler abrufen. |

Ein Tastenkürzel zeigt keine Rückgabewerte an. Für Abfragen wie
`launcher.list`, `desktop.status` und `events.since` nutze [CLI oder MCP](GettingStarted.md#cli-und-mcp).

### HyprTerm

Installiere den [Fensterprototyp](HyprTerm.md#das-erste-native-fenster)
unter `/Applications/HyprTerm.app`. Aktiviere dann diese auskommentierte
Zeile der Vorlage in `~/.config/hyprmac/config.lua`.

```lua
bind("ctrl+alt+cmd+return", "app.new_terminal")
```

Bei aktivem Tiling öffnet **⌃⌥⌘↩** jedes Mal ein neues Fenster mit eigener
Sitzung. Alle Fenster teilen sich ein Symbol im Dock.
**⌃⌥↩** behält seine Belegung zum Maximieren.

Für lokale Menükürzel nutzt HyprTerm `~/.config/hyprterm/config.lua`.
Die [Vorlage](../Examples/terminal.lua) enthält diese vier Belegungen.

| Kürzel | Eintrag in HyprTerm |
| --- | --- |
| **⌘C** | `bind("cmd+c", "terminal.copy")` |
| **⌘V** | `bind("cmd+v", "terminal.paste")` |
| **⌘W** | `bind("cmd+w", "app.close_terminal")` |
| **⌘P** | `bind("cmd+p", "terminal.session.show")` |

Optional legt `bind("cmd+b", "terminal.session.background")` auch eine freie
Shell direkt in den Hintergrund. Jede Aktion darf einmal an `cmd` und einen eigenen Buchstaben von `a` bis `z`
gebunden sein. HyprTerm liest die Datei für jedes neue Fenster. Ohne Eintrag bleibt
das Kürzel frei. Im aktiven Terminal wirken die lokalen Tasten direkt.
Ein Binding in HyprMac würde die Taste systemweit reservieren und für
Kopieren oder Einfügen eine [Rückfrage](Control.md#unabhängige-ipc-server) auslösen.

Für [direkte Programmstarts](HyprTerm.md#werkzeuge-starten) definierst du in der persönlichen
HyprTerm-Datei zum Beispiel `tool("stats", { program = "btop" })`. Ergänze
dort `bind("cmd+alt+b", "app.open_terminal_tool", "stats")` für das lokale
Kürzel. Optional trägst du in `~/.config/hyprmac/config.lua` ein globales
Kürzel ein, etwa `bind("ctrl+alt+cmd+b", "app.open_terminal_tool", "stats")`.

In `~/.config/hyprterm/config.lua` wählst du mit
`option("link_target", "new_window")` das Ziel für den
[⌘-Klick auf Weblinks](HyprTerm.md#weblinks-öffnen). Standardmäßig öffnet
sich jedes Mal ein neues HyprBrowser-Fenster. Mit `"new_tab"` nutzt du das
zuletzt aktive Fenster, mit `"window:Terminal"` ein benanntes Fenster.

In derselben HyprTerm-Datei steuern `background_opacity` und `background_shader`
den [Terminalhintergrund](HyprTerm.md#hintergrund-und-deckkraft).
Mit `option("background_opacity", 0.8)` erhältst du 80 % Deckkraft.
Für pinke Wolken ergänze `option("background_shader", "hot-pink-clouds")`.
Auch `font_family`, `font_size`, `foreground_color`, `background_color` und
`cursor_color` gehören in die persönliche Datei. Unter
[Darstellung](HyprTerm.md#darstellung-pro-fenster) kannst du sie für ein
Fenster ändern und bei Bedarf als Standard speichern. Die Befehle
`terminal.view.*` in der Tabelle sind für globale Bindings in HyprMac gedacht.

### HyprAvatar

Diese Kürzel gehören in `~/.config/hyprmac/config.lua` und gelten in jeder
App. Nur `avatar.activate` startet [HyprAvatar](HyprAvatar.md) bei Bedarf,
für alle anderen Befehle muss die App laufen. Eigene Lichtstimmungen und
Kürzel für das Bühnenfenster legst du in der
[eigenen Lua-Datei](HyprAvatar.md#lua-konfiguration) an.

```lua
bind("ctrl+alt+cmd+a", "avatar.activate")
```

| Befehl mit Beispielwerten | Wirkung |
| --- | --- |
| `"avatar.status"` | Szene, Figur, Kamera und verfügbare Lichtstimmungen abfragen. |
| `"avatar.activate"` | Die Bühne öffnen und nach vorn holen. Startet HyprAvatar bei Bedarf. |
| `"avatar.light", "stage"` | Lichtstimmung wählen. Eingebaut sind `"holodeck"`, `"day"`, `"studio"`, `"evening"`, `"stage"` und `"night"`. |
| `"avatar.effect", "confetti"` | [Effekt](HyprAvatar.md#effekte) abspielen. Weitere Werte sind `"fireworks"`, `"sparkle"`, `"pulse"`, `"spotlight"`, `"beam"` und `"snow"`. |
| `"avatar.say", "Hallo zusammen!"` | Die Figur [sprechen](AvatarTalks.md#sprechen) lassen. |
| `"avatar.silence"` | Das Sprechen beenden. |
| `"avatar.console", "toggle"` | Die [Regie](HyprAvatar.md#regie) öffnen oder schließen. Weitere Werte sind `"on"` und `"off"`. |
| `"avatar.microphone", "toggle"` | Die Lippen der [Stimme im Mikrofon](AvatarTalks.md#selbst-durch-die-figur-sprechen) folgen lassen oder damit aufhören. Weitere Werte sind `"on"` und `"off"`. |
| `"avatar.voice.list"` | Modelle, Stimmen und Sprachen lesen. |
| `"avatar.voice.set", '{"voice":"Puck"}'` | [Stimme](AvatarTalks.md#stimme), Modell, Sprache oder Sprechweise wählen. |
| `"avatar.voice.key"` | Nach dem Schlüssel für die [Stimme](AvatarTalks.md#stimme) fragen. |
| `"avatar.gesture", "wave"` | Geste abspielen. Weitere Werte sind `"nod"`, `"shake"`, `"present"`, `"think"`, `"cheer"`, `"bow"`, `"welcome"`, `"clap"`, `"shrug"` und `"surprise"`. |
| `"avatar.mood", "happy"` | Bleibende [Stimmung](HyprAvatar.md#stimmung) wählen. Weitere Werte sind `"curious"`, `"serious"`, `"sad"`, `"sleepy"` und `"neutral"`. |
| `"avatar.camera", "half"` | Bildausschnitt wählen. Weitere Werte sind `"auto"`, `"full"`, `"close"`, `"wide"` und `"side"`. |
| `"avatar.move", -1.5, 0` | Zu einer Stelle in Metern gehen. |
| `"avatar.turn", 30` | Die Figur in Grad drehen. `0` blickt ins Publikum. |
| `"avatar.scene.set", '{"ambient":0.5}'` | Einzelne Werte der [Szene](HyprAvatar.md#szene-ändern) als JSON ändern. |
| `"avatar.scene.reset"` | Zur Szene aus der Lua-Datei von HyprAvatar zurückkehren. |
| `"avatar.photo.set", '{"file":"/Users/me/bay.jpg"}'` | Ein [Foto oder Video](HyprAvatar.md#foto-als-hintergrund) hinter die Szene legen. |
| `"avatar.photo.remove"` | Zum Hintergrund ohne Foto zurückkehren. |
| `"avatar.display.set", '{"file":"/Users/me/sales.png"}'` | Eine Folie auf dem [Präsentationsdisplay](AvatarTalks.md#präsentationsdisplay) zeigen. |
| `"avatar.display.remove"` | Die Anzeige schließen. |
| `"avatar.deck.open", '{"file":"/Users/me/talk.pdf"}'` | Einen [Vortrag](AvatarTalks.md#vorträge) beginnen. |
| `"avatar.deck.go", "next"` | Weiterblättern, auch `previous`, `first`, `last`, `play`, `pause` oder eine Zahl. |
| `"avatar.deck.close"` | Den Vortrag beenden. |
| `"avatar.film.export", '{"file":"/Users/me/talk.mp4"}'` | Den offenen Vortrag als [Film](AvatarTalks.md#film) speichern. |
| `"avatar.film.export", '{"file":"/Users/me/talk.pdf"}'` | Die Folien des offenen Vortrags als [PDF](AvatarTalks.md#folien-als-pdf) speichern. |
| `"avatar.film.cancel"` | Den laufenden Export abbrechen. |
| `"avatar.notice.set", '{"title":"Pause"}'` | Einen [Hinweis](HyprAvatar.md#hinweise) einblenden. |
| `"avatar.notice.remove", "n1"` | Einen Hinweis wegnehmen. |
| `"avatar.recap"` | Der [Rückblick](HyprAvatar.md#rückblick) auf das beobachtete Projekt. |
| `"avatar.watch", "teashop"` | Ein [Projekt beobachten](HyprAvatar.md#ein-projekt-beobachten), mit `"off"` damit aufhören. |
| `"avatar.use", "axo"` | Installierte Figur, Raum oder Firmendesign zeigen. Eingebaut sind `"axo"`, `"construct"` und `"hologram"`. |
| `"avatar.prop.list"` | Requisiten mit Prompt und Funktionen lesen. |
| `"avatar.prop.set", '{"id":"lucky-wheel","x":1.2}'` | Eine [Requisite](HyprAvatar.md#add-ons) aufstellen oder verschieben. |
| `"avatar.prop.call", "lucky-wheel", "spin", '{"field":3}'` | Eine Funktion einer Requisite aufrufen. |
| `"avatar.prop.remove", "lucky-wheel"` | Eine Requisite von der Bühne nehmen. |
| `"avatar.addon.list"` | Installierte Add-ons lesen. |
| `"avatar.addon.install", "/Users/me/lucky-wheel"` | Ein Add-on einspielen oder erneuern. |
| `"avatar.addon.remove", "lucky-wheel"` | Ein Add-on entfernen. |
| `"avatar.addon.call", "tin-robot", "glow", '{"level":0.2}'` | Eine Funktion der Figur oder des Raums aufrufen. |
| `"avatar.picture"` | Das aktuelle Bild als PNG speichern. |
| `"avatar.reload"` | Die Lua-Konfiguration von HyprAvatar neu laden. |
| `"avatar.quit"` | HyprAvatar beenden. |

### HyprBrowser

Die folgende Belegung gehört in `~/.config/hyprmac/config.lua`.
Für die separate [Browser-Vorlage](../Examples/browser.lua) findest du
die Anleitung im [Browser-Schnellstart](BrowserGettingStarted.md#freiwillige-lua-konfiguration).

HyprMac kann ein benanntes Browserfenster mit einem globalen Kürzel
öffnen. Falls der installierte Browser beendet ist, startet ihn
`browser.window.activate` beim Aufruf mit einem Fensternamen. Für die
anderen Befehle muss der Browser bereits laufen. Vergib jedes globale
Kürzel nur in einer der beiden Apps.

```lua
bind("cmd+ctrl+alt+1", "browser.window.activate", "Development")
```

In den Beispielen ist `Docs` ein benanntes Fenster. Als Ziel kannst du
auch seine UUID oder `"current"` für das aktive Browserfenster verwenden.
Ein Browser-Workspace ist ein Profil. Jedes Fenster behält pro Profil
seine eigene Tab-Liste. Ersetze die Beispiel-UUID bei `browser.tab.select`
durch die ID aus `hyprmacctl browser tab list Docs 0`. Die
[Pin-Kürzel](../Examples/browser.lua) sind auskommentiert. Entferne
`--` vor den gewünschten Zeilen in deiner Browserkonfiguration.
Ein [fensterweiter Pin](BrowserInteraction.md#angeheftete-tabs) behält
beim Profilwechsel seine ursprünglichen Website-Daten.

| Befehl mit Beispielwerten | Wirkung |
| --- | --- |
| `"browser.window.activate", "Docs"` | Das Fenster öffnen oder fokussieren. |
| `"browser.window.toggle", "Docs"` | Fenster aus- oder einblenden, bei Bedarf wieder öffnen. |
| `"browser.window.mode", "Docs", "minimal"` | Ansicht für dieses Fenster wählen. Weitere Werte sind `"vertical"`, `"horizontal"`, `"content"` und `"configured"` für die Lua-Vorgabe. |
| `"browser.window.new"` | Ein unbenanntes Fenster öffnen. |
| `"browser.window.rename", "current", "Docs"` | Dem aktiven Fenster einen eindeutigen Namen geben. |
| `"browser.window.close", "Docs"` | Das Fenster schließen. Bei benannten Fenstern bleibt die Sitzung erhalten. |
| `"browser.window.resolve_close", "4915C343-C86C-4610-B350-A6D5E4E24A8C", "cancel"` | Eine [offene Rückfrage](Control.md#schließen-mit-bestätigung) über ihre einmalige Anforderungs-ID abbrechen. `"discard"` verwirft nach ausdrücklicher Bestätigung alle Tabs des unbenannten Fensters. |
| `"browser.workspace.create", "work"` | Ein Profil anlegen. |
| `"browser.workspace.switch", "Docs", "work"` | Nur das Fenster `Docs` ins Profil `work` wechseln. |
| `"browser.tab.new", "Docs"` | Einen leeren Tab öffnen und die Adressleiste fokussieren. |
| `"browser.link.open", "new_window", "https://swift.org"` | Einen HTTP- oder HTTPS-Link in einem eigenen Fenster öffnen. Auch `"new_tab"` und `"window:Terminal"` sind möglich. |
| `"browser.tab.open", "Docs", "https://swift.org"` | Eine Adresse in einem neuen Tab öffnen. |
| `"browser.tab.select", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C"` | Einen Tab anhand seiner UUID auswählen. |
| `"browser.tab.pin", "Docs", "current", "workspace"` | Den Tab in seinem Profil anheften. Mit `"window"` ist er in allen Profilen von `Docs` sichtbar. Erneut aufrufen, um den Bereich zu wechseln. |
| `"browser.tab.configure_pin", "Docs", "current", "https://swift.org", "Swift", "📚"` | Startadresse, Name und Icon setzen. Ein leerer String löscht den Namen oder das Icon. |
| `"browser.tab.open_start", "Docs", "current"` | Die Startseite in einem normalen Tab des Herkunftsprofils öffnen und zu diesem Profil wechseln. |
| `"browser.tab.unpin", "Docs", "current"` | Den Pin loslösen und den Tab im Herkunftsprofil behalten. |
| `"browser.tab.close", "Docs", "current"` | Einen Pin entladen oder einen normalen Tab schließen. Erst ohne weitere sichtbare Tabs oder Pins schließt auch das Fenster. |
| `"browser.tab.next", "Docs"` | Zum nächsten Tab wechseln, am Ende zum ersten. |
| `"browser.tab.previous", "Docs"` | Zum vorherigen Tab wechseln, am Anfang zum letzten. |
| `"browser.address", "Docs"` | Die Adressleiste fokussieren. |
| `"browser.location.show", "Docs", "current"` | Schwebende Adressleiste für den aktuellen Tab öffnen. Mit `"new"` erst beim Bestätigen einen Tab anlegen. |
| `"browser.location.open", "Docs", "new", "swift concurrency"` | Eine Adresse oder eine Websuche öffnen. Mit `"current"` im gewählten Tab navigieren. |
| `"browser.location.cancel", "Docs"` | Eingabe verwerfen und die Tabs unverändert lassen. |
| `"browser.navigate", "Docs", "https://swift.org"` | Eine Adresse im ausgewählten Tab öffnen. |
| `"browser.back", "Docs"` | Im Seitenverlauf zurückgehen. |
| `"browser.forward", "Docs"` | Im Seitenverlauf vorwärtsgehen. |
| `"browser.reload", "Docs"` | Die Seite neu laden. |
| `"browser.stop", "Docs"` | Den Ladevorgang anhalten. |
| `"browser.edit", "current", "copy"` | Auswahl im aktiven Browserfenster kopieren. Weitere Aktionen sind `"cut"`, `"paste"`, `"select_all"`, `"undo"` und `"redo"`. |
| `"browser.config.reload"` | Die Lua-Konfiguration des Browsers neu laden. |
| `"browser.update.status"` | Update-Einstellungen von HyprBrowser abfragen. |
| `"browser.update.check"` | Updates für HyprBrowser manuell prüfen. |
| `"browser.update.automatic", true` | Tägliche Prüfung für HyprBrowser aktivieren. Mit `false` ausschalten. |
| `"browser.quit"` | HyprBrowser beenden und offene Sitzungen behalten. |
| `"browser.status"` | Fenster und Profile abfragen. |
| `"browser.tab.list", "Docs", 0` | Bis zu 20 Tabs ab Index 0 abfragen. |
| `"browser.tab.search", "Docs", "swift", 0` | Titel, Adressen, Pin-Namen und Startadressen der sichtbaren Tabs durchsuchen und die ersten 20 Treffer abfragen. |

### T3 Code im Browser

Die [T3-Befehle](Control.md#t3-code) benötigen ein geöffnetes Fenster.
Die UUIDs sind Beispiele. Für `send` gilt die ausgewählte Tab-ID, für
Projekte und Threads der kurzlebige Schlüssel aus `browser.t3.catalog`.
Lege keine vertraulichen Nachrichten oder Anmeldedaten in Lua ab.
Web-App und Suche finden den laufenden T3-Desktop automatisch. Der Port
gehört in kein Binding. **⌘L** und **⌘T** bleiben frei belegbar.

| Befehl mit Beispielwerten | Wirkung |
| --- | --- |
| `"browser.t3.search", "Docs", "@t3 swift"` | Titel und Projekte mit der lokalen MCP-Freigabe des aktiven Profils durchsuchen. |
| `"browser.t3.open_web", "Docs", "new", "t3-thread://v2/env/thread:123"` | Thread in der lokalen Web-App öffnen. Mit `"current"` eine normale Webseite ersetzen. |
| `"browser.t3.open", "Docs", "tab", "t3-thread://v2/env/thread:123"` | In Docs öffnen. Mit `"window"` ein eigenes Fenster aktivieren. |
| `"browser.t3.origin", "Docs"` | Zum Herkunftsprofil eines T3-Pins wechseln. |
| `"browser.t3.connect", "Docs", "https://server.example/mcp"` | Anmeldung für das gewählte Profil anfordern. |
| `"browser.t3.disconnect", "Docs"` | Verbindung des Profils trennen. |
| `"browser.t3.status", "Docs"` | Bearbeitungsstand und Freigaben abfragen. |
| `"browser.t3.refresh", "Docs"` | Neueste Nachrichten laden. |
| `"browser.t3.earlier", "Docs"` | Ältere Nachrichten nachladen. |
| `"browser.t3.projects", "Docs", "first"` | Erste Projektseite laden. Mit `"next"` weiterblättern. |
| `"browser.t3.threads", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C", "first"` | Threads des Projekts laden. Mit `"next"` weiterblättern. |
| `"browser.t3.catalog", "Docs"` | Geladene Listen mit Schlüsseln abfragen. |
| `"browser.t3.choose", "Docs", "tab", "4915C343-C86C-4610-B350-A6D5E4E24A8C"` | Einen gelisteten Thread als Tab oder mit `"window"` im eigenen Fenster öffnen. |
| `"browser.t3.receipt", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C"` | Den letzten Schreibauftrag per `requestID` prüfen. |
| `"browser.t3.lookup", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C"` | Einen unbestätigten Start bei T3 nachschlagen. |
| `"browser.t3.reviewed", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C"` | Nach manueller Prüfung die Schreibsperre für diese Anfrage aufheben. |
| `"browser.t3.send", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C", "Bitte zusammenfassen"` | Eine Nachricht in diesem Tab senden. |
| `"browser.t3.launch", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C", "Bitte prüfen"` | Thread im angegebenen Projekt starten. |

Für Abfragen mit Rückgabewerten eignen sich die
[Browserbefehle über CLI und MCP](Control.md#browserbefehle).

## Verfügbares Lua

Bei jedem Laden beginnt HyprMac mit einer frischen LuaJIT-Umgebung.
Du kannst Variablen, Tabellen, Schleifen, Bedingungen und eigene Funktionen
verwenden, um deine Konfiguration zusammenzustellen.

```lua
local function arrows(prefix, step)
  for _, dir in ipairs({"left", "right", "up", "down"}) do
    bind(prefix .. dir, "window.resize_step", "focused", dir, step)
  end
end

arrows("ctrl+cmd+", 40)
arrows("ctrl+cmd+shift+", 10)
```

Mit **⌃⌘ + Pfeil** änderst du die Größe um 40 Punkte, mit zusätzlichem
**Shift** um 10 Punkte. In der Standardbelegung dienen diese Kombinationen
der Größenänderung und dem Monitorwechsel. Ersetze dort die entsprechenden
Zeilen, wenn du lieber zwei Schrittweiten nutzen möchtest.

| Verfügbar | Namen |
| --- | --- |
| HyprMac | `option`, `bezier`, `bind`, `action`, `run`, `workspace`, `rule`, `live_resize`, `stream` |
| Hilfsfunktionen | `pairs`, `ipairs`, `tostring`, `tonumber` |
| Bibliotheken | `math`, `string`, `table` |

`require`, `dofile`, `os`, `io` und `print` stehen nicht zur Verfügung.
HyprMac sammelt beim Einlesen nur Deklarationen. Ein `bind` erwartet einen
Befehlsnamen und feste Argumente. Die Funktion einer
[Aktion](#aktionen-für-die-suche) läuft ebenfalls nur beim Laden.
Lua-Funktionen als Reaktion auf ein Fensterereignis unterstützt HyprMac
derzeit nicht.

Die Datei darf maximal 256 KiB Lua-Quelltext enthalten. Die gesammelten
Deklarationen müssen zusammen unter 64 KiB bleiben. HyprMac begrenzt die
Auswertung auf eine Million Lua-Anweisungen und beendet den Prozess nach
zwei Sekunden, falls er dann noch läuft.

## Fehler finden

Im HyprMac-Menü siehst du die letzte Fehlermeldung. Bleib mit dem Zeiger
darauf, um den vollständigen Text zu lesen. Meldungen von Lua nennen Zeile und
Grund, aber nie den Text deiner Datei, denn dort können Schlüssel stehen. **Konfiguration neu laden**
liest die Datei auf Wunsch sofort wieder ein.

Im Terminal zeigt dir dieser Befehl bei laufender App den aktuellen Stand.

```sh
hyprmacctl desktop status
```

Im entpackten Release-Ordner verwende `./hyprmacctl`. Nach einem lokalen
Build findest du das Programm im Projekt unter `.build/release/hyprmacctl`.

Prüfe zuerst `configError`. Ist der Wert leer, wurde beim letzten Laden
kein Fehler gemeldet. `enabled` zeigt, ob Tiling aktiv ist, `trusted` die
Freigabe für Bedienungshilfen. Mit `hyprmacctl config reload` kannst du
das erneute Laden auch im Terminal auslösen.

| Meldung oder Symptom | So gehst du vor |
| --- | --- |
| `config.lua:12: …` | Sieh in Zeile 12 und am Ende der Zeile davor nach. Stimmen Anführungszeichen, Kommas und Klammern? |
| `Invalid shortcut` | Prüfe die Tastennamen und entferne Leerzeichen um `+`. `shift` allein genügt nicht. |
| `Duplicate key binding` | Suche auch in Schleifen nach derselben Kombination. `alt` und `option` zählen als dieselbe Taste. |
| `Shortcut unavailable` | Eine andere App oder macOS kann das Kürzel bereits belegen. Wähle eine freie Kombination. |
| `Unknown command or invalid arguments` | Vergleiche Schreibweise und Anzahl der Werte mit der [Befehlsliste](#befehle-für-bind). In Lua heißt es `layout.set` mit Punkt. |
| `Duplicate workspace name` | Fasse beide Monitorregeln zusammen. Prüfe auch Nummern in Anführungszeichen. |
| `Lua configuration timed out` | Die Auswertung dauerte länger als zwei Sekunden. Vereinfache aufwendige Suchmuster und große Schleifen. |
| `Lua interpreter failed` | LuaJIT endete ohne Meldung. Prüfe die Installation und lade die Konfiguration neu. |
| Die Datei wird nicht geladen. | Prüfe den Dateinamen inklusive Endung und den LuaJIT-Pfad `/opt/homebrew/opt/luajit/bin/luajit`. |
| Ein Kürzel reagiert nicht. | Starte Tiling im Menü. Beim Pausieren gibt HyprMac alle Kürzel frei. Fehler beim Ausführen stehen unter `error`. |

**Änderung zurücknehmen.** Bei einem Fehler im laufenden Betrieb bleibt
die vorige gültige Konfiguration aktiv. Beim nächsten App-Start liest
HyprMac wieder die Datei auf der Festplatte. Korrigiere sie deshalb vor
dem Neustart. Du kannst einzelne Zeilen mit `--` auskommentieren.

**Zurück zu den Standardwerten.** Eine leere oder entfernte Datei setzt
die Optionen zurück und gibt alle globalen Tastenkürzel frei. Für die
vorgeschlagenen Kürzel kopiere die [Vorlage](GettingStarted.md#tastatursteuerung).
