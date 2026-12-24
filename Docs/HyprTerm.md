# HyprTerm

[Systemaufbau](Architecture.md) · [Persistenz](Persistence.md) · [Command API](Control.md)

HyprTerm ist ein Terminalprototyp für Apple Silicon ab macOS 26 mit aktivem
SIP. Du kannst die App separat bauen. [HyprMac](GettingStarted.md),
[HyprBrowser](BrowserGettingStarted.md), [HyprVoice](HyprVoice.md) und
[HyprAvatar](HyprAvatar.md) laufen unabhängig davon.

## Bauen und starten

Ziehe `HyprTerm.app` aus der
[gemeinsamen DMG](https://github.com/frankhildebrandt/hyprmac/releases/latest) nach **Programme**.
LuaJIT ist enthalten. In `Extras` findest du `terminal.lua` und `hyprmacctl`.
Im App-Menü kannst du [nach Updates suchen und tägliche Prüfungen einschalten](GettingStarted.md#updates-mit-sparkle).
Beende deine Terminal-Sitzungen vor einem Update selbst.

Für den Einzelbuild brauchst du Xcode mit dem macOS-26-SDK, Swift ab 6.2, XcodeGen und Metal.
Starte im Stamm des vollständigen [Projekts](https://github.com/frankhildebrandt/hyprmac).
Die Vorbereitung lädt die festgelegten Versionen von Zig und Ghostty,
prüft die Archive und baut die Bibliotheken für das Terminal.

```sh
cd Experiments/HyprTerm/NativeWindow
bash ../GhosttyMetal/prepare.sh
bash build.sh
```

Kopiere aus diesem Verzeichnis `.build/xcode/Build/Products/Release/HyprTerm.app`
nach `/Applications/HyprTerm.app` und öffne die App in **Programme**. Der Build
installiert und startet sie nicht automatisch. Für Lua braucht dieser Build das
Homebrew-Paket `luajit` unter `/opt/homebrew/opt/luajit`. Die gemeinsame CLI
kannst du bei Bedarf im Projektstamm mit
`swift build -c release --product hyprmacctl` bauen.

## Fenster und Sitzungen

### Das erste native Fenster

Der [Fensterprototyp](../Experiments/HyprTerm/NativeWindow/README.md)
verbindet ein AppKit-Fenster mit einer Shell über ein Pseudoterminal (PTY).
Ghostty zeichnet den Inhalt mit Metal. Beim Ändern der Fenstergröße oder
der Pixeldichte passt HyprTerm das Textgitter und das Pseudoterminal an.

Bei Vollbildprogrammen wie HyprKeepr bleibt die bisherige Ansicht beim
Ziehen der Fensterkante kurz stehen, bis das Programm auf die neue Größe
reagiert. Nutzt es synchronisierte Ausgabe, zeigt HyprTerm den nächsten
Stand erst, wenn das Programm die Aktualisierung abschließt. Bleibt die
Abschlussmeldung aus, gibt HyprTerm die Anzeige nach 250 Millisekunden
wieder frei. Eingaben und Terminalantworten laufen währenddessen weiter.

Öffne weitere Terminals mit **Ablage → Neues Fenster** oder dem
[optionalen HyprMac-Kürzel](Lua.md#hyprterm) **⌃⌥⌘↩**. Alle Fenster
gehören zu einer App mit einem gemeinsamen Symbol im Dock. Jedes neue
Fenster erhält den Tastaturfokus, eine eigene Shell und eine eigene PTY.
Die anderen Sitzungen und ihre Darstellung bleiben erhalten.

Wenn HyprMac das Fenster kachelt, nutzt das Terminal auch den Platz der
Titelleiste. Die drei Fensterknöpfe verschwinden. Sobald das Fenster schwebt
oder du HyprMac pausierst oder beendest, erscheint die Titelleiste wieder.
Der Wechsel erhält den äußeren Fensterrahmen und die laufende Shell.

Jedes neue Fenster öffnet im persönlichen Ordner die interaktive
Login-Shell deines macOS-Benutzerkontos. Sie lädt ihre üblichen Startdateien,
bei zsh etwa `~/.zprofile` und `~/.zshrc`. Die lokalen Kürzel stammen aus der
[HyprTerm-Vorlage](../Examples/terminal.lua) für `~/.config/hyprterm/config.lua`.
Jedes neue Fenster liest die Datei erneut.

### Sitzungen im Hintergrund

Mit **⌘W** oder dem roten Schließen-Knopf schließt eine freie Shell sofort.
Auch eine angefangene Zeile am Prompt geht dabei verloren. Bei laufenden
oder angehaltenen Jobs, nach einem Programmwechsel durch `exec` und bei
unklarem Prozesszustand hast du drei Möglichkeiten.

- **Im Hintergrund weiterlaufen** entfernt das Fenster vom Schreibtisch.
  Shell und Programme arbeiten weiter. HyprTerm verarbeitet die Ausgabe
  und pausiert die Bildausgabe und den Shader.
- **Abbrechen** lässt alles geöffnet.
- **Sitzung beenden** kann Programme stoppen und ungespeicherte Daten verwerfen.

**Ablage → In den Hintergrund legen** erhält auch eine freie Shell.
Mit **⌘P** oder **Ablage → Sitzungen…** findest du offene und ausgeblendete
Terminals. Die zuletzt verwendete andere Sitzung steht oben. Suche nach
Programm, Arbeitsordner der Shell oder Nummer, etwa `#3`. Wähle mit ↑ und ↓
und drücke Return oder klicke einen Treffer an. Escape schließt die Suche.
Das gewählte Fenster erhält den Fokus und zeigt die aktuelle Ausgabe.

Sind alle Sitzungen im Hintergrund, öffnet ein Klick auf das Dock-Symbol
die Suche ohne neue Shell. **⌃⌥⌘↩** öffnet weiterhin ein neues Terminal.

**Die Sitzungen gehören zur laufenden App.** Wenn die Shell endet und die PTY
schließt, verschwindet der Eintrag. **HyprTerm beenden** prüft auch
ausgeblendete Fenster einzeln. **Geöffnet lassen** stoppt den Vorgang.
Bereits beendete Sitzungen bleiben beendet. Nach der letzten Sitzung beendet
sich die App. Nach einem Neustart der App oder des Mac gibt es keine
Wiederherstellung laufender Prozesse.

Die Sprache folgt der macOS-Einstellung für HyprTerm. Für Deutsch kannst du
`option("language", "de")` in `~/.config/hyprterm/config.lua` eintragen.
Die Sprachoption und die lokalen Kürzel können zusammen in der Datei stehen.
[CLI und MCP](Control.md#unabhängige-ipc-server) können HyprMac bitten, ein
Fenster zu öffnen oder das aktive HyprTerm-Fenster zu schließen. Die erweiterte SessionView
und ein dauerhafter Sitzungsdienst sind geplant.

### Werkzeuge starten

Trage die Programme, die du direkt öffnen möchtest, in
`~/.config/hyprterm/config.lua` ein. Mit diesen Beispielen erscheint beim
nächsten neuen Fenster das Menü **Werkzeuge**. Die Programme und der
gewählte Ordner müssen bereits vorhanden sein.

```lua
tool("stats", { program = "btop" })
tool("notes", {
  program = "nvim",
  args = { "notes.md" },
  directory = "~/Documents",
  reuse = false,
})
bind("cmd+alt+b", "app.open_terminal_tool", "stats")
bind("cmd+alt+n", "app.open_terminal_tool", "notes")
```

- **⌘⌥B** öffnet `btop` in einem eigenen Terminal. Ein erneuter Aufruf
  holt dieselbe Sitzung nach vorn, auch aus dem Hintergrund. Für die
  Zuordnung zählt der Name `stats`. Ein manuell in der Shell gestartetes
  `btop` bleibt unabhängig davon.
- **⌘⌥N** öffnet dank `reuse = false` jedes Mal ein neues Fenster mit
  `nvim` und der Datei `notes.md`. **⌘P** findet das Fenster auch unter
  `notes`. Mit **⌘W** kannst du ein laufendes Werkzeug in den Hintergrund legen.
  Beendest du das Programm, schließt die Sitzung.

Für ein systemweites Kürzel ergänze in **HyprMac** unter
`~/.config/hyprmac/config.lua` folgende Zeile. Bei aktivem Tiling startet
**⌃⌥⌘B** die installierte HyprTerm-App bei Bedarf automatisch.

```lua
bind("ctrl+alt+cmd+b", "app.open_terminal_tool", "stats")
```

Verwende eindeutige Namen mit bis zu 64 Zeichen. Erlaubt sind
ASCII-Buchstaben und Ziffern, ab dem zweiten Zeichen auch `-`, `_` und `.`.
Der Programmname wird in `/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin`,
`/bin`, `/usr/sbin` und `/sbin` gesucht. Für eigene Pfade und für `directory`
nutze einen absoluten Pfad oder `~/`. Ohne Ordner gilt dein Benutzerordner.
Jeder Eintrag in `args` ist ein einzelnes wörtliches Argument. Es gibt
keine Shell-Erweiterung und keine Ausgabe an ein vorhandenes Terminal.

Die App liest die Definition bei jedem Aufruf erneut. Die Kürzel kommen
aus der Konfiguration beim Öffnen des Fensters. Vergib jede Kombination
nur einmal und verwende verschiedene Tasten für lokale und globale
Bindings. Über [CLI und MCP](Control.md#unabhängige-ipc-server) sind
auch Werkzeuge ohne Kürzel aufrufbar. Aktiviere nur Einträge, die so
gestartet werden dürfen. Projektdateien wie `.hyprterm.lua` haben darauf
keinen Einfluss.

## Tastatur, Maus und Zwischenablage

### Tastenkürzel im Terminal

HyprTerm übergibt **Ctrl**-Kombinationen und Sondertasten an das Programm
im Vordergrund. **⇧Tab** unterscheidet sich von **Tab** und **Ctrl+Y**.
Programme wie Claude Code können über das Kitty-Tastaturprotokoll oder
xterms `modifyOtherKeys` auch **Return**, **⇧Return** und **Ctrl+Return**
unterscheiden. Welche Aktion folgt, entscheidet das Programm. Nach dem
Zurückschalten erhält die Shell wieder die üblichen Steuerzeichen.

Beide **⌥**-Tasten bleiben für die macOS-Zeicheneingabe frei, etwa für
**@** und **~** auf einer deutschen Tastatur. **⌥** und ein Buchstabe
erzeugen daher kein Meta-Kürzel. Bei Pfeiltasten oder Rückschritt gibt
HyprTerm die Wahltaste als Zusatztaste weiter.

Die in Lua belegten **⌘**-Kürzel gehören zur Menüleiste von HyprTerm.
**⌘C** kopiert eine Markierung. **Ctrl+C** geht an das laufende Programm.

### Scrollen

Mit dem Mausrad oder zwei Fingern auf dem Trackpad kannst du ältere Ausgaben
lesen. Neue Zeilen verschieben den gelesenen Abschnitt erst, wenn er aus dem
Verlauf fällt. Tippe oder füge Text ein, um wieder zur laufenden Ausgabe zu
springen. Ghostty hält pro Terminalzustand ungefähr 10.000 Zeilen oder 16 MiB
vor. Es zählt die zuerst erreichte Grenze, bereinigt wird seitenweise.

Hat ein Programm Mausmeldungen aktiviert, erhält es die Radbewegung an der
Zeigerposition. Im alternativen Bildschirm kann es stattdessen den
Pfeiltastenmodus für das Mausrad aktivieren. Mit **Umschalt** scrollst du
ausschließlich im Verlauf des aktuellen Bildschirms. Das Programm erhält dabei
keine Eingabe.

### Mausklicks

Wenn ein Programm die Maussteuerung einschaltet, erhält es Klicks mit der
linken, mittleren und rechten Maustaste. Je nach angefordertem Modus erhält
es auch das Ziehen und Loslassen. In [HyprKeepr](HyprKeepr.md#oberfläche-und-tasten)
wählst du zum Beispiel eine Zeile per Linksklick aus.

Für die Textauswahl hältst du **⇧** schon beim Drücken der linken Maustaste
gedrückt. Ohne Maussteuerung und beim Lesen älterer Ausgaben markierst du
Text wie gewohnt ohne **⇧**. **⌘-Klick** bleibt für Weblinks frei.

### Weblinks öffnen

Halte **⌘** gedrückt und klicke auf eine HTTP- oder HTTPS-Adresse. HyprTerm
erkennt auch automatisch umgebrochene Links und Links im Verlauf. Bei
beschrifteten Links (OSC 8) zeigt es dir das Ziel vor dem Öffnen, falls
die Beschriftung abweicht.

Für jeden Link öffnet sich standardmäßig ein neues HyprBrowser-Fenster.
HyprTerm startet HyprBrowser bei Bedarf aus `/Applications`. In
`~/.config/hyprterm/config.lua` kannst du das Ziel für neue Terminalfenster
ändern. Ein Projekt kann diese Einstellung nicht überschreiben.

```lua
option("link_target", "new_window")
```

| Wert | Ziel |
| --- | --- |
| `new_window` | Bei jedem Klick ein neues Fenster. Das gilt auch ohne Lua-Eintrag. |
| `new_tab` | Ein neuer Tab im aktiven Profil des zuletzt verwendeten Fensters. Ist keines verfügbar, öffnet sich ein Fenster. |
| `window:Terminal` | Ein neuer Tab im Fenster **Terminal**. HyprBrowser öffnet es bei Bedarf. Du kannst einen anderen Fensternamen einsetzen. |

Ein Link ersetzt keinen offenen Tab oder Pin. Für geschlossene benannte
Fenster gilt die Einstellung `restore` von HyprBrowser. Bei T3-Threadlinks
greift die [lokale Suche](Control.md#browserbefehle). Ohne passende lokale
Instanz öffnet HyprBrowser keinen Cloud-Thread.

### Kopieren und Einfügen

Mit der [lokalen Vorlage](Lua.md#hyprterm) gelten die Kürzel ab dem nächsten
Fenster. Ziehe mit der Maus über den gewünschten Text, bei aktiver
[Maussteuerung](#mausklicks) mit **⇧**. Ein Doppelklick
markiert ein Wort, ein Dreifachklick die ganze logische Zeile.
**⌘C** kopiert die Auswahl als Klartext. Automatisch umgebrochene Zeilen
fügt HyprTerm wieder zusammen. Echte Zeilenumbrüche bleiben erhalten.
Ohne Auswahl bleibt die Zwischenablage unverändert. **Ctrl+C** unterbricht
weiterhin das laufende Programm, sofern es das Signal verarbeitet.

**⌘V** fügt Text an der aktuellen Eingabeposition ein. Du findest beide
Aktionen auch unter **Bearbeiten**. Unterstützt das Programm den geschützten
Einfügemodus (Bracketed Paste), erhält es den Text als zusammenhängende
Eingabe. Sonst fragt HyprTerm bei Zeilenumbrüchen nach, weil sie Befehle
sofort ausführen können. Dies gilt auch für eine einzelne Zeile mit
abschließendem Umbruch. Passt der Text einschließlich Steuersequenzen
nicht in den 1-MiB-Schreibpuffer, verwirft HyprTerm den Einfügevorgang
vollständig. Du kannst einen kürzeren Abschnitt wählen oder kurz warten.

## Aussehen

### Darstellung pro Fenster

Aktiviere HyprTerm und wähle in der macOS-Menüleiste **Darstellung**.
**HyprTerm → Einstellungen…** öffnet den zuletzt verwendeten Bereich.

- **Hintergrund** wählt ein Motiv und regelt die Deckkraft von Fläche
  und Shader getrennt. Bei einem bestimmten Motiv kannst du Tempo, Maßstab
  und zwei weitere Eigenschaften einstellen. Jeder Shader behält seine Werte.
- **Farben** ändert Text, Grundton und Cursor. **Automatisch** lässt den
  Cursor wieder der Textfarbe folgen. Farben, die das laufende Programm
  ausdrücklich setzt, bleiben erhalten.
- **Schrift** bietet die eingebaute JetBrains Mono und installierte
  Festbreitenschriften in ganzen Größen von 8 bis 48 Punkt an. Die Sitzung
  läuft weiter. Die Shell erhält die neue Zeilen- und Spaltenzahl.

Die Änderungen wirken sofort in **diesem Fenster**. Die Vorschau zeigt
einen festen Beispieltext. **Als Standard speichern** übernimmt die
Anpassungen für künftige Fenster. Andere offene Fenster behalten ihre Werte.
HyprTerm speichert den Standard in den App-Einstellungen von macOS und
lässt deine Lua-Datei unverändert. Stellst du einen Regler vor dem Speichern
wieder auf seinen ursprünglichen Lua-Wert, folgt er in neuen Fenstern auch
späteren Änderungen in Lua. Projekteinstellungen haben Vorrang.

Über **Zurücksetzen → Gespeicherten Standard laden** verwirfst du lokale
Änderungen. Mit **Lua-Einstellungen verwenden** kehrst du zu den beim
Fensterstart gelesenen Werten zurück. Wähle anschließend **Als Standard
speichern**, um auch für neue Fenster wieder ausschließlich die persönliche
Lua-Datei als Grundlage zu verwenden.

Du kannst Schrift und Farben in `~/.config/hyprterm/config.lua` vorgeben.

```lua
option("font_family", "Menlo")
option("font_size", 18)
option("foreground_color", "#E2E6EF")
option("background_color", "#16181D")
option("cursor_color", "auto")
```

`"default"` wählt die eingebaute Schrift. Die Ausgangsgröße beträgt 16 Punkt.
Farben verwenden `#RRGGBB` in Display P3. Für `cursor_color` ist auch
`"auto"` möglich. Diese Optionen sind der persönlichen Datei vorbehalten.

### Hintergrund und Deckkraft

Für 80 % Deckkraft und 60 % Wolkenanteil ergänze in
`~/.config/hyprterm/config.lua` die folgenden Zeilen. Öffne anschließend
ein neues Fenster, um die persönlichen Einstellungen zu laden.

```lua
option("background_opacity", 0.8)
option("background_shader", "hot-pink-clouds")
option("background_shader_opacity", 0.6)
```

Beide Werte reichen von `0` bis `1` (Standard). `background_opacity` bestimmt
die Deckkraft der Fläche. `background_shader_opacity` mischt den Effekt mit
dem gewählten Grundton. Schrift, Cursor und explizit gefärbte Zellen bleiben
unverändert. Der Standard `"none"` ist einfarbig. Im
[Shader-Katalog](HyprTermShaders.md) findest du alle Motive, die Lua-Regler
und die Zufallsauswahl pro Fenster und Projekt.

Bei vollständig verdecktem Fenster pausiert die Animation. Mit „Bewegung
reduzieren“ in macOS siehst du ein Standbild. Setzt du dieselbe Option
mehrfach, zählt die letzte Angabe. Jede einzelne Angabe muss gültig sein.
Sonst verwirft HyprTerm die ganze Konfiguration einschließlich der lokalen
Tastenkürzel und nennt dir im neuen Fenster die Zeile und den Grund. Der
Hinweis erscheint pro Fehler einmal.

### Projektordner

Eine `.hyprterm.lua` im Projektordner gilt auch für seine Unterordner.
Beim Wechsel per `cd` prüft HyprTerm den Arbeitsordner der Shell. Die
nächstgelegene Datei gewinnt, auch ohne Git. Für einen türkisen Hintergrund
mit 90 % Deckkraft und dem persönlichen Wolkenanteil reicht diese Datei.

```lua
option("background_shader", "turquoise-clouds")
option("background_opacity", 0.9)
```

Die Projektdatei akzeptiert nur wörtliche Hintergrundwerte in `option(...)`
und Zahlentabellen in `shader(...)`. Beginne jeden Aufruf in einer neuen
Zeile. HyprTerm führt daraus keinen Code aus. Bei einer
ungültigen Datei, einem symbolischen Link oder mehr als 16 KiB bleiben
deine persönlichen Werte aktiv. Zum erneuten Einlesen wechsle den Ordner.

Ordnerregeln für deinen Mac kannst du in der persönlichen Lua-Datei setzen.

```lua
project("~/Code/Demo", { background_shader = "violet-clouds" })
project("~/Code/Demo/docs", { background_shader_opacity = 0.3 })
```

Verwende absolute Pfade oder `~/`. Die genauere Regel ergänzt die äußere.
Eine Projektdatei überschreibt nur die Werte, die sie selbst setzt. Nach dem
Verlassen des Ordners gelten wieder die Einstellungen für das neue Ziel.

## Steuerung und Schutz

Alle Fenster teilen den IPC-Server der App. Über die
[gemeinsame Command API](Control.md#unabhängige-ipc-server) können CLI und
MCP um Kopieren oder Einfügen bitten. Du bestätigst jeden externen
Zwischenablageauftrag im aktiven Fenster. Die Antwort enthält keinen
Terminal- oder Zwischenablagetext. Die [Darstellungsbefehle](Control.md#hyprterm-darstellung)
wirken direkt. Erst `terminal.view.save` speichert den Standard.
Für den geplanten Sitzungsdienst bleiben Protokoll, Zuständigkeit und
die bei geschlossener Oberfläche verfügbaren Befehle offen.

Terminaleingaben können Befehle ausführen. Vorschauen und Ausgaben können
Geheimnisse enthalten. Für Eingaben und das Lesen von Inhalten braucht ein
Client getrennte, serverseitig geprüfte Freigaben. Die Benutzer-ID allein
[unterscheidet keine Programme](Control.md#transport-und-ergebnisse).
Status, Suche und Protokolle enthalten weder Terminalinhalte noch Werte von
Umgebungsvariablen. HyprTerm speichert keine Vorschauen. Auch über CLI und
MCP gelten dieselben Rückfragen bei drohendem Datenverlust.

Die eigene Lua-Datei unterstützt im Zielbild Live Reload. Globale Kürzel
entstehen ausschließlich durch explizites `bind(...)`. Ohne Bindings bleiben
alle Tasten frei. Das erste Fenster unterstützt Deutsch, Englisch, Französisch,
Spanisch und Italienisch. Es gilt die macOS-Sprache der App mit
englischem Rückfall, optional überschrieben durch Lua. Maschinenformate
bleiben sprachunabhängig.

## Versuche

### Was die Versuche zeigen

Die drei Vorversuche liefen ohne Fenster und nutzten synthetische Ausgabe.
In den ersten beiden Versuchen lief der Kindprozess nach dem
abrupten Abbruch des Clients weiter. Ein neuer Client sah die während der
Trennung geschriebene Ausgabe im Alternate Screen. Beide Versuche prüften
Größenwechsel und die Rückkehr zum normalen Bildschirm.

- Der [eigene PTY-Server mit libghostty-vt](../Experiments/HyprTerm/GhosttyVT/README.md)
  übergab einen binären Snapshot an eine zweite Instanz derselben
  Bibliotheksversion. Auch ein geteiltes UTF-8-Zeichen und eine begonnene
  Steuersequenz ließen sich nach der Übergabe vervollständigen. 100 nummerierte
  Zeilen kamen in Reihenfolge an. Das Kind erhielt auf eine Cursorabfrage
  genau eine Antwort.
- Beim [privaten tmux-Server](../Experiments/HyprTerm/Tmux/README.md)
  las ein neuer tmux-Client das aktualisierte Bild über eine zusätzliche PTY.
  Ob jeder Zwischenstand ankam, blieb offen.

Beim Wiederverbinden maß der VT-Versuch im laufenden Prozess bis zum
geprüften Text und beim Start eines neuen CLI-Clients bis zur Textmarke über
eine Pipe. Bei tmux endete die Messung an der Client-PTY. Die unterschiedlichen
Messwege und die wechselnde Systemlast erlauben keine Rangfolge.

Im dritten Versuch mit [Ghosttys Metal-Renderer](https://github.com/frankhildebrandt/hyprmac/blob/ea780c14eba6b2b24256740639076110faac3cd2/Experiments/HyprTerm/GhosttyMetal/README.md)
beendete der Treiber den ersten Client abrupt. Ein neuer Client lud den
Snapshot des PTY-Servers. Die Prozess-ID des Kindes blieb gleich. Schon das
erste von der GPU ausgelesene Bild samt Cursor stimmte pixelgenau mit der
Referenz überein. Dafür verarbeitete ein zweites Ghostty-Terminal denselben
Datenstrom ohne Unterbrechung und unabhängig vom Snapshot.

Das Kind pausierte mitten in einem UTF-8-Zeichen oder einer Steuersequenz.
Ein separater Test prüfte die lückenlose Übernahme bei laufender Ausgabe.
Die Kombination ist noch ungeprüft. Der Wechsel von 120×40 auf 80×24 Zellen
gelang. Das Kind erhielt jede getestete Eingabe und die Antwort auf seine
Cursorabfrage genau einmal.

Der erste Client hatte bereits mit demselben Renderer gezeichnet, als
der neue Prozess startete. Die Messung endete beim Auslesen des GPU-Bildes.

Im dritten Lauf mit einem Testfenster meldete Metal nach einmaligem
Neuzeichnen einen Präsentationszeitpunkt für das Startbild. Startbild,
farbiges UTF-8-Echo und das Bild nach dem Größenwechsel stimmten
pixelgenau mit der Referenz überein. Die neue VT-Ansicht lief im selben
Prozess. Das synthetische PTY-Kind behielt seine Prozess-ID. Die Zeit vom
echten Tastendruck bis zur sichtbaren Reaktion auf dem Display bleibt offen.

### Voraussetzungen für die Übernahme mit Metal

Der Client benötigt einen lokalen Patch für Ghosttys
[internen Renderer](Animations.md#grenzen-und-alternativen). Er ist an die
getestete Revision von Ghostty vt-1.1.0 gebunden. Bei einem Versionswechsel
müssen wir die Übergabe erneut prüfen.

Vorrang hat weiterhin ein eigener Sitzungsdienst mit Pseudoterminal (PTY)
und libghostty-vt. tmux bleibt eine Alternative.

## Geplant

### Trennen und wiederverbinden

Im Zielbild hat jede **Sitzung** eine stabile ID. Der Dienst hält die
Shell samt laufenden Programmen, die PTY, den normalen und den alternativen
Bildschirm, den Verlauf und den Parserzustand. Ein Client ist hier die
Oberfläche, die diesen Zustand abruft und darstellt.

1. Beim Trennen verliert der Client das Eingaberecht. Der Dienst liest die
   PTY weiter. Nur er beantwortet Terminalabfragen, auch bei verbundenem Client.
2. Beim Verbinden ordnet der Dienst Ausgabe, Größenänderungen und die
   Snapshot-Erstellung in eine gemeinsame Reihenfolge. Der Snapshot enthält
   den Zustand bis zu diesem Punkt. Spätere Änderungen warten im Puffer.
3. Der neue Client lädt den Snapshot und verarbeitet danach die gepufferten
   und laufenden Änderungen in Reihenfolge. Nur der aktive Client darf Eingaben
   senden. Nach einem Abbruch wiederholt er unbestätigte Eingaben nie automatisch.

Im geplanten Dienst sind Sitzungen standardmäßig **persistent**. Wenn du
einen Tab, ein Fenster oder die App schließt, trennst du nur die Ansicht.
Der Dienst und die Sitzung laufen weiter, bis du die Sitzung beendest
oder die Shell endet.
Eine kurzlebige Sitzung (**ephemeral**) endet auch, wenn du ihre letzte
Ansicht schließt. Vorschauen zählen dabei nicht als Ansichten.

Sind neben der Shell noch Programme aktiv, soll HyprTerm sie vor dem
Beenden auflisten und nachfragen. Das gilt auch beim Zurücksetzen eines
Environments, sofern dabei Prozesse enden würden. Ohne Bestätigung läuft
die Sitzung weiter. Wie der Dienst bei einem unerwarteten Clientverlust
mit kurzlebigen Sitzungen umgeht, ist noch offen.

HyprTerm speichert Sitzungsmetadaten und Fensterlayouts getrennt vom
laufenden Terminalzustand. Beim Start gleicht die App gespeicherte IDs mit
dem Dienst ab. Ein Snapshot überträgt den Terminalzustand an eine neue
Ansicht. Er kann keinen beendeten Prozess wiederherstellen. Nach einem
Dienstabsturz ist die Fortsetzung einer Sitzung ungewiss. Ein Neustart von
macOS beendet die lokalen Prozesse.

Der VT-Versuch hat nur einen aktiven Client. Offen sind parallele Leser,
die Zuständigkeit für Größenänderungen und die Puffergrenze für langsame
Clients. Zu klären bleibt, wie der Dienst startet und nach der letzten
Sitzung endet. Auch die Übergabe zwischen unterschiedlichen Snapshot-Versionen
ist offen, etwa wenn nach einem App-Update ein älterer Dienst weiterläuft.

### Fenster und SessionView

In der geplanten Oberfläche zeigt ein **Pane** eine Sitzung. Ein Tab ordnet seine
Panes in Splits an, ein Fenster enthält Tabs. Eine Sitzung lässt sich aus
einem Split in ein eigenes Fenster lösen und wieder einfügen. Ihre ID und
Prozesse bleiben gleich.

Die **SessionView** lässt sich als Overlay oder eigenes Fenster öffnen.
Beide Ansichten teilen sich Sitzungsliste, Suchtext und Auswahl. Die Liste
gruppiert Sitzungen nach Projekt und Worktree. Für jeden Worktree zeigt
sie Branch, lokale Änderungen und laufende Agents an.

Hier kannst du Sitzungen anlegen, benennen, anheften, verbinden, trennen
und beenden. Die Suche nutzt Metadaten wie Name, Projekt, Arbeitsverzeichnis
und Worktree. Die Vorschau zeigt die aktuelle Ausgabe. Aktivität und
ungelesene Ausgabe bleiben auch bei ausgeblendeter Vorschau erkennbar.

### Lua-Environments und Worktrees

Geplant sind wiederverwendbare Lua-Vorlagen für benannte Sitzungen,
Arbeitsverzeichnisse, Startbefehle, Umgebungsvariablen, Fenster, Tabs und
Splits. Jeder Worktree erhält ein eigenes Environment aus seiner Vorlage.

Zum Beispiel öffnet die Vorlage `dev` in den Worktrees `login` und `sync`
je eine Shell neben einem Testlauf. Verbreiterst du die Shell in `login`,
bleibt `sync` unverändert. Erneutes Öffnen von `login` stellt den geänderten
Split wieder her. HyprTerm startet nur fehlende Sitzungen und führt in
laufenden Sitzungen keine Startbefehle erneut aus. Das Layout aus der Vorlage
lässt sich ausdrücklich wiederherstellen.

HyprTerm soll Repositories und Worktrees automatisch erkennen, auch solche
aus T3 Code. Du kannst einen Worktree für einen neuen oder bestehenden
Branch anlegen. Mit einer passenden Vorlage erstellt HyprTerm das
Environment automatisch. Beim Wechsel bleiben die anderen Sitzungen aktiv.

Vor dem Entfernen prüft HyprTerm den Pfad, aktive Sitzungen, lokale
Änderungen, unversionierte und ignorierte Dateien sowie Commits, die
nur über diesen Worktree erreichbar sind. Bei unklarem Zustand bricht
die App ab. Droht Datenverlust, fragt sie nach Bestätigung. Für eine
automatische Bereinigung kommen nur Worktrees infrage, die HyprTerm
nachweislich selbst angelegt hat. Wann sie stattfinden darf, bleibt offen.

### Coding-Agents

Geplant sind getrennte Adapter, etwa für Codex und Claude Code. Über Hooks
und Ereignisse ordnet HyprTerm den Status eines erkannten Agents der Sitzung,
dem Worktree und dem Repository zu. Ohne diese Signale bleibt der Status
unbekannt. Die SessionView zeigt ausstehende Freigaben an. Du antwortest im
Terminal. Bei Abschluss einer Aufgabe kann HyprTerm dich benachrichtigen.

T3 Code bleibt unverändert. Eine eigene Aufgabenverwaltung und die gemeinsame
Projektsteuerung über mehrere Apps sind spätere Optionen.
