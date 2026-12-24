# HyprTerm als natives Fenster

Dieses Experiment verbindet ein AppKit-Fenster, eine eigene PTY und
[Ghosttys Metal-Renderer](../GhosttyMetal/README.md). Es hat ein separates
[XcodeGen-Projekt](project.yml). Der normale Build der Suite braucht weder
Ghostty noch Zig. Es wird keine App installiert.

**Stand vom 18. Dezember 2026.** Der dritte Versuch mit dem Testfenster
bestand auf einem Apple M5 Pro unter macOS 26.6.2. Der Diagnose-Build
(CDHash `95175caf`) verwendete ein synthetisches PTY-Kind und den
Bildschirmmaßstab 1×. Die interaktive Shell und echte Tasten blieben
ungeprüft. Der aktuelle interaktive Build enthält weitere Änderungen
an Eingabe und PTY.

| Vorgang | Zeit bis zur Präsentation laut Metal |
| --- | ---: |
| Startbild ab Eintritt in `main()` | 167,148 ms |
| Farbiges UTF-8-Echo ab synthetischer Eingabe | 28,473 ms |
| Größenwechsel mit erneuter Übergabe der VT-Ansicht | 27,691 ms |

Beim ersten Zeichnen meldete Metal wieder `presentedTime = 0`. Die Zeit
ab `main()` enthält deshalb einen zweiten Zeichenversuch für dasselbe
Startbild. Echo und Größenwechsel gelangen jeweils beim ersten Versuch.
Alle vier GPU-Kopien einschließlich der Ränder stimmten pixelgenau mit
der Referenz überein. Das Panel wechselte von 640 × 360 auf 560 × 300
Punkte und das Raster von 61 × 16 auf 53 × 13 Zellen. Die neue VT-Ansicht
lief im selben Prozess. Das PTY-Kind meldete dieselbe PID.

AppKit meldete das Panel bei jeder Prüfung auf dem aktiven Schreibtisch
als mindestens teilweise sichtbar. Die Probe registrierte keine Aktivierung.
Die Zeiten sind Einzelwerte mit Prüfaufwand. Die physische Displaylatenz
bleibt offen.

Bei `34c5a46` endete die Probe mit `noPresentation`. Beim zweiten Lauf
(CDHash `aaf0dbe9`) stimmten beide GPU-Kopien des Startbildes mit der
Referenz überein. Beide Zeitstempel blieben null. Der Lauf endete vor
Echo und Größenwechsel. In allen drei Läufen beendeten sich die App und
das synthetische Kind selbst.

## Bauen und fensterlos testen

Apple Silicon, macOS ab 26 mit aktivem SIP, Xcode mit Swift ab 6.2,
XcodeGen und ein für den CLI-Prozess zugängliches Metal-Gerät werden
benötigt. Im vollständigen Repository vom Stamm aus ausführen.

```sh
cd Experiments/HyprTerm/NativeWindow
bash ../GhosttyMetal/prepare.sh
swift build --scratch-path .build/verify -j 3
swift test --scratch-path .build/verify -j 3
swift test --scratch-path .build/verify -j 3 -c release
xcrun swift-format lint --strict -r Package.swift App Sources Tests
bash build.sh
HYPRTERM_TEST_APP="$PWD/.build/xcode/Build/Products/Release/HyprTerm.app" \
  swift test --scratch-path .build/verify -j 3 --filter theInstalledWindowLaunchesAsAForegroundApplication
```

Die [Vorbereitung](../GhosttyMetal/prepare.sh) lädt die festgelegten
Versionen von Ghostty und Zig, prüft die Archive und baut beide nativen
Bibliotheken. Nach Änderungen an der Brücke oder Löschen der Bibliotheken
erneut ausführen. `build.sh` prüft das und bricht bei einer veralteten
Brücke ab. Der Build für die DMG erneuert sie selbst. Der Build erzeugt und prüft
das lokal ad hoc signierte `.build/xcode/Build/Products/Release/HyprTerm.app`
einschließlich `HyprTermFixture` und dem [App-Icon](App/AppIcon.icon).
Die Pakettests prüfen die ICNS-Datei und das 1024-Pixel-Bild im kompilierten
Katalog. Keiner dieser Schritte startet die App.

Swift Testing prüft die PTY mit eigenen synthetischen Kindern und den
Bildweg mit Metal-Texturen ohne Fenster. Es prüft unter anderem geteiltes
UTF-8, VT-Antworten, Bildinhalt, Rand, Maßstabswechsel, Abbruch und den
Schließpfad mit und ohne Jobs. Die Tests rufen AppKit-Ansichten ohne
Fenster mit synthetischen Ereignissen auf. Fokus, echte Tasten und die
Präsentation auf einem Display bleiben ungeprüft.

### Größenänderungen bei Vollbildprogrammen

Auf dem alternativen Bildschirm gibt HyprTerm dem Programm nach dem
Größenwechsel bis zu 16 ms Zeit für eine Antwort auf `SIGWINCH`. Sobald
die Ausgabe eintrifft, kann das neue Bild erscheinen. Ohne Antwort
zeichnet HyprTerm den vorhandenen Inhalt in der neuen Größe. Wenn sich
nur der Rand um das Textgitter ändert, bleibt die PTY-Größe gleich
und HyprTerm wartet auf keine neue Antwort. Auch beim normalen
Shell-Bildschirm entfällt diese Frist.

Für synchronisierte Ausgabe (DEC-Modus 2026) bleibt der letzte Stand
sichtbar, während die PTY weiter Daten und Antworten überträgt. Weil
ein Resize in Ghostty diesen Modus beendet, übernimmt HyprTerm erst nach
der Aktualisierung die zuletzt angeforderte Größe. Fehlt das Endsignal,
löst HyprTerm die Sperre nach 250 ms oder beim Ende der Ausgabe. Dabei
bleibt eine angefangene Escape-Sequenz erhalten.

## Manuelle Variante

Ein separater, ausdrücklich freigegebener Start des Bundles ohne Argumente
öffnet ein reguläres, aktivierendes Fenster mit 900 × 560 Punkten Inhalt.
**Ablage → Neues Fenster** und `app.new_terminal` öffnen jeweils ein
weiteres Fenster. [TerminalApplication](App/TerminalApplication.swift)
verwaltet die Fenster in einer regulären App mit einem Symbol im Dock.
HyprMac startet die App gegebenenfalls mit `--await-window` und fordert
anschließend genau ein Fenster über den Socket der zurückgegebenen PID an.
Eine fehlgeschlagene Verbindung vor dem Versand darf erneut versucht werden.
Bei verlorener Antwort wird der Auftrag nie wiederholt. Ein zusätzlich
erzwungener Start ohne Argumente übergibt den Auftrag an die ältere App
unter demselben Pfad und beendet sich.

Im separaten Dock-Test nutzte eine Testkopie mit eigener Bundle-ID das
synthetische PTY-Kind anstelle der Login-Shell. Zwei normale Aufträge
und ein erzwungener Zweitstart ergaben drei Fenster mit jeweils neuem
Tastaturfokus. Nach jedem Schritt meldete AppKit genau eine reguläre App
und dieselbe PID. Beim Schließen in umgekehrter Reihenfolge blieben die
anderen Fensternummern erhalten. Nach dem letzten Fenster waren die App
und ihre Testprozesse beendet. Der Test zählt reguläre App-Prozesse und
Fenster, ohne das Dock aufzuzeichnen.

Für gekachelte Fenster nutzt HyprTerm wie HyprBrowser die gesamte Höhe
einschließlich der Titelleiste und blendet die drei Fensterknöpfe aus.
Das Modul [HyprWindowing](../../../Sources/HyprWindowing) liest beim Start,
bei Aktivierung und nach Kacheländerungen `desktop.status` über den lokalen
Socket. Nur ein Treffer für die eigene PID und Fensternummer zählt.
Bei Floating, pausiertem Tiling oder einem fehlgeschlagenen Abgleich
kehrt die native Leiste zurück. Die äußere Fenstergröße bleibt gleich.

HyprTerm startet im Benutzerverzeichnis **die interaktive Login-Shell des
macOS-Kontos** mit eigener PTY. Die App liest den Pfad mit `getpwuid_r`.
Falls kein absoluter Pfad ermittelbar ist, verwendet sie `/bin/zsh`.
Ein vorangestellter Bindestrich im Aufrufnamen kennzeichnet die Login-Shell.
Die Startumgebung enthält `HOME`, `SHELL`, `USER`, `LOGNAME`, `LANG`, `TERM`,
`COLORTERM` und `PATH`. Die Shell kann diese Werte beim Start verändern.
Systemweite und persönliche Startdateien wie `~/.zprofile` und `~/.zshrc`
laufen mit den Rechten des Benutzers. Es gibt keine Sandbox. Die App
akzeptiert über IPC keine Startbefehle, Textargumente oder Tastenfolgen.
Alle Fenster teilen den lokalen Socket der App. Für `terminal.copy` und
`terminal.paste` ist eine Bestätigung im fokussierten Terminal nötig.
Die Darstellungsbefehle wirken im aktiven Fenster oder in dessen Palette.

Der fensterlose Login-Test startet eine echte zsh in einem temporären
Benutzerverzeichnis. Eigene Testdateien prüfen die Reihenfolge von
`.zprofile` und `.zshrc`, Login-Modus, interaktive PTY und Arbeitsordner.

- Für Text und Tottasten nutzt die Ansicht das AppKit-Textsystem.
  Erst bestätigter Text geht als UTF-8 zur PTY. Beispiele sind Akzente
  und `~` über `⌥N` und die Leertaste auf deutscher Tastatur.
  Solange ein Akzent vorgemerkt ist, brechen Rückschritt und Escape
  nur die Komposition ab. Die App ersetzt keine bereits an die Shell
  gesendeten Zeichen. Sie fordert beim interaktiven Start über einen
  flüchtigen Standardwert Tastenwiederholung an. Explizite Einstellungen
  haben Vorrang. Der echte Tastaturweg bleibt ungeprüft.
- HyprTerm kodiert Steuerkombinationen, Return, Tab und Rückwärts-Tab,
  Escape, Lösch- und Navigationstasten passend zum aktiven Modus der PTY.
  Ghosttys Tastaturencoder übernimmt die erweiterten Modi. Die Tests
  prüfen die Aktivierung und Rücknahme des Kitty-Tastaturprotokolls und
  von xterms `modifyOtherKeys` (Stufe 2) an einer echten Test-PTY. Im
  klassischen Modus bleiben die einzelnen Steuerbytes erhalten. Eine
  fensterlose Ansicht schickt außerdem **Ctrl+X**, **Ctrl+E** direkt
  über AppKit an ein Testkind. Beide Wahltasten bleiben für Sonderzeichen
  verfügbar. Unbekannte Funktionstasten senden keine U+F7xx-Codes.
  Es gibt keine gesonderten Meldungen beim Loslassen einer Taste und
  keine sichtbare Vorbearbeitung für komplexe Eingabemethoden.
- Mausrad und Trackpad scrollen im sichtbaren Verlauf. Bei aktiver
  Mauserfassung kodiert Ghostty die Position und die Radbewegung für die PTY.
  Im alternativen Bildschirm mit Modus 1007 gehen sonst Pfeiltasten an die PTY.
  Umschalt oder `terminal.scroll` bewegt nur den Ausschnitt. Eingaben kehren
  zur aktuellen Ausgabe zurück. Für den Verlauf gelten ungefähr 10.000 Zeilen
  oder 16 MiB pro Terminalzustand. Die Tests prüfen unter anderem ein lokales
  AppKit-Ereignis ohne Fenster, die Metal-Pixel, die Auswahl im Verlauf und
  die Bytes am PTY.
- Programme mit aktiver Mauserfassung erhalten Klicks mit der linken,
  mittleren und rechten Taste. Ghostty kodiert je nach Modus auch Ziehen
  und Loslassen. **⇧** beim Drücken der linken Taste reserviert die Geste
  für die Textauswahl. Im Verlauf bleibt die Auswahl auch ohne **⇧** lokal.
- **⌘-Klick** öffnet HTTP- und HTTPS-Links aus der aktuellen Ausgabe oder dem
  Verlauf in HyprBrowser. Bei abweichendem OSC-8-Linktext fragt HyprTerm
  vor dem Öffnen nach. Die persönliche Option `link_target` erlaubt
  `"new_window"` (Standard), `"new_tab"` und `"window:Terminal"`. Details
  stehen im [Handbuch](../../../Docs/HyprTerm.md#weblinks-öffnen).
  HyprTerm startet bei Bedarf `/Applications/HyprBrowser.app` und schickt
  das Ziel über den lokalen Socket. Nach Versand erfolgt kein zweiter Versuch.
- Ziehen markiert Text, Doppelklick ein Wort und Dreifachklick die logische
  Zeile. Ghostty hebt die Auswahl hervor. **⌘C** kopiert unformatierten Text
  ohne automatische Umbrüche. Ohne Auswahl bleibt die Zwischenablage erhalten.
  **⌘V** fügt Text entsprechend dem aktuellen Bracketed-Paste-Modus ein.
  Ohne diesen Modus fragt HyprTerm bei Zeilenumbrüchen vorher nach.
  **Ctrl+C** sendet weiterhin das Steuerzeichen für den Abbruch.
- Die Sitzung ist **temporär**. Beim Schließen oder Beenden prüft
  [HyprTerm](Sources/NativePTY/Jobs.c) die ursprüngliche Shell, die
  Vordergrundgruppe, direkte Kindprozesse und weitere Prozesse mit
  derselben kontrollierenden PTY. Läuft nur die ursprüngliche Shell
  und ist der Schreibpuffer leer, schließt das Fenster direkt.
  Ein angefangener Befehl am Prompt geht dabei verloren.
- Bei laufenden oder angehaltenen Jobs, einem per `exec` eingewechselten
  anderen Programm und bei unklarem Zustand fragt HyprTerm nach.
  Das Fenster kann im Hintergrund weiterlaufen. Alternativ lässt sich die
  Sitzung beenden oder das Schließen abbrechen. Die Prüfung ist eine Momentaufnahme.
  Sie erkennt weder ungespeicherte Eingaben noch jeden Shell-Builtin.
  Eine bestätigte Trennung der PTY kann Programme durch Hangup beenden.
  Die App sendet ihnen kein zusätzliches Kill-Signal.
  Wenn die Shell endet und die PTY schließt, schließt das Fenster
  unabhängig vom Exitstatus. Hält ein Hintergrundprozess die PTY offen,
  kann das Fenster bestehen bleiben. Eine bei `exec` geschlossene Pipe
  unterscheidet Startfehler von einem späteren Exit mit Status 126 oder 127.
- Bei einem Darstellungs- oder Übertragungsfehler der laufenden Sitzung
  stoppt HyprTerm Ein- und Ausgabe. Wer das Fenster offen lässt, kann
  noch das letzte Bild lesen. Vor dem Beenden fragt HyprTerm weiterhin
  nach. Nach dem Beenden oder einem Absturz gibt es keinen
  Wiedereinstieg. Ein dauerhafter Sitzungsdienst fehlt.

**Ablage → In den Hintergrund legen** erhält auch eine freie Shell.
**Ablage → Sitzungen…** oder **⌘P** zeigt offene und ausgeblendete Sitzungen.
Sind alle Fenster ausgeblendet, öffnet ein Klick auf das Dock-Symbol die Auswahl.
Suche nach Programm, Ordner oder Nummer, wähle mit den Pfeiltasten und bestätige mit Return.
Die App hält das Fenster und seine PTY im Speicher. Die Auswahl liest keine
Terminalausgabe. Über [CLI und MCP](../../../Docs/Control.md#hyprterm-sitzungen)
sind nur Kennung, Nummer und Zustand abrufbar.

Jedes neue Fenster liest `~/.config/hyprterm/config.lua`. Die
[Vorlage](../../../Examples/terminal.lua) enthält `bind("cmd+w", "app.close_terminal")`,
`bind("cmd+p", "terminal.session.show")`, `bind("cmd+c", "terminal.copy")` und `bind("cmd+v", "terminal.paste")`.
Jede dieser Aktionen darf einmal an `cmd` und einen eigenen Buchstaben von `a` bis
`z` gebunden sein. Ohne Belegung bleibt das Kürzel frei. Die [Command API](../../../Docs/Control.md#unabhängige-ipc-server)
kann über HyprMac das fokussierte Fenster schließen. Die anderen Sitzungen
bleiben aktiv. Beim Beenden der App prüft HyprTerm die Fenster nacheinander.
**Geöffnet lassen** bricht den Vorgang für die übrigen Fenster ab.

Die eigenen Texte folgen macOS mit englischem Rückfall. Auch
`option("language", "de")` ist möglich. Unterstützt werden `de`, `en`,
`fr`, `es` und `it`. Ohne LuaJIT unter `/opt/homebrew/opt/luajit/bin/luajit`
oder bei ungültiger Konfiguration gelten macOS-Sprachwahl und kein Kürzel.
Das neue Fenster zeigt dann einmal je Fehler Zeile und Grund, aber keine
Werte aus der Datei.
Die Grundfarbe bleibt deckend, sofern kein gespeicherter Standard oder
Projektwert sie überschreibt. Für die eingeschränkte Lua-Auswertung
und Übersetzung verweisen relative Symlinks auf die gemeinsam genutzten
Quellen in `Sources/HyprConfig`. Zwei weitere verweisen auf die Module
`Sources/HyprIPC` und `Sources/HyprWindowing` im Repository.

## Werkzeuge

[Benannte Programme](../../../Docs/HyprTerm.md#werkzeuge-starten) erhalten
eine eigene PTY. Die persönliche Lua-Datei legt Programm, Argumente,
Arbeitsordner und Wiederverwendung fest. Die Menükürzel teilen die
Kürzelsyntax in `Sources/HyprConfig/Shortcut.swift` mit HyprMac.
`app.open_terminal_tool` überträgt ausschließlich den Namen.
Vor dem Anlegen eines Fensters prüft die App auf dem MainActor, ob
bereits eine passende Sitzung existiert. Das verhindert doppelte
Starts bei kurz aufeinanderfolgenden Aufrufen. Mit `reuse = false`
erhält jeder Aufruf eine eigene Sitzung.

## Darstellung pro Fenster

Unter **Darstellung** und **HyprTerm → Einstellungen…** öffnet AppKit
dieselbe frei bewegliche Palette. Die [Bedienungsanleitung](../../../Docs/HyprTerm.md#darstellung-pro-fenster)
beschreibt Hintergrund, Effektregler, Schrift und Farben in Display P3.
Die Vorschau zeichnet einen festen Beispieltext und das Motiv mit Ghostty
und Metal ohne PTY. Die laufende Shell bleibt während der Änderung erhalten.

[AppearancePreferences](Sources/TerminalWindow/AppearancePreferences.swift)
hält die Änderungen je Fenster im Speicher. **Als Standard speichern**
schreibt nur die Anpassungen als `HyprTerm.Appearance` in die App-Einstellungen.
**Zurücksetzen → Lua-Einstellungen verwenden** und anschließend
**Als Standard speichern** löscht diesen Eintrag. Bestehende Fenster und
die persönliche Lua-Datei bleiben unberührt. Es gelten weiterhin
`project(...)` und die nächste gültige Projektdatei.

Menü und [Command API](../../../Docs/Control.md#hyprterm-darstellung)
nutzen dasselbe Modell. Die fensterlosen Tests prüfen Menüaktionen,
getrennte Einstellungen, Projektvorrang, Shader-Regler, Farbpixel sowie
Schriftwechsel in einer Testsitzung. Eine Sichtprüfung der Palette steht aus.

## Hintergrund

Für 80 % Deckkraft und einen Wolkenanteil von 60 % in Hot Pink in der
[Lua-Vorlage](../../../Examples/terminal.lua) diese drei Zeilen aktivieren
und ein neues Fenster öffnen.

```lua
option("background_opacity", 0.8)
option("background_shader", "hot-pink-clouds")
option("background_shader_opacity", 0.6)
```

Bei mehreren Angaben zählt die letzte. Die Deckkraft reicht von `0` bis `1`
(Vorgabe). Der Shader `"none"` (Vorgabe) lässt die Fläche einfarbig.
Bei `0` entfällt der Shader. Die [Bedienungsanleitung](../../../Docs/HyprTerm.md#projektordner)
zeigt die Auswahl pro Ordner. Die persönliche Lua-Datei wird beim Start
gelesen. In sichtbaren Fenstern fragt HyprTerm ungefähr alle 300 ms mit
`PROC_PIDVNODEPATHINFO` das Arbeitsverzeichnis des eigenen PTY-Kindes ab.
Beim Wechsel sucht eine separate Queue die nächste `.hyprterm.lua`. Das
funktioniert mit leerem Prompt, ohne Shell-Erweiterung und ohne OSC 7.
Die Projektdatei wird ausschließlich als Deklaration gelesen. Ein
verspätetes Ergebnis für einen bereits verlassenen Ordner entfällt.

Der [Shader-Katalog](../../../Docs/HyprTermShaders.md) beschreibt die
Regler und `random`. Ein [Resolver](Sources/TerminalWindow/BackgroundResolver.swift)
pro Fenster merkt sich die Auswahl je Projekt. Die Metal-Pipeline wird beim
ersten Einsatz einer Motivgruppe kompiliert und im Fenster wiederverwendet.

[TerminalLayers](Sources/TerminalWindow/TerminalLayers.swift) legt die
Deckkraft nur für die hintere Ebene fest. Die Animation läuft mit bis
zu 15 Bildern pro Sekunde auf einer eigenen Queue. Die längste Seite
bleibt auf 1.280 Pixel begrenzt. Die Schrift nutzt die volle Auflösung.
Bei „Bewegung reduzieren“ oder `speed = 0` genügt ein Standbild pro Größe, bei vollständiger
Verdeckung pausiert die Animation. Der fensterlose Test prüft Ebenen,
Deckkraft, Shader-Pixel, Zeitverlauf und explizite Zellfarben bei 1× und 2×.
Die sichtbare Kombination mit dem Schreibtisch bleibt ein manueller Test.

## PTY und Bildweg

[WindowSession](Sources/TerminalWindow/WindowSession.swift) verarbeitet
Eingabe, Leseereignisse, Resize und Zeichnen auf einer seriellen Queue.
Die [PTYSession](Sources/TerminalWindow/PTYSession.swift) behält das
maßgebliche VT-Terminal. Nur dieses beantwortet Terminalabfragen.
Eine zweite VT-Instanz lädt einen Snapshot und bekommt anschließend alle
Bytes in Reihenfolge. Die laufende Ansicht liest mit `receiveAvailable()`
ohne zu blockieren. Das Testprogramm prüft mit `expect(_:timeout:)` die
gesamte erwartete Bytefolge über alle Teilstücke mit einer gemeinsamen
Frist von standardmäßig fünf Sekunden.

Tasten, VT-Antworten und eingefügter Text teilen sich einen geordneten
Schreibpuffer. Eine Einfügung darf ihn auf höchstens 1 MiB füllen.
Größere Einfügungen werden vor der ersten Übertragung abgewiesen.
Für nachfolgende Tasten und Antworten bleiben 64 KiB reserviert.
Nach einer Teilübertragung, `EAGAIN` oder `EINTR`
sendet ein Schreibereignis ausschließlich die noch ausstehenden Bytes.
Passt eine Taste oder VT-Antwort nicht mehr hinein, hält HyprTerm die Verarbeitung
an und warnt. Ein Teil der bisherigen Eingaben kann bereits bei der Shell
angekommen sein. Es gibt keine automatische Wiederholung. Der Test hält
das Lesen im synthetischen Kind bis zu einem Resize an und prüft dann
32 KiB Muster samt nachfolgender Endmarke bytegenau.

AppKit bestimmt Größe und Maßstab in Backing-Pixeln. Das Raster passt
ganze Zellen der gewählten Schrift (Standard 16 Punkt) mit 12 Punkten Mindestrand je Seite
und 10 Punkten oben und unten ein. Die PTY erhält über `TIOCSWINSZ`
Zellzahlen und Pixelmaße ohne Rand. Bei einem Maßstabs- oder Schriftwechsel entsteht
ein neuer Renderer für dieselbe Sitzung.

Ghostty übergibt nach Abschluss seines GPU-Auftrags eine geliehene
IOSurface-Textur. [TerminalSurface](Sources/TerminalWindow/TerminalSurface.swift)
löscht das Drawable in der Hintergrundfarbe oder bei separater
Hintergrundebene transparent. Es kopiert die Zellen per Metal-Blit
pixelgenau hinein. Bei einer veralteten Größe wird das Bild
verworfen. Die GPU-Kopie ist vor Rückgabe der geliehenen Textur abgeschlossen.
`nextDrawable()`, PTY-Zugriffe und GPU-Wartezeiten liegen außerhalb des
MainActor. Die interaktive Variante liest keine Bilddaten zur CPU zurück.
Je Leseereignis verarbeitet sie bis zu acht Portionen à 16 KiB vor dem
nächsten Bild. Danach kann die Queue wieder Eingaben annehmen.
Bei vollständiger Verdeckung liest die App die PTY weiter und beantwortet
Terminalabfragen. Sie fordert dann keine neuen Drawables an. Beim
Sichtbarwerden zeichnet sie den aktuellen Zustand mit der letzten Größe.

## Separater sichtbarer Einzelversuch

**Nur nach ausdrücklicher Freigabe für genau diesen Lauf** im oben
genannten Verzeichnis `bash smoke.sh` aufrufen. Das Skript startet
ausschließlich `--smoke` mit privatem temporärem Home und festem
synthetischem Kind. Keine Shell, Nutzerkonfiguration, globalen Ereignisse,
Aufnahme oder Zugriffe auf andere Fenster. Ein einziges rahmenloses,
nicht aktivierendes Panel ignoriert Mausklicks. Es liegt bei (40, 40)
Punkten ab der linken unteren Ecke des Hauptbildschirms und wechselt von
640 × 360 auf 560 × 300 Punkte. Bei Erfolg oder Fehler schließt es
automatisch. Die Laufzeit der App ist auf zehn Sekunden begrenzt.
Zusätzlich hat das Kind einen eigenen Zwölf-Sekunden-Alarm. Es bleibt
auch während des Wartens auf Resize für Alarm und Hangup empfänglich.

Im Versuch hatte ein Dispatch-Worker Signale blockiert. Außerdem stellte
macOS beim Warten mit `sigwait` auf `SIGWINCH` sowohl `SIGHUP` als auch
`SIGALRM` erst nach einem Resize zu. Das Kind setzt seine Signalmaske
vor `exec` zurück. Das Testprogramm wartet mit `sigsuspend` und einem
`sig_atomic_t`-Flag. Der [Regressionstest](Tests/TerminalWindowTests/FixtureSignalTests.swift)
prüft beide Abbruchsignale separat am eigenen wartenden Kind.

1. Das Kind meldet PID und Zellraster. Die erste Ansicht zeichnet den
   daraus erzeugten Snapshot.
2. Synthetische Eingabe mit UTF-8 und einer zufälligen Marke geht an
   dieselbe PTY. Erst das vollständige farbige Echo löst das Messbild aus.
3. Im selben Fenster trennt die Probe nur die VT-Ansicht und ändert die
   Größe. Das Kind meldet dieselbe PID mit dem per `TIOCGWINSZ` gelesenen
   neuen Raster. Eine neue VT-Ansicht lädt den aktuellen Snapshot im
   **selben Prozess**. Dies prüft keinen Neustart eines Dienstes.
4. Eine separate VT-Referenz erhält die erwartete Ausgabe direkt. Die
   Probe vergleicht ihre Pixel mit der Messkopie aus dem zugehörigen
   Drawable. Zum Abschluss muss das eigene Kind regulär enden.

Die Probe bringt das Panel ohne Aktivierungsanforderung nach vorn.
Sie wartet höchstens eine halbe Sekunde, bis AppKit es als zumindest
teilweise sichtbar meldet. Bei jedem Schritt prüft sie Größe, Aktivierung
und Sichtbarkeit auf dem aktiven Schreibtisch. Das Panel kann während
des Versuchs andere Inhalte verdecken.

Pro Schritt vergleicht die Probe alle Pixel einschließlich des Randes.
Bei `presentedTime = 0` zeichnet sie dasselbe Bild einmal neu. Die
Startzeit bleibt erhalten und die PTY erhält die Eingabe nur einmal.
Meldet Metal erneut null, laufen die folgenden Bildprüfungen weiter.
Bleibt der Rückruf ganz aus, bricht die Probe nach zwei Sekunden ab.
Der Gesamtlauf scheitert, wenn eine Zeitmarke oder der Sichtbarkeitsnachweis
fehlt. Eine erfolgreiche GPU-Kopie allein belegt keine Präsentation.

Die Uhr startet beim Eintritt in `main`, vor dem Schreiben in die PTY
bzw. vor dem Größenwechsel mit erneuter Übergabe. `*-to-encoded-ms`
endet nach dem Einreihen der Messkopie, vor dem Aufruf von `present`
und dem Absenden des Metal-Auftrags. Für `*-to-present-ms` zählt
ausschließlich [`presentedTime`](https://developer.apple.com/documentation/metal/mtldrawable/presentedtime)
aus dem `addPresentedHandler` desselben Drawables auf der Zeitbasis von
`CACurrentMediaTime()`. Die CPU liest die Messkopie erst danach aus.
Die Werte sind Einzelstichproben einschließlich Testaufwand. Zeiten
vor `main`, echte Tastaturereignisse und die physische Displaylatenz
bleiben offen.
