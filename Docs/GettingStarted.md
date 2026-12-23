# HyprMac ausprobieren

HyprMac 0.2 ist eine lokale Basisversion für Apple Silicon ab macOS 26.
Sie ordnet die Fenster deiner Apps automatisch an und behält die gewohnten
macOS-Fensterrahmen bei.

Die [gemeinsame DMG auf GitHub](https://github.com/frankhildebrandt/hyprmac/releases/latest)
enthält HyprMac, [HyprBrowser](BrowserGettingStarted.md), [HyprTerm](HyprTerm.md)
und die Diktier-App [HyprVoice](HyprVoice.md). Die Bühne [HyprAvatar](HyprAvatar.md)
gibt es bisher nur als eigenen Build. Jede App hat eine eigene Bauanleitung. Alle fünf
laufen unabhängig, lesen jeweils eine eigene Lua-Datei und lassen sich mit
`hyprmacctl` steuern.

## Systemschutz und Berechtigungen

Den [Systemintegritätsschutz](https://support.apple.com/de-de/102149)
(System Integrity Protection, kurz SIP) kannst du eingeschaltet lassen.
Er schützt wichtige Systemdateien deines Mac vor unerlaubten Änderungen.

Die App benötigt Zugriff auf **Bedienungshilfen**. Die optionale
[SCStream-Vorschau](#scstream-pro-app) benötigt zusätzlich die Freigabe
für die Bildschirmaufnahme.

## Bauen und starten

Öffne die DMG und ziehe die gewünschten Apps nach **Programme**. Starte sie von
dort. Jede App bringt LuaJIT mit. In `Extras` liegen die vier Lua-Vorlagen
und `hyprmacctl`. Für die CLI kannst du die Datei in ein Verzeichnis deines
`PATH` kopieren. Prüfe bei Bedarf den Download mit der Datei `.sha256` im
selben Ordner und `shasum -a 256 -c HyprMac-0.2.0-arm64.dmg.sha256`.

Ohne Konfigurationsdatei startet HyprMac ohne globale Tastenkürzel.
Menü, CLI und MCP bleiben verfügbar. Beim ersten Start ist das Tiling pausiert.

### Erster Start

Das Pausensymbol in der Menüleiste öffnet das Menü. Bei fehlender Freigabe
über **Bedienungshilfen öffnen …** HyprMac hinzufügen und zulassen. macOS
kann nach einem neuen lokalen Build erneut eine Freigabe verlangen. Erst
**Tiling starten** ordnet die erkannten Fenster aller Monitore an.
Vorhandene Größen und Positionen können sich dabei ändern. Beim Pausieren
oder regulären Beenden holt HyprMac selbst minimierte Fenster zurück. Die
zuletzt gesetzten Fenstergrößen und Positionen bleiben bestehen.

### Updates mit Sparkle

Jede App aus der offiziellen DMG fragt beim Start ihren eigenen Update-Feed
auf GitHub ab. Die Prüfung überträgt keinen Systembericht. Im App-Menü von
HyprBrowser und HyprTerm oder im Menüleistensymbol von HyprMac und HyprVoice
findest du **Nach Updates suchen …**. Bei HyprVoice beende zuerst dein Diktat.

Mit **Täglich nach Updates suchen** schaltest du zusätzliche Prüfungen für
die laufende App ein. Die Einstellung ist anfangs aus und bleibt pro App
gespeichert. Jede Installation erfordert deine Zustimmung. Beende laufende
Terminalsitzungen vor dem Neustart von HyprTerm.

[Sparkle](https://sparkle-project.org/documentation/) lädt die gemeinsame DMG
und ersetzt nur die anfragende App. Andere Apps, eine separat kopierte CLI
und Lua-Dateien bleiben unverändert. Selbst gebaute Apps und lokale Testbilder
fragen keine Updates ab. Die [Command API](Control.md#app-updates) zeigt
den Zustand jeder laufenden App.

### Eigener Build von HyprMac

Für diesen Weg brauchst du Xcode mit dem macOS-26-SDK oder neuer, Swift 6.2
oder neuer und XcodeGen. Für Lua-Konfigurationen benötigt der Einzelbuild das
Homebrew-Paket `luajit` unter `/opt/homebrew/opt/luajit`.

Falls du den Quellcode noch nicht lokal hast, öffne das Terminal und lade
das Projekt herunter.

```sh
git clone https://github.com/frankhildebrandt/hyprmac.git
cd hyprmac
```

Baue und öffne die App im Projektverzeichnis. Der letzte Befehl zeigt
den aktuellen Status an.

```sh
bash scripts/build.sh
open .build/xcode/Build/Products/Release/HyprMac.app
.build/release/hyprmacctl desktop status
```

Der Build erzeugt außerdem `.build/HyprMac-arm64.zip` mit der lokal
signierten App, CLI, Beispielkonfiguration, dieser Anleitung und dem
[Lua-Handbuch](Lua.md). Im entpackten Ordner öffnen sich die mitgelieferten
Dateien lokal. Links zu weiteren Kapiteln führen bei einem Build aus dem
Git-Repository zum jeweiligen Commit auf GitHub.

Das App-Symbol wird aus den Vektorebenen in `App/AppIcon.icon` mit
[Icon Composer](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer)
gebaut. Der Build prüft den Asset-Katalog und die ICNS-Datei im Bundle.
Das Menüleistensymbol zeigt weiterhin den aktuellen Tiling-Zustand an.

### Stabile lokale Signatur

`bash scripts/build.sh` signiert App und CLI standardmäßig ad hoc.
Für eine wiedererkennbare Signatur wählst du eine eigene Developer ID.

```sh
security find-identity -v -p codesigning
mkdir -p ~/.config/hyprmac
printf '%s\n' 'Developer ID Application: NAME (TEAM)' > ~/.config/hyprmac/signing-identity
bash scripts/build.sh
bash scripts/check-signing.sh /Applications/HyprMac.app
```

Die Datei enthält nur den Zertifikatsnamen. Der Schlüssel bleibt im Schlüsselbund.
`HYPRMAC_SIGN_IDENTITY` überschreibt die Wahl für einen einzelnen Build.
Mit `HYPRMAC_SIGN_IDENTITY=- bash scripts/build.sh` erstellst du einen
ad hoc signierten Test-Build. Eine ungültige Auswahl bricht den Build ab.
Das Skript signiert für lokale Nutzung ohne Zeitstempel und ohne Notarisierung.

Der optionale Pfad beim Prüfen bezeichnet eine bereits mit Developer ID
signierte Version. HyprMac prüft dann zusätzlich, ob die neue App die
[Signaturanforderung der bisherigen App](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements)
erfüllt. Beim erstmaligen Wechsel von ad hoc zu Developer ID lässt du den
Pfad weg. macOS kann dabei die Freigabe einmalig neu anfordern.

### Bedienungshilfen nach einem lokalen Update

Zeigt `hyprmacctl desktop status` trotz eingeschaltetem Zugriff weiterhin
`"trusted": false`, kann macOS noch die alte lokale Signatur erwarten.
Entferne den bisherigen Eintrag in **Datenschutz & Sicherheit → Bedienungshilfen**
und füge die tatsächlich gestartete App erneut hinzu. Bleibt der alte
Eintrag bestehen, lässt sich die [Entscheidung für HyprMac zurücksetzen](https://developer.apple.com/documentation/xcode/resetting-access-to-protected-resources-in-macos).

```sh
tccutil reset Accessibility de.frankhildebrandt.HyprMac
```

Danach braucht HyprMac eine neue Freigabe. Füge die installierte App in
den Bedienungshilfen hinzu, schalte sie ein und prüfe `trusted` erneut.
Mit `hyprmacctl desktop enable true` aktivierst du das Tiling.

## Tastatursteuerung

In der [Lua-Konfiguration](Lua.md) kannst du mit zwei eigenen Kürzeln
anfangen. Für alle Belegungen in der Tabelle nutze die
[Standardkonfiguration](../Examples/config.lua). In der DMG liegt sie unter
`Extras/config.lua`, im ZIP neben der App. Für einen ersten Start aus dem Repository
kopiert dieser Befehl die Vorlage nur, wenn noch keine Datei existiert.

```sh
mkdir -p ~/.config/hyprmac
cp -n Examples/config.lua ~/.config/hyprmac/config.lua
```

Im Ordner `Extras` oder im entpackten ZIP ersetze `Examples/config.lua` durch `config.lua`.
Hast du schon eine eigene Datei, übernimm aus der Vorlage nur die fehlenden Belegungen.

| Kürzel in der Lua-Vorlage | Aktion |
| --- | --- |
| Ctrl + Option + Pfeil | Nachbar fokussieren, auch auf einem angrenzenden Monitor |
| Ctrl + Option + Shift + Pfeil | Mit einer Kachel im selben Workspace tauschen |
| Ctrl + Cmd + Pfeil | Breite oder Höhe in Schritten von 40 Punkten ändern |
| Ctrl + Cmd + Shift + Pfeil | Fenster zum Nachbarmonitor verschieben und fokussieren |
| Ctrl + Option + 1 bis 9 | Workspace fokussieren |
| Ctrl + Option + Shift + 1 bis 9 | Fenster in Workspace verschieben |
| Ctrl + Option + Tab | Nächster belegter Workspace |
| Ctrl + Option + Shift + Tab | Vorheriger belegter Workspace |
| Ctrl + Option + Leertaste | Zum zuletzt verwendeten Workspace wechseln, auch wenn er leer ist |
| Ctrl + Option + F oder T | Frei platzieren oder wieder einkacheln |
| Ctrl + Option + D oder M | Dwindle oder Master auswählen |
| Ctrl + Option + Return | Fenster temporär maximieren oder wiederherstellen |
| Ctrl + Option + N | Nächstes Fenster fokussieren |
| Cmd + Ctrl + Option + → | Rechten Schreibtischrand freigeben oder schließen |

Pfeil rechts vergrößert die Breite, links verkleinert sie. Pfeil runter
vergrößert die Höhe, hoch verkleinert sie. HyprMac verschiebt die gemeinsame
Kante rechts oder unten und nutzt am Bildschirmrand die gegenüberliegende
Kante. Der Wert `step` in Lua legt die Schrittweite fest. Bei einem
Monitorwechsel wird das Fenster in der Mitte der Zielfläche abgelegt.

Beim temporären Maximieren füllt das Fenster die verfügbare Fläche bis
zum äußeren Abstand aus. Ein freigelegter Schreibtischrand bleibt sichtbar.
Die übrigen Fenster behalten ihre Plätze dahinter. Mit einem weiteren
**Ctrl + Option + Return** oder dem Fokus auf ein anderes Fenster desselben
Workspaces siehst du die normale Aufteilung wieder. Die Pfeiltasten nutzen
dafür die ursprünglichen Kachelpositionen. Die Vergrößerung gilt separat
pro sichtbarem Workspace und endet auch beim Bearbeiten der Aufteilung,
Ausblenden, Minimieren, Verlassen des Workspaces oder Pausieren.

Die ersten automatischen Workspaces werden von links nach rechts nummeriert.
In Lua reservierte Nummern bleiben dabei frei. Ohne Monitorregel öffnet ein
neuer Name einen Workspace auf dem aktiven Monitor. Im Menü sind die ersten
vier Nummern und die vorhandenen Workspaces der aktiven Schreibtische erreichbar.

## Fenster anordnen

### Layouts

Dwindle und Master passen die Aufteilung an bestätigte Mindestgrößen der
Fenster an. Passen die Master-Spalten selbst dann nicht nebeneinander, steht
das Hauptfenster über dem Stapel, bis wieder genug Platz ist. Mit
`hyprmacctl desktop refresh` lässt sich die Messung neu starten. Abweichungen
zeigt `hyprmacctl desktop status` pro Fenster unter `atTarget` an.

### Fenstergröße ändern

Ziehe einen Fensterrand oder eine Ecke. HyprMac passt die angrenzenden
Kacheln an und lässt die äußeren Ränder am Monitor stehen. Dwindle
verschiebt die gemeinsamen Trennlinien im Baum. Master ändert je nach
verfügbarem Platz die Breite oder Höhe des Hauptfensters. Im Stapel
lassen sich zwei benachbarte Zeilen in der Höhe anpassen. Eine Ecke kann
zwei Trennlinien gleichzeitig ändern.

Solange du ziehst, verändert HyprMac nur die Nachbarn auf der
[Allowlist](#direktes-resize-ohne-bildschirmaufnahme) direkt über AX.
Das gezogene Fenster bleibt unter deiner Kontrolle. Beim Loslassen
berechnet HyprMac das endgültige Layout mit den bekannten Mindestgrößen.
Frei platzierte Fenster erhalten nur ihre neue Geometrie.

`hyprmacctl window resize focused 8 38 900 700` verwendet die neue globale
Position und Größe in Punkten. Für eine bestimmte Kachel ersetzt du
`focused` durch ihre ID. Beim Ziehen der linken oder oberen Kante müssen
sich auch `x` beziehungsweise `y` ändern. Das MCP-Werkzeug `window_resize`
erwartet `window`, `x`, `y`, `width` und `height`. Die CLI meldet
`window.resize` im Ereignisverlauf.

### Fenster mit der Maus verschieben

Ziehe ein Fenster an der Titelleiste. Beim Loslassen in der Mitte einer
anderen Kachel tauschen beide die Plätze. Am Rand wird das Fenster
[eingefügt](Workspaces.md#direkte-manipulation). Auf einem anderen Monitor
erweitert es den dort sichtbaren Workspace. Ein frei platziertes Fenster
bleibt frei.

### Tiling-Vorschau

Beim Verschieben oder Vergrößern hebt HyprMac die künftige Kachel in
der macOS-Akzentfarbe hervor. Helle Umrisse zeigen die neuen Positionen
der betroffenen Nachbarn. Beim Wechsel des Monitors siehst du auch,
wie sich die Lücke auf dem bisherigen Monitor schließt. Die Vorschau
verschwindet beim Loslassen und benötigt keine Bildschirmaufnahme.
Das Ergebnis kann abweichen, wenn die App eine Größe erstmals ablehnt.

Die Vorschau ist standardmäßig aktiv. `option("drag_preview", false)`
schaltet sie in Lua aus. Bis zum nächsten Reload steuerst du sie mit
`hyprmacctl desktop preview true` oder `false`. Über MCP heißt das Werkzeug
`desktop_preview` und das Argument `enabled`. Die Einstellung betrifft
nur die Darstellung. Die [Allowlist](#direktes-resize-ohne-bildschirmaufnahme)
für direkte Größenänderungen gilt unabhängig davon.

## Workspaces und Schreibtische

### Zwischen Workspaces wechseln

**Weiter**, **Zurück** und **Zuletzt** bleiben auf dem aktiven Monitor und
dem aktuellen macOS-Schreibtisch. Das Menü zeigt jeweils den Zielnamen.
**Weiter** und **Zurück** springen am Ende zum anderen Ende der Liste und
überspringen leere Workspaces. Ein Floating-Fenster genügt. Hast du alle
Fenster selbst minimiert oder die Apps ausgeblendet, wird der Workspace
ebenfalls übersprungen.

Mit **Zuletzt** kannst du zwischen den beiden letzten Workspaces hin- und
herschalten. Ohne Ziel bleibt der aktuelle Workspace aktiv. Bei einer
bestehenden Konfiguration kannst du diese drei Zeilen einzeln in
`~/.config/hyprmac/config.lua` übernehmen.

```lua
bind("ctrl+alt+tab", "workspace.next")
bind("ctrl+alt+shift+tab", "workspace.previous")
bind("ctrl+alt+space", "workspace.last")
```

In der CLI heißen die Befehle `hyprmacctl workspace next`,
`hyprmacctl workspace previous` und `hyprmacctl workspace last`.
`hyprmacctl desktop status` zeigt die [Ziele](Control.md#workspace-navigation)
unter `workspaceNavigation`.

### Workspaces Monitoren zuordnen

Mit `workspace(...)` in `~/.config/hyprmac/config.lua` legst du fest, wo ein
Workspace liegt. Mit `rule(...)` schickst du neu erkannte Fenster dorthin.

```lua
workspace("code", { monitor = "main", layout = "master" })
workspace("chat", { monitor = "portrait" })
rule("com.apple.Terminal", "code", false)
```

`main` ist der Hauptmonitor. `portrait` wählt den einzigen Hochkantmonitor.
Für einen bestimmten Bildschirm kopierst du die Monitor-UUID aus den
Schlüsseln von `displays` in `hyprmacctl desktop status`. Die UUID eines
Mission-Control-Schreibtischs bezeichnet ein anderes Ziel.

Bei einer fehlenden UUID oder keinem eindeutigen Hochkantmonitor übernimmt
vorübergehend der Hauptmonitor. Sobald das Ziel wieder eindeutig verfügbar
ist, verschiebt HyprMac den Workspace zurück.
Bei Vollbild oder einem inaktiven macOS-Schreibtisch wartet der Umzug.

Neue Workspaces starten im Hintergrund. Das optionale `layout` gilt beim
Anlegen und ist standardmäßig `dwindle`. Ein vorhandenes Layout bleibt
erhalten. `workspace(7, ...)` und `workspace("7", ...)` bezeichnen denselben
Workspace. Pro Name ist genau eine Regel erlaubt.

Eine geänderte Regel kann beim Speichern den gesamten sichtbaren Workspace
verschieben. Über **Zuletzt** erreichst du am Ziel den vorherigen Workspace.
Zum Ausprobieren gelten folgende [Befehle](Control.md#workspace-regeln)
bis zum nächsten erfolgreichen Reload oder App-Neustart.

```sh
hyprmacctl workspace set_rule chat portrait dwindle
hyprmacctl workspace focus chat
hyprmacctl desktop status
hyprmacctl workspace clear_rule chat
```

Entfernst du die Regel, bleiben Workspace und Fenster an ihrem letzten Ort.

### Mission Control

Wechsle die macOS-Schreibtische wie gewohnt mit Mission Control. HyprMac
behält auf jedem Monitor für jeden Schreibtisch einen eigenen Layoutzustand.
Ein Wechsel zwischen HyprMac-Workspaces betrifft nur den aktuellen
macOS-Schreibtisch des jeweiligen Monitors. Die [Zuordnung](Workspaces.md#schreibtische-in-mission-control)
steht in `hyprmacctl desktop status` unter `nativeSpaces`. Bei einem
sichtbaren Schreibtisch ist `active` wahr. Pro Fenster zeigt `onActiveSpace`,
ob es einem der aktiven Schreibtische zugeordnet ist. Eine mit ⌘H oder
„Andere ausblenden“ ausgeblendete App meldet zusätzlich `hidden: true`.
Ihre Fenster behalten die Reihenfolge im Layout und geben ihre Fläche bis
zum erneuten Einblenden frei. Die Fokusnavigation überspringt sie.

### Schreibtischsymbole freilegen

In der Lua-Vorlage schaltet **⌘⌃⌥→** einen freien Streifen rechts auf dem Hauptmonitor ein und
wieder aus. Normale maximierte, gekachelte und frei platzierte verwaltete
Fenster passen in die reduzierte Fläche. Andere Monitore und native
macOS-Vollbild-Spaces bleiben unverändert. Auch Mindestgrößen der Apps
können die freie Fläche begrenzen.

Beim Einschalten liest HyprMac die Positionen und Größen der Finder-Symbole
über die Bedienungshilfen. Es liest keine Dateinamen oder Inhalte. Für die
Beschriftung kommt eine halbe Symbolbreite dazu. Die Breite des Streifens
ist auf ein Drittel der Arbeitsfläche begrenzt. Ohne verwendbare Messung
reserviert HyprMac bis zu 144 Punkte. Pausieren und ein Wechsel der
Schreibtische oder Monitore beenden die Ansicht.

```lua
bind("cmd+ctrl+alt+right", "desktop.reveal", "toggle")
```

Statt `alt` geht auch `option`. Die Pfeiltasten heißen `left`, `right`,
`up` und `down`. `hyprmacctl desktop reveal on` misst erneut, `off`
schließt die Ansicht, `toggle` schaltet um. MCP verwendet `desktop_reveal`
mit `mode`. In `desktop status` steht die aktuelle Breite als `desktopEdge`.

## Animation pro App

### Direktes Resize ohne Bildschirmaufnahme

Die Allowlist für direkte Größenänderungen ist anfangs leer. Sie enthält
exakte Bundle-IDs aus `desktop status`. Trage nur Apps ein, die beim
interaktiven Verändern der Nachbarfenster schnell genug reagieren.

```lua
live_resize("com.example.editor")
```

Die Einstellung hat Vorrang vor `stream()` für dieselbe App und braucht
keine Bildschirmaufnahme. `hyprmacctl animation live_resize com.example.editor true`
und das MCP-Werkzeug `animation_live_resize` mit `bundle` und `enabled`
ändern die Auswahl bis zum nächsten erfolgreichen Reload oder Neustart.
Mit `false` entfernst du den Eintrag wieder. Dann gilt eine zuvor konfigurierte
Stream-Regel erneut. `desktop status` zeigt die Allowlist unter `liveResizeApps`
und die verbleibende Stream-Auswahl unter `stream.apps`.

### SCStream pro App

Standardmäßig bewegt HyprMac alle Fenster direkt über Accessibility (AX).
Wenn eine App bei Größenänderungen stockt, kannst du für ihre gekachelten
Fenster eine animierte Vorschau einschalten. Verwende die genaue Bundle-ID
aus `windows[].app` in `desktop status`. Platzhalter sind ausgeschlossen.

```sh
ctl=.build/release/hyprmacctl
"$ctl" animation stream com.example.chat true
"$ctl" desktop status
"$ctl" animation stream com.example.chat false
```

In MCP heißt der Befehl `animation_stream` und erwartet beispielsweise
`{"bundle":"com.example.chat","enabled":true}`. Die Auswahl über CLI und MCP
gilt bis zum nächsten erfolgreichen Laden der Konfiguration oder Neustart.
Für eine dauerhafte Auswahl ergänze in `~/.config/hyprmac/config.lua`
pro App eine Zeile wie `stream("com.example.chat")`. Entferne die Zeile,
um die Auswahl beim nächsten Laden wieder aufzuheben.

Bei `stream.permission = "denied"` läuft das Tiling direkt über AX weiter.
Über **Bildschirmaufnahme öffnen …** im Menü oder `hyprmacctl app screen_permissions`
öffnest du die Systemeinstellungen. Unter **Datenschutz & Sicherheit → Aufnahme
von Bildschirm & Systemaudio** kannst du HyprMac
[hinzufügen und freigeben](https://support.apple.com/de-de/guide/mac-help/mchld6aa7d23/mac).
Starte die App neu, falls macOS dazu auffordert. Mit **Fenster neu erfassen**
oder `hyprmacctl desktop refresh` kannst du die Streams neu aufbauen.

Solange Tiling aktiv ist, hält HyprMac für passende Fenster auf sichtbaren
Workspaces jeweils das letzte verfügbare Bild im Arbeitsspeicher. Die App
erfasst weder Ton noch Mauszeiger. Sie speichert keine Bilder auf der
Festplatte und gibt keine Bilddaten über CLI oder MCP aus. Bei einer Bewegung
skaliert Core Animation ein Standbild. Videos und Texte darin können bis zur
Übergabe kurz stillstehen oder verzerrt wirken. Freie Flächen zwischen Bild
und echtem Fenster können kurz schwarz erscheinen.

`desktop status` zeigt unter `stream` die ausgewählten Apps (`apps`) und die
letzte Freigabeprüfung (`idle`, `granted`, `denied`). `active` zählt laufende
und startende Quellen, `ready` die mit Bild und `failed` die fehlgeschlagenen.
`panels` zählt vorbereitete Anzeigeflächen, `presenting` die aktuell gezeigten
Vorschauen. `revealed` und `timeouts` zählen bestätigte Übergaben und
Zeitüberschreitungen seit dem App-Start. Während des Übergangs beschreibt
`windows[].previewFrame` die sichtbare Vorschau und `windows[].frame` den
zuletzt beobachteten Rahmen des echten Fensters.

## Start und Wiederherstellung

### Anmeldung und Tiling

Über **Bei Anmeldung öffnen** oder `hyprmacctl app login true` trägt die
installierte App sich über [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice)
als Anmeldeobjekt ein. `hyprmacctl app login false` entfernt den Eintrag.
Das MCP-Werkzeug heißt `app_login` und erwartet `enabled` als booleschen Wert.
Prüfe `login` mit `hyprmacctl desktop status`. Bei `requiresApproval` muss
HyprMac unter **Allgemein → Anmeldeobjekte & Erweiterungen** erlaubt werden.

Beim nächsten Start gilt die letzte ausdrücklich gewählte Einstellung für
das Tiling (`resumeTiling`). Beenden bewahrt diese Wahl. Pausieren vor dem
Beenden lässt die App auch beim nächsten Start pausiert. Ohne Freigabe für
Bedienungshilfen bleibt das Tiling bis zur erneuten Aktivierung aus.

### Automatische Wiederherstellung

Bei aktivem Tiling wartet ein zweiter HyprMac-Prozess auf das Ende des
Hauptprozesses. Er hat keine Fenster und liest keine Bildschirminhalte.
Nach einem Absturz durch ein Fehlersignal übernimmt er den letzten
gespeicherten Zustand und aktiviert das Tiling erneut. Eine Pause, normales
Beenden und „Sofort beenden“ lösen keinen Neustart aus.

`hyprmacctl desktop status` meldet unter `recovery` die Werte `armed`
(bereit), `cooldown` (eine Minute Schutz vor Neustartschleifen) oder
`off` (aus). Bei einem erneuten Absturz innerhalb dieser Minute bleibt die
App aus. Starte sie in diesem Fall von Hand. Die letzte, noch nicht
gespeicherte Änderung kann verloren gehen.

## Konfiguration und Steuerung

### Lua

Das [Lua-Handbuch](Lua.md) führt dich von der ersten `config.lua` zu
[eigenen Tastenkürzeln](Lua.md#tastenkürzel-mit-bind),
[Optionen und Animationen](Lua.md#optionen-und-animationen) und
[Regeln für neue Fenster](Lua.md#fensterregeln).

Nur `bind(...)` in `~/.config/hyprmac/config.lua` belegt globale Tastenkürzel.
Beim Speichern liest HyprMac die Datei neu ein. Ist eine Änderung ungültig,
bleibt die bisherige Konfiguration aktiv. Hinweise zur
[Fehlersuche](Lua.md#fehler-finden) findest du im Menü und in
`hyprmacctl desktop status` unter `configError`.

### CLI und MCP

Alle Menüaktionen, die Tastenbelegungen und beide externen Zugänge
verwenden dieselben [Befehle](../Sources/HyprMacKit/Command.swift).
Die CLI gibt Ergebnisse als JSON aus.

```sh
ctl=.build/release/hyprmacctl
"$ctl" --help
"$ctl" desktop enable true
"$ctl" desktop status
"$ctl" layout set master
"$ctl" layout ratio 0.6
"$ctl" window drop focused 300 200
"$ctl" window set_floating focused true
"$ctl" window move focused code
"$ctl" workspace focus code
"$ctl" events since 0
"$ctl" desktop enable false
```

Für wiederholbare Aktionen die Fenster-ID aus `desktop status` verwenden.
`layout ratio` setzt den Wurzelsplit in Dwindle oder den Master-Anteil
auf 0,1 bis 0,9. Eine Annahmebestätigung kann der Animation vorausgehen.
`windows[].atTarget` zeigt den letzten Geometrieabgleich mit einem Punkt Toleranz.
`desktop refresh` fordert einen erneuten Abgleich an.

Ein MCP-Client startet den absoluten Pfad zu `hyprmacctl` mit dem Argument
`mcp` über stdio. Beispiel für einen Client mit `mcpServers`-Konfiguration
und einem angenommenen Installationspfad im Anwendungsordner.

```json
{
  "mcpServers": {
    "hyprmac": {
      "command": "/Applications/HyprMac/hyprmacctl",
      "args": ["mcp"]
    }
  }
}
```

`workspace_focus` erwartet zum Beispiel `{"workspace":"code"}`.
`window_set_floating` nimmt `{"window":"focused","floating":true}` an.
Die App muss für die Ausführung laufen. Der lokale Server verarbeitet
eine JSON-RPC-Anfrage pro Verbindung über `~/.hyprmac/control.sock`.
Ordner und Socket sind auf den Benutzer beschränkt. Prozesse mit derselben
Benutzer-ID können HyprMac steuern. Nur vertrauenswürdige MCP-Clients anbinden.
Es gibt keinen Netzwerkport und keinen Befehl für beliebigen Lua-Code.

`events since 0` liefert die letzten 256 Ereignisse des laufenden Prozesses.
Für weitere Abfragen den zurückgegebenen Cursor verwenden. Das Protokoll
enthält angenommene Aktionen, Konfigurationswechsel und hinzugekommene
oder entfernte Fenster. Nach einem Neustart wieder mit 0 beginnen.
Dauerhafte Abonnements sind noch offen.

## Grenzen dieser Version

- Die virtuellen Workspaces verwenden die macOS-Minimierung. Dock-Animationen
  haben eigene Laufzeiten. Ein Fenster, das Minimierung ablehnt, kann sichtbar
  bleiben. Nach einem Absturz sind minimierte Fenster über das Dock erreichbar.
- Die Zuordnung verwendet Display-UUID, Boot-Sitzung, Prozess, Startzeit soweit
  verfügbar und die private Funktion `_AXUIElementGetWindow`. Fenster ohne
  verlässliche Nummer werden übersprungen. Die App verwendet zusätzlich
  private, rein lesende SkyLight-Funktionen. Diese können sich bei macOS-Updates
  ändern. Ist die Zuordnung unklar, wartet HyprMac mit dem Platzieren. Mit
  `hyprmacctl desktop refresh` lässt sie sich neu einlesen.
- Vollbild-Spaces, Dialoge und Fenster auf mehreren Schreibtischen werden
  nicht gekachelt. Programme mit unvollständiger AX-Unterstützung können
  sich der Anordnung entziehen.
- `~/.hyprmac/state.json` enthält den versionierten Desktopzustand. Beim
  Systemneustart bleiben Layoutpräferenzen erhalten. Fenster werden neu
  zugeordnet. Unlesbare Zustände werden unter einem separaten Namen aufbewahrt.
- Bei fehlendem Bild, überdeckten Fenstern, Floating oder einem Wechsel
  zwischen Monitoren verwendet HyprMac den direkten AX-Weg. Die Geschwindigkeit
  hängt von der Zielanwendung ab. Bei eigenen Systemanimationen können
  Größenänderung und Bewegung nacheinander ablaufen.
- Die [adaptive Maske](../Experiments/WindowAnimation/AdaptiveParking.md)
  für geparkte Fenster bleibt ein Experiment. Spezial-Workspaces,
  eigene Lua-Plugins und programmierbare Event-Handler sind spätere Ausbaustufen.

## Entwicklung

### Prüfen

#### Ohne Fenster

Build, Swift-Tests und Formatprüfung lassen den Schreibtisch unverändert.

```sh
swift build
swift test
xcrun swift-format lint --strict --recursive Sources Tests App Package.swift
bash scripts/build.sh
```

#### Mit sichtbaren Testfenstern

**Vor jedem Lauf auf einem gemeinsam genutzten Mac die Zustimmung der
Person am Rechner einholen.** Auch die isolierten Hilfsfenster können
laufende Arbeit verdecken und den Fokus übernehmen.

`python3 scripts/test-app.py` verwendet ein temporäres Verzeichnis,
einen eigenen App-Prozess und einen separaten Hilfsprozess.
Der Test begrenzt die Fensterverwaltung auf dessen PID und registriert
keine globalen Tastenbelegungen. Der Prozess braucht Bedienungshilfen.
Er prüft Tiling, Workspace-Wechsel, Live Reload, den Neustart bei offenen
Fenstern, Ereignisse, MCP und den Erhalt extern minimierter Fenster.
Für Master verwendet er Fenster mit Mindestbreiten von 35 und 75 Prozent
der Arbeitsfläche und prüft den Wechsel zwischen Stapel und Spalten.

Mit `python3 scripts/test-app.py --workspaces` öffnet der Hilfsprozess zwei
Fenster auf dem Hauptmonitor. Der Test verteilt sie auf zwei Workspaces,
wechselt über CLI und MCP und prüft Zielnamen, Fokus, Minimierung und
Rückkehr über einen leeren Workspace. Er sendet keine Tastendrücke.

`python3 scripts/test-app.py --workspace-rules` benötigt mindestens zwei aktive
Monitore. Der Test öffnet zwei Hilfsfenster pro Monitor, verschiebt einen
sichtbaren Workspace per Lua-Reload und prüft Verlauf, manuelles Layout,
Minimierung und die Rückkehr per CLI und MCP. Die Testkonfiguration liegt
im temporären Verzeichnis.

Mit `python3 scripts/test-app.py --keyboard` öffnet der Hilfsprozess zwei
Fenster pro Monitor. Der Test prüft über CLI und MCP den Fokuswechsel,
Maximieren und Wiederherstellen, den Tausch, die Größenänderung und bei
mehreren nebeneinander angeordneten Monitoren auch den Monitorwechsel.
Er sendet keine globalen Tastendrücke.

Mit `python3 scripts/test-app.py --recovery` lässt sich ein echter Absturz
des isolierten App-Prozesses per SIGTRAP simulieren. Der Test prüft den
Wiederanlauf, den einminütigen Schutz, Pausieren und Beenden. Dabei kann
macOS einen Diagnosebericht für die Test-App anlegen.

Mit `python3 scripts/test-app.py --gestures` hält die private Sitzung eine
Testgeste zwischen zwei Signalen. Nur der Hilfsprozess ändert das gegriffene
Testfenster. Der Test vergleicht die Vorschau mit den endgültigen Größen,
prüft das Umschalten per CLI und MCP und die direkte Anpassung mit und
ohne Allowlist. `python3 scripts/test-app.py --gesture-displays` prüft
den Monitorwechsel mit zwei Fenstern pro Monitor. Beide Tests verzichten
auf globale Mausereignisse.

Mit `python3 scripts/test-app.py --drops` lässt sich das Verschieben mit
zwei eigenen Testfenstern pro Monitor prüfen. Der Test vergleicht auch die
nativen Schreibtische mit der MCP-Ausgabe. Bei mehreren Schreibtischen
auf dem Hauptmonitor prüft er das Anheften und Lösen eines Testfensters.

Zwei separate Aufrufe testen die Vorschau ausschließlich mit den Fenstern
des Hilfsprozesses. `python3 scripts/test-app.py --stream` prüft die Übergabe,
die Richtungsumkehr und das Abschalten. Fehlt die Freigabe, prüft er die
direkte AX-Platzierung. `python3 scripts/test-app.py --stream-displays`
setzt die Freigabe voraus und öffnet zwei Testfenster pro Monitor.

### Gemeinsame DMG erstellen

Baue im Projektstamm auf Apple Silicon ab macOS 26. Du brauchst Xcode,
XcodeGen, Python 3.9 oder neuer und das Homebrew-Paket `luajit`. Beim ersten
Lauf laden die Build-Skripte Sparkle 2.11.0 und die Abhängigkeiten für
HyprTerm und HyprVoice. Sie prüfen das Sparkle-Archiv per SHA-256. Der
lokale Test erstellt ein ad hoc signiertes Abbild mit dem Zusatz `-local`.
Die optionale Paketprüfung lädt das Abbild schreibgeschützt und führt nur
die vier Lua-Interpreter aus. Verwende dafür ausschließlich deinen eigenen Build.

```sh
python3 scripts/dmg --local
HYPRMAC_TEST_DMG="$PWD/.build/HyprMac-0.2.0-arm64-local.dmg" swift test --filter theSuiteInstallsFourIndependentAppsWithTheirOwnLuaInterpreters
```

Für eine Veröffentlichung brauchst du eine **Developer ID Application** wie
unter [Stabile lokale Signatur](#stabile-lokale-signatur). Das Skript liest
`HYPRMAC_SIGN_IDENTITY` oder `~/.config/hyprmac/signing-identity`. Lege das
Schlüsselbundprofil einmal an. Ersetze `ACCOUNT` und `TEAMID` durch deinen
Apple Account und die Team-ID. Das anwendungsspezifische Passwort gibst du
erst bei der verdeckten Abfrage ein. Besteht das Profil schon, überspringe
die erste Zeile.

```sh
xcrun notarytool store-credentials HyprMac --apple-id ACCOUNT --team-id TEAMID
python3 scripts/dmg --release HyprMac
python3 scripts/dmg --verify .build/HyprMac-0.2.0-arm64.dmg
```

Zusätzlich muss der private Sparkle-Schlüssel für den Account
`de.frankhildebrandt.HyprMac.updates` im lokalen Schlüsselbund liegen.
Das Skript gleicht den öffentlichen Schlüssel vor dem Signieren mit
`scripts/dmg/updates.py` ab. Halte den Schlüssel für Folgeversionen verfügbar.
Für eigene Distributionen brauchst du eigene [Sparkle-Schlüssel](https://sparkle-project.org/documentation/)
und eigene Feed-Adressen.

Der Release-Build benötigt einen sauberen Git-Arbeitsbaum. Er exportiert
`HEAD`, baut die vier Apps neu und signiert alle Programme mit Hardened
Runtime und Zeitstempel. Danach signiert er die DMG und sendet nur dieses
Abbild zur [Notarisierung an Apple](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).
Nach der Annahme hängt er das Ticket an, prüft das Abbild und die enthaltenen
Apps mit Gatekeeper und erzeugt die Datei `.sha256` für die fertige DMG in
`.build`. Bei einem Abbruch nach der Einreichung bleiben Abbild und
Einreichungs-ID im protokollierten Pfad beziehungsweise in der Ausgabe
erhalten. `--verify` wiederholt die Prüfung ohne erneuten Upload.

Nach dem Anheften des Tickets signiert das Skript die endgültigen DMG-Bytes
und jeden der vier XML-Feeds mit Sparkle. Jeder Feed enthält die Bundle-ID
und die Buildnummer der zugehörigen App. Erhöhe bei Folgeversionen
`CURRENT_PROJECT_VERSION` für jede aktualisierte App und verwende eine neue
DMG-Version. Veröffentliche DMG, Prüfsumme, `HyprMac.xml`, `HyprBrowser.xml`,
`HyprTerm.xml` und `HyprVoice.xml` gemeinsam als neuesten stabilen GitHub-Release
mit passendem Tag, etwa `v0.2.0`. Halte die Dateinamen und signierten Inhalte
unverändert.
