# Entwicklung

[Übersicht](../README.md) · [Erste Schritte](GettingStarted.md) · [Systemaufbau](Architecture.md)

Dieses Kapitel richtet sich an alle, die HyprMac ändern oder veröffentlichen.
Wie du die App baust, steht unter [Eigener Build](GettingStarted.md#eigener-build-von-hyprmac).

## Prüfen

### Ohne Fenster

Build, Swift-Tests und Formatprüfung lassen den Schreibtisch unverändert.

```sh
swift build
swift test
xcrun swift-format lint --strict --recursive Sources Tests App Avatar Browser Voice VoiceEngine Updates Package.swift
bash scripts/build.sh
```

`swift test` prüft HyprVoice mit simulierten Aufnahmen, Programmen und
Netzwerkantworten. Drei weitere Tests erkennen echte Sprache auf dem Mac.
Sie erzeugen ihre Audiodatei ohne Tonwiedergabe.

Der erste prüft mit dem installierten deutschen Apple-Modell die Live-Vorschau
und das Einfügen in ein Testziel, einmal durchgehend und einmal mit einem
simulierten Ausfall mitten im Satz.

```sh
mkdir -p .build/voice-checks
say -v Anna -o .build/voice-checks/Anna.wav --file-format=WAVE --data-format=LEI16@16000 "Heute ist ein schöner Tag. Wir treffen uns um fünf Uhr. Bitte schick mir die Datei."
HYPRVOICE_TEST_AUDIO="$PWD/.build/voice-checks/Anna.wav" swift test --filter appleSpeechRecognizesSyntheticGerman
```

Für die beiden anderen muss **Apple Diktat** auf Deutsch eingerichtet sein.
Der zweite Test gibt für dieselbe Aufnahme abwechselnd „Sabrina Maier“ und
„Sabrina Meyer“ als Hinweis, einmal aus dem Wörterbuch und einmal aus einem
simulierten Eingabefeld. Das Ergebnis kann je nach Version des Sprachmodells
abweichen.

```sh
mkdir -p .build/voice-checks
say -v Anna -o .build/voice-checks/names.wav --file-format=WAVE --data-format=LEI16@16000 "Sabrina Meier und Markus Schmitt arbeiten bei Meier Consulting."
HYPRVOICE_DICTATION_AUDIO="$PWD/.build/voice-checks/names.wav" swift test --filter appleDictationRecognizesSyntheticNames
```

Der dritte Test lässt die Taste direkt nach dem letzten Ton los und prüft
das Wort „testen“. HyprVoice hängt dafür nur bei **Apple Diktat** 250
Millisekunden digitale Stille an. Das Mikrofon bleibt nicht länger offen.

```sh
mkdir -p .build/voice-checks
say -v Anna -o .build/voice-checks/ending.wav --file-format=WAVE --data-format=LEI16@16000 "Wir müssen das Projekt heute noch testen."
HYPRVOICE_DICTATION_END_AUDIO="$PWD/.build/voice-checks/ending.wav" swift test --filter appleDictationFinishesTheLastWordOnRelease
```

### Mit sichtbaren Testfenstern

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

`python3 scripts/test-browser.py` öffnet zwei Browserfenster mit lokalen
Testseiten. Mit `--tiling` prüft er zusätzlich den
[Wechsel der Titelleiste](BrowserInteraction.md#titelleiste-beim-kacheln)
mit einem isolierten HyprMac-Prozess. Dafür müssen beide Apps gebaut sein
und HyprMac braucht Zugriff auf Bedienungshilfen. Für Pins gibt es einen
[eigenen WebKit-Test](HyprBrowser.md#separater-webkit-test-für-pins).

## Gemeinsame DMG erstellen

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
unter [Stabile lokale Signatur](GettingStarted.md#stabile-lokale-signatur). Das Skript liest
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
Runtime und Zeitstempel. HyprVoice erhält dabei die Mikrofonberechtigung aus
`Voice/HyprVoice.entitlements`, und die Prüfung bricht ohne sie ab. Danach signiert er die DMG und sendet nur dieses
Abbild zur [Notarisierung an Apple](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).
Nach der Annahme hängt er das Ticket an, prüft das Abbild und die enthaltenen
Apps mit Gatekeeper und erzeugt die Datei `.sha256` für die fertige DMG in
`.build`. Bei einem Abbruch nach der Einreichung bleiben Abbild und
Einreichungs-ID im protokollierten Pfad beziehungsweise in der Ausgabe
erhalten. `--verify` wiederholt die Prüfung ohne erneuten Upload.

Nach dem Anheften des Tickets signiert das Skript die endgültigen DMG-Bytes
und jeden der vier XML-Feeds mit Sparkle. Jeder Feed enthält die Bundle-ID
und die Buildnummer der zugehörigen App. Die Version von HyprMac steht in
[Version.xcconfig](../Sources/HyprMacKit/Version.xcconfig) und gilt auch für
den MCP-Server in `hyprmacctl`. Erhöhe bei Folgeversionen
`CURRENT_PROJECT_VERSION` für jede aktualisierte App und verwende eine neue
DMG-Version. Veröffentliche DMG, Prüfsumme, `HyprMac.xml`, `HyprBrowser.xml`,
`HyprTerm.xml` und `HyprVoice.xml` gemeinsam als neuesten stabilen GitHub-Release
mit passendem Tag, etwa `v0.2.0`. Halte die Dateinamen und signierten Inhalte
unverändert.
