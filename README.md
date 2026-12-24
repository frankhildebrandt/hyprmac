# HyprMac

HyprMac ist ein nativer Tiling Window Manager für macOS, inspiriert von
Hyprland. Im Mittelpunkt stehen dynamische Layouts, flüssige Animationen und
eine vollständige Steuerung über Tastatur, CLI und MCP.

Für Apple Silicon ab macOS 26 gibt es fünf eigenständige Apps und ein
Terminalprogramm. Alle sechs lassen sich per Lua konfigurieren.

**[Gemeinsame DMG auf GitHub laden](https://github.com/frankhildebrandt/hyprmac/releases/latest)**

Ziehe HyprMac, HyprBrowser, HyprTerm oder HyprVoice nach **Programme**.
Jede App enthält LuaJIT. In `Extras` findest du `hyprmacctl` und die vier
Lua-Vorlagen. HyprAvatar gibt es vorerst nur als eigenen Build,
HyprKeepr bleibt ein eigener Rust-Build. Die
[Anleitung zur DMG](Docs/Development.md#gemeinsame-dmg-erstellen) erklärt
den lokalen Test, die Signatur und die Notarisierung.

Jede veröffentlichte App [prüft beim Start auf Updates](Docs/GettingStarted.md#updates-mit-sparkle).
Über das App-Menü oder das Symbol in der Menüleiste kannst du selbst suchen
und tägliche Prüfungen einschalten. Du entscheidest über die Installation.

| App | Aufgabe | Lokaler Build |
| --- | --- | --- |
| <img src="assets/icon.png" width="44" height="44" alt=""> **HyprMac** | Fenster anordnen und Workspaces verwalten | [HyprMac bauen](Docs/GettingStarted.md#bauen-und-starten) |
| <img src="assets/browser.png" width="44" height="44" alt=""> **HyprBrowser** | Im WebKit-Browser Profile und Tabs trennen | [HyprBrowser bauen](Docs/BrowserGettingStarted.md#installierte-app-oder-eigener-build) |
| <img src="assets/terminal.png" width="44" height="44" alt=""> **HyprTerm** | Terminals und Werkzeuge im Hintergrund ausführen (Prototyp) | [HyprTerm bauen](Docs/HyprTerm.md#bauen-und-starten) |
| <img src="assets/voice.png" width="44" height="44" alt=""> **HyprVoice** | Text mit Live-Vorschau und Regeln pro App diktieren | [HyprVoice bauen](Docs/HyprVoice.md#bauen-und-starten) |
| <img src="assets/avatar.png" width="44" height="44" alt=""> **HyprAvatar** | Mit einer 3D-Figur auf dem Holodeck vortragen, zeigen und benachrichtigen | [HyprAvatar bauen](Docs/HyprAvatar.md#bauen-und-starten) |
| **HyprKeepr** | Liegen gebliebene Arbeit in lokalen Git-Repositories finden und fertige Worktrees entfernen (Terminalprogramm in Rust) | [HyprKeepr bauen](Docs/HyprKeepr.md#bauen-und-starten) |

[Lua-Konfiguration](Docs/Lua.md)
· [Beispieldatei](Examples/config.lua)
· [Website](https://frankhildebrandt.github.io/hyprmac/)
· [Dokumentation](https://frankhildebrandt.github.io/hyprmac/docs/)
· [Agents](https://frankhildebrandt.github.io/hyprmac/agents/)

## HyprMac starten

Die Menüleisten-App für Apple Silicon ab macOS 26 startet beim ersten Mal
pausiert und merkt sich danach den Tiling-Zustand. Sie bietet
Dwindle und Master, getrennte [Workspaces je Monitor und macOS-Schreibtisch](Docs/Workspaces.md#schreibtische-in-mission-control)
mit [Navigation und Verlauf](Docs/GettingStarted.md#zwischen-workspaces-wechseln)
und [festen Monitorregeln](Docs/GettingStarted.md#workspaces-monitoren-zuordnen),
[Anordnen und Größenänderungen mit Vorschau](Docs/GettingStarted.md#tiling-vorschau),
einen [Kurzbefehl für Schreibtischsymbole](Docs/GettingStarted.md#schreibtischsymbole-freilegen),
[Tastatursteuerung und temporäres Maximieren](Docs/GettingStarted.md#tastatursteuerung),
eine [globale Suche](Docs/GettingStarted.md#globale-suche) für Fenster, Lua-Aktionen, Browser-Tabs und Apps,
Floating, Regeln, Mausfokus und Animationen. CLI und MCP steuern
dieselben Aktionen. Die App benötigt Zugriff auf Bedienungshilfen.
Für einzelne Apps lassen sich [SCStream-Vorschauen](Docs/GettingStarted.md#scstream-pro-app)
per Lua, CLI oder MCP aktivieren. Nur dafür braucht HyprMac die Freigabe zur Bildschirmaufnahme.

```sh
bash scripts/build.sh
open .build/xcode/Build/Products/Release/HyprMac.app
.build/release/hyprmacctl desktop status
```

Der separate [Animationsprototyp](Experiments/WindowAnimation/README.md)
bewegt nur eigene Testfenster. Die Ergebnisse des abgeschlossenen Versuchs mit
drei App-Fenstern stehen im [Live-Test](Experiments/WindowAnimation/LiveTest.md).

## HyprBrowser

Der [eigenständige WebKit-Browser](Docs/BrowserGettingStarted.md) hat pro
Fenster eigene Tabs und teilt Website-Daten nur innerhalb eines Browserprofils.
[Pins](Docs/BrowserInteraction.md#angeheftete-tabs) bleiben wahlweise in
einem Profil oder in allen Profilen desselben Fensters sichtbar.
Vertikale Tabs, horizontale Tabs, eine Minimalleiste und eine ausblendbare
Seitenleiste lassen sich je Fenster wählen. Die [Lua-Vorlage](Examples/browser.lua)
enthält alle Beispielkürzel. Die [Browserbefehle](Docs/Control.md#browserbefehle)
erreichen die App auch bei beendetem HyprMac.

```sh
bash scripts/build.sh HyprBrowser
open .build/xcode/Build/Products/Release/HyprBrowser.app
.build/release/hyprmacctl browser status
```

Der separate Systemtest `python3 scripts/test-browser.py` öffnet zwei sichtbare
Browserfenster mit lokalen Testseiten. Mit `--tiling` prüft er zusätzlich den
[Wechsel der Titelleiste](Docs/BrowserInteraction.md#titelleiste-beim-kacheln)
mit einem isolierten HyprMac-Prozess. Dafür müssen beide Apps gebaut sein
und HyprMac braucht Zugriff auf Bedienungshilfen. Vor jedem Lauf ist Franks Zustimmung
erforderlich. Die normalen Swift-Tests erzeugen keine Fenster.

Der [separate WebKit-Test für Pins](Docs/HyprBrowser.md#separater-webkit-test-für-pins)
öffnet ein sichtbares Hilfsfenster. Auch dafür ist vor jedem einzelnen
Lauf Franks ausdrückliche Zustimmung erforderlich.

## HyprTerm

Der [Terminalprototyp](Docs/HyprTerm.md) rendert mit Ghostty und Metal.
Jedes Fenster hat seine eigene PTY und öffnet die Login-Shell des Kontos.
Die [Sitzungsauswahl](Docs/HyprTerm.md#sitzungen-im-hintergrund) zeigt auch
ausgeblendete Fenster. Die [Lua-Vorlage](Examples/terminal.lua) enthält
lokale Kürzel, benannte Werkzeuge und Beispiele für Shader pro Projekt.

```sh
cd Experiments/HyprTerm/NativeWindow
bash ../GhosttyMetal/prepare.sh
bash build.sh
```

Der [eigene Build](Docs/HyprTerm.md#bauen-und-starten) erzeugt
`.build/xcode/Build/Products/Release/HyprTerm.app` im Verzeichnis
`NativeWindow`. Für die Anbindung an CLI und HyprMac kopierst du die App
nach `/Applications/HyprTerm.app`.

## HyprVoice

Die [Diktier-App](Docs/HyprVoice.md) zeigt den gesprochenen Text beim
Eingabefeld. Mit der [Lua-Vorlage](Examples/voice.lua) hältst du die rechte
Wahltaste und lässt sie zum Einfügen los. Apple erkennt Sprache lokal.
Über **Einstellungen → Modelle** kannst du Whisper und Parakeet für die lokale
Erkennung laden. Unter **Diktat** übersteuerst du Lua bis zum Beenden oder
bis **Zurück zu Lua**. Optional nutzt du eigene lokale Programme oder die
[Audio-APIs von OpenAI und Groq](Docs/HyprVoice.md#modelle-und-datenschutz).
GPT-Live-Transcribe überträgt Audio schon beim Sprechen. GPT-Transcribe
und Groqs Whisper Large V3 und Turbo senden erst beim Loslassen.
Die [Textkorrektur mit ChatGPT](Docs/HyprVoice.md#optionale-textkorrektur-mit-chatgpt)
kannst du für einzelne Apps einschalten.

```sh
bash scripts/build.sh HyprVoice
```

Entpacke `.build/HyprVoice-arm64.zip`. Die [Einrichtung](Docs/HyprVoice.md#bauen-und-starten)
erklärt die Zugriffe auf Mikrofon und Bedienungshilfen. Über
`hyprmacctl voice status` kannst du den Zustand abfragen.

## HyprAvatar

[![Axo zeigt im Holodeck auf ein Liniendiagramm](assets/avatar-stage.jpg)](Docs/HyprAvatar.md)

Die [Bühne](Docs/HyprAvatar.md) stellt eine 3D-Figur ins Holodeck. Axo hält
[Vorträge](Docs/AvatarTalks.md#vorträge) aus PDF, Markdown oder eigenen Folien und blendet
[Hinweise](Docs/HyprAvatar.md#hinweise) aus Skripten und von deinen AI Agents ein. Einen Vortrag kannst du
als [MP4](Docs/AvatarTalks.md#film) oder [PDF](Docs/AvatarTalks.md#folien-als-pdf) speichern. Untertitel gibt es immer, eine hörbare
[Stimme](Docs/AvatarTalks.md#stimme) von Google nur mit eigenem Schlüssel, mit Gemini auch nach
[Regieanweisungen](Docs/AvatarTalks.md#regieanweisungen). Der gesprochene Text geht dann an Google. Weitere Figuren, Räume, Requisiten und Firmendesigns baust du oder dein Agent als
[Add-ons](Docs/AvatarAddons.md). Die [Lua-Vorlage](Examples/avatar.lua) enthält Lichtstimmungen und
Kürzel.

```sh
brew install node xcodegen luajit
bash scripts/build.sh HyprAvatar
open .build/xcode/Build/Products/Release/HyprAvatar.app
.build/release/hyprmacctl avatar deck open "$(cat Examples/avatar-show.json)"
```

Der letzte Befehl startet eine Show von einer Minute.

## HyprKeepr

Das [Terminalprogramm](Docs/HyprKeepr.md) liest alle Git-Repositories unter
`~/Repositories` samt ihren Worktrees. Es meldet Änderungen, nicht gepushte
Commits, Stashes und gemergte Pull Requests. Einen fertig gemergten Worktree
entfernt es erst nach deiner [Bestätigung](Docs/HyprKeepr.md#einen-erledigten-worktree-entfernen).
Eine zweite Seite zeigt [große temporäre Dateien, Debug-Builds und
App-Daten](Docs/HyprKeepr.md#was-viel-platz-belegt), ohne etwas zu löschen.
Die [Lua-Vorlage](Examples/keepr.lua) enthält Ordner, Farben und Tasten.

```sh
cargo run --release --manifest-path Keepr/Cargo.toml
```

## Architektur

| Dokument | Leitfrage |
| --- | --- |
| [Systemaufbau](Docs/Architecture.md) | Welche Anwendung besitzt welchen Zustand? |
| [HyprTerm](Docs/HyprTerm.md) | Was kann der Fensterprototyp und wie sollen Sitzungen später weiterlaufen? |
| [HyprTerm – Shader-Katalog](Docs/HyprTermShaders.md) | Wie stelle ich Animation, Farben und die Zufallsauswahl pro Projekt ein? |
| [HyprAvatar](Docs/HyprAvatar.md) | Wie steuere ich Figur, Licht, Kamera und Hinweise? |
| [Vorträge mit HyprAvatar](Docs/AvatarTalks.md) | Wie zeige ich Folien, lasse die Figur sprechen und speichere einen Film? |
| [Add-ons für HyprAvatar](Docs/AvatarAddons.md) | Wie baut ein Agent Requisiten mit Funktionen, Figuren und Räume? |
| [HyprVoice](Docs/HyprVoice.md) | Wie lege ich Modell, Sprache und Begriffe pro App fest? |
| [HyprKeepr](Docs/HyprKeepr.md) | Wann gilt ein Branch als gemergt und wann lässt sich ein Worktree entfernen? |
| [HyprBrowser](Docs/HyprBrowser.md) | Wie teilen Fenster Website-Daten und behalten ihre eigenen Tabs? |
| [Browser-Bedienung](Docs/BrowserInteraction.md) | Wie arbeiten benannte Fenster, Pins, Lua und Seitenleiste zusammen? |
| [T3-Code-Client](Docs/T3Client.md) | Wie funktionieren Anmeldung, Verlauf und die Bestätigung von Aufträgen über MCP? |
| [Workspaces und Layouts](Docs/Workspaces.md) | Was bleibt beim Wechsel von Dwindle zu Master erhalten? |
| [Fenstersynchronisation](Docs/Synchronization.md) | Wie reagiert HyprMac auf Eigenheiten fremder Apps und manuelle Eingriffe? |
| [Persistenz](Docs/Persistence.md) | Was passiert nach einem Absturz, einem Neustart oder einem Monitorwechsel? |
| [Command API, IPC und Lua](Docs/Control.md) | Wie steuern Benutzer, Skripte und Agenten dieselben Funktionen? |
| [Animationen unter macOS](Docs/Animations.md) | Was können wir direkt steuern und was müssen wir messen? |
| [Entwicklung](Docs/Development.md) | Wie prüfe ich Änderungen und veröffentliche die gemeinsame DMG? |

Die [Command API](Docs/Control.md) beschreibt die verfügbaren Befehle
aller fünf Apps. `hyprmacctl --help` und `hyprmacctl mcp` bieten die Werkzeuge
der installierten oder laufenden Apps an. Dabei hat die laufende Version Vorrang.
Die Architekturkapitel erläutern auch geplante Erweiterungen.

## Website

Die [Astro-Website](site/README.md) veröffentlicht alle Kapitel auf Deutsch
unter `/hyprmac/` und auf Englisch unter `/hyprmac/en/`. Beim Sprachwechsel
bleibst du im selben Kapitel. Pflege die [deutschen Originale](Docs) und
[englischen Übersetzungen](site/docs/en) unter demselben Dateinamen.
Die Vorschau liest ihre Tastenkürzel aus [Examples/config.lua](Examples/config.lua).
Die [Anleitung für Agents](site/src/agents.json) liefert die CLI- und
MCP-Beispiele für die Website, [agents.json](https://frankhildebrandt.github.io/hyprmac/agents.json)
und [llms.txt](https://frankhildebrandt.github.io/hyprmac/llms.txt).
Swift-Tests prüfen die CLI- und MCP-Beispiele sowie die Lua-Konfigurationen
und die Befehlsreferenz ohne laufende App.

Für die lokale Vorschau mit Node.js 24 im Projektverzeichnis beginnen.

```sh
cd site
npm ci
npm run dev
```

Die Vorschau liegt unter [localhost:4321/hyprmac/](http://localhost:4321/hyprmac/).
Für die Tests im Verzeichnis `site` einmal die Chromium Headless Shell installieren
und anschließend den statischen Build prüfen.

```sh
npx playwright install --only-shell chromium
npm run format:check
npm run check
npm run build
npm run test:static
npm test
```

GitHub baut und testet bei Pull Requests und Änderungen an `main` nur, was sich
geändert hat. Jeder Teil hat einen eigenen Workflow, `paths` nennt die Dateien, die er liest:

| Workflow | Läuft bei Änderungen an |
| --- | --- |
| [pages.yml](.github/workflows/pages.yml) | Website, Dokumentation, Bildern und Beispielen |
| [swift.yml](.github/workflows/swift.yml) | Swift-Paket, Xcode-Projekten, Skripten, Beispielen, App-Texten und Kapiteln mit geprüften Befehlen |
| [avatar-stage.yml](.github/workflows/avatar-stage.yml) | Bühne von HyprAvatar |
| [hyprterm.yml](.github/workflows/hyprterm.yml) | HyprTerm und den gemeinsamen Quellen, die es verlinkt |
| [keepr.yml](.github/workflows/keepr.yml) | HyprKeepr |

Liest ein Test eine neue Datei außerhalb seines Teils, ergänze sie dort unter `paths`.
Das App-Bundle von HyprTerm und die Tests seiner beiden Ghostty-Pakete prüft `hyprterm.yml`
nur nachts und mit `gh workflow run hyprterm.yml --ref <branch>`. Die Bilder, Filme und PDFs
von HyprAvatar prüft kein Workflow. Führe dafür lokal `bash scripts/check-avatar-stage.sh` aus.

Nach erfolgreicher Prüfung der Website auf `main` veröffentlicht GitHub Pages
ausschließlich den Inhalt von `site/dist`.
