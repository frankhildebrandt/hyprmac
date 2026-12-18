# HyprTerm als natives Fenster

Dieses Experiment verbindet ein AppKit-Fenster, eine eigene PTY und
[Ghosttys Metal-Renderer](../GhosttyMetal/README.md). Es hat ein separates
[XcodeGen-Projekt](project.yml). Der normale Build der Suite braucht weder
Ghostty noch Zig. Es wird keine App installiert.

**Stand vom 18. Dezember 2026.** Der freigegebene sichtbare Lauf
mit `34c5a46` endete nach weniger als einer Sekunde mit `noPresentation`.
App und synthetisches Kind beendeten sich. Es gibt daraus keinen gültigen
Präsentationszeitpunkt und keine Latenzmessung. Das ist ein vorläufiger
Befund. Die interaktive Shell wurde bei diesem Lauf nicht gestartet.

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
```

Die [Vorbereitung](../GhosttyMetal/prepare.sh) lädt die festgelegten
Versionen von Ghostty und Zig, prüft die Archive und baut beide nativen
Bibliotheken. Sie ist einmal nötig, auch nach dem Wechsel von der alten
Metal-Brücke ohne DPI und Zellmaße. Nach Änderungen an der Brücke oder
Löschen der Bibliotheken erneut ausführen. Der Build erzeugt und prüft
das lokal ad hoc signierte `.build/xcode/Build/Products/Release/HyprTerm.app`
einschließlich `HyprTermFixture`. Keiner dieser Schritte startet die App.

Swift Testing prüft die PTY mit eigenen synthetischen Kindern und den
Bildweg mit Metal-Texturen ohne Fenster. Es prüft unter anderem geteiltes
UTF-8, VT-Antworten, Bildinhalt, Rand, Maßstabswechsel, Abbruch und
explizite Bestätigung vor dem Schließen. AppKit, Fokus, echte Tasten und
die Präsentation auf einem Display bleiben in diesen Tests ungeprüft.

## Manuelle Variante

Ein separater, ausdrücklich freigegebener Start des Bundles ohne Argumente
öffnet ein reguläres, aktivierendes Fenster mit 900 × 560 Punkten Inhalt.
Es startet im Benutzerverzeichnis **eine echte interaktive `/bin/zsh -f -i`**
mit eigener PTY und den Rechten des Benutzers. Befehle können echte Dateien
ändern. Es gibt keine Sandbox. Die Umgebung beschränkt sich auf `HOME`,
`SHELL`, `LANG`, `TERM`, `COLORTERM` und `PATH`. Die Shell überspringt
persönliche Startdateien. Ein systemweites `/etc/zshenv` kann ausgeführt
werden. Die App akzeptiert weder Startbefehle noch Eingaben über IPC.

- Für Text und Tottasten nutzt die Ansicht das AppKit-Textsystem.
  Erst bestätigter Text geht als UTF-8 zur PTY. Beispiele sind Akzente
  und `~` über `⌥N` und die Leertaste auf deutscher Tastatur.
  Der echte Tastaturweg bleibt ungeprüft. Return, Rückschritt, Tab, Escape,
  Pfeile und grundlegende Steuerzeichen gehen direkt zur PTY. Die Pfeile
  folgen dem Cursor-Modus. Unbekannte Funktionstasten senden keine
  U+F7xx-Codes. Komplexe Eingabemethoden mit sichtbarer Vorbearbeitung,
  Zwischenablage, Maussteuerung und eine Oberfläche für den Verlauf fehlen.
- Die Sitzung ist **temporär**. Vor dem Schließen des Fensters oder
  Beenden der App fragt HyprTerm nach. Offenlassen ist die sichere Vorgabe.
  Erst nach Bestätigung wird die PTY getrennt. Dies kann Programme durch
  Hangup beenden. Andere können weiterlaufen. Die App listet sie nicht auf
  und sendet ihnen kein zusätzliches Kill-Signal. Vorher Arbeit speichern.
  Wenn die Shell selbst endet, schließt das Fenster unabhängig vom
  Exitstatus. Eine bei `exec` geschlossene Pipe unterscheidet Startfehler
  von einem späteren Exit mit Status 126 oder 127.
- Bei einem Darstellungs- oder Übertragungsfehler der laufenden Sitzung
  bleibt das Fenster bis zur Bestätigung offen. Nach dem Schließen oder
  einem Absturz gibt es keinen Wiedereinstieg. Ein dauerhafter
  Sitzungsdienst fehlt.

Die eigenen Texte folgen macOS mit englischem Rückfall. Optional darf
`~/.config/hyprterm/config.lua` genau eine Sprachoption deklarieren,
etwa `option("language", "de")`. Möglich sind `de`, `en`, `fr`, `es` und `it`.
Ohne LuaJIT unter `/opt/homebrew/opt/luajit/bin/luajit` oder bei ungültiger
Konfiguration gilt die macOS-Wahl. Für die eingeschränkte Lua-Auswertung
und Übersetzung verweisen vier relative Symlinks auf die gemeinsam
genutzten Swift-Quellen in `Sources/HyprConfig` und `Sources/HyprIPC`
des Repositorys.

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

Tasten und VT-Antworten teilen sich einen geordneten Schreibpuffer mit
64 KiB Obergrenze. Nach einer Teilübertragung, `EAGAIN` oder `EINTR`
sendet ein Schreibereignis ausschließlich die noch ausstehenden Bytes.
Passt die nächste Eingabe nicht mehr hinein, hält HyprTerm die Verarbeitung
an und warnt. Ein Teil der bisherigen Eingaben kann bereits bei der Shell
angekommen sein. Es gibt keine automatische Wiederholung. Der Test hält
das Lesen im synthetischen Kind bis zu einem Resize an und prüft dann
32 KiB Muster samt nachfolgender Endmarke bytegenau.

AppKit bestimmt Größe und Maßstab in Backing-Pixeln. Das Raster passt
ganze Zellen der 16-Punkt-Schrift mit mindestens 12 Punkten Rand pro Seite
und 10 Punkten oben und unten ein. Die PTY erhält über `TIOCSWINSZ`
Zellzahlen und Pixelmaße ohne Rand. Bei einem Maßstabswechsel entsteht
ein neuer Renderer für dieselbe Sitzung.

Ghostty übergibt nach Abschluss seines GPU-Auftrags eine geliehene
IOSurface-Textur. [TerminalSurface](Sources/TerminalWindow/TerminalSurface.swift)
löscht das Drawable in der Hintergrundfarbe und kopiert die Zellen per
Metal-Blit pixelgenau hinein. Bei einer veralteten Größe wird das Bild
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

Pro Bild gibt es eine Einzelstichprobe. Die Uhr startet beim Eintritt in
`main`, vor der synthetischen Eingabe bzw. vor Resize samt erneutem Attach.
Die Zwischenzeit bis zum kodierten Kopierauftrag enthält bereits den
synchronen Ghostty-Auftrag. Sie misst keine reine CPU-Zeit.
Für den Endzeitpunkt zählt ausschließlich
`presentedTime` aus dem `addPresentedHandler` desselben Drawables auf der
Zeitbasis von `CACurrentMediaTime()`. Ein fehlender, nullwertiger oder
unplausibler Zeitpunkt macht den Lauf ungültig. Die Intervalle schließen
die Arbeit des Testprogramms und die GPU-Messkopie ein. Die CPU liest und vergleicht
die Kopie erst danach. Das ist weder ein Hardware- noch ein Eingabe-Benchmark.
Prozessstart vor `main`, echte Tastatur und physische Displaylatenz werden
nicht gemessen. Die vorläufigen Bezeichnungen für die Auswertung sind
`main-to-encoded-ms`, `input-to-encoded-ms`, `main-to-present-ms`,
`input-to-present-ms` und `resize-reattach-to-present-ms`.
