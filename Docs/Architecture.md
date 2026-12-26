# Systemaufbau

[Übersicht](../README.md) · [Persistenz](Persistence.md) · [Steuerung](Control.md)

Die [Basisversion](GettingStarted.md) enthält die HyprMac-App und
`hyprmacctl` mit MCP-Adapter. Der Desktopkern in `HyprMacKit` verarbeitet
Werttypen ohne AppKit- und AX-Aufrufe. Die Menüleisten-App serialisiert
Zustandsänderungen auf dem MainActor. Fensterabfragen und animierte
Geometrieänderungen laufen in separaten Tasks. Die optionale
[Fenstervorschau](Animations.md#scstream-für-ausgewählte-apps) gehört zur
macOS-Integration. Sie kapselt ScreenCaptureKit und die Core-Animation-Layer.
Der Layoutkern liefert weiterhin nur Zielrahmen.

Das Swift-Monorepo enthält fünf eigenständige Apps. Jede hat einen separaten
Build, einen eigenen IPC-Server und eine eigene Lua-Datei.
[HyprBrowser](BrowserGettingStarted.md) öffnet native Fenster mit WebKit
und speichert seine Sitzungen in SQLite. Ein Neustart von HyprMac lässt
Browserfenster und laufende Terminals offen. Das Rust-Programm
[HyprKeepr](HyprKeepr.md) liegt in einem eigenen Verzeichnis. Es läuft im
Terminal und hat keinen IPC-Server.

[HyprVoice](HyprVoice.md) erfasst das Diktat mit AVFoundation. Standardmäßig
liefert das lokale Speech-Framework die Vorschau. Die Option `openai-live`
nutzt pro Diktat einen WebSocket für Vorschau und Endtext. HyprVoice prüft
das Ziel vor jedem Audiopaket und schließt die Eingabe beim Loslassen ab.
GPT-Transcribe und die beiden Groq-Modelle erhalten die fertige WAV-Datei
erst nach dem Loslassen und einer erneuten Zielprüfung. OpenAI und Groq
verwenden getrennte Einträge im Schlüsselbund und feste API-Adressen.
Das [Wörterbuch](HyprVoice.md#persönliches-wörterbuch) führt persönliche
Einträge und Lua-Regeln beim Start eines Diktats im Profil der Ziel-App
zusammen. Vor dem Versand an einen Cloud-Sprachanbieter beschränkt
HyprVoice die anfangs freigegebenen Schreibweisen auf die weiterhin
erlaubten. Bei ungültigen Dateien entfallen die Hinweise. Der MainActor
prüft das Ziel vor dem Einfügen erneut. `FieldLock` fragt dafür das
ursprüngliche Feld selbst ab, wenn ein anderes Fenster den Fokus hat.
Braucht das Einfügen den Fokus, leiht `FocusLoan` ihn kurz aus.
Der eigene IPC-Server nimmt keine Audiodaten oder Schlüssel an und liefert
keine Transkripte oder Wörterbucheinträge aus. Änderungen am Wörterbuch
erfordern eine lokale Bestätigung. Für die optional gemeinsam genutzten Bedienungshilfen
prüfen beide Apps am separaten Socket `~/.hyprmac/voice/control.sock` die
Audit-Tokens und Codesignaturen der Gegenstelle. Nur HyprMac hält die
AX-Objekte. Eine einmalige Kennung bindet das Einfügen an das erfasste Feld.

Für die [lokale Diagnose](HyprVoice.md#diagnose-bei-fehlendem-text) sammelt
`FieldDiagnostics` die Ergebnisse der ohnehin nötigen Prüfungen. Bei geteilten
Bedienungshilfen liefert HyprMac die Angaben auf Anfrage mit der jeweiligen
Antwort. Unbekannte Diagnosewerte lassen das Ergebnis der Aktion unberührt.
Nur HyprVoice schreibt die letzten 100 Versuche als private JSON-Datei.

Für das [Aktivierungswort](HyprVoice.md#aktivierungswort) reicht `ActivationListener`
den Ton an den lokalen Sprachprozess weiter, der sich beim Treffer beendet. Erst
danach öffnet das Diktat sein eigenes Mikrofon. `PhraseSounds` übersetzt die
Schreibweise in die Laute des Modells. `SpeechPause` ersetzt das Loslassen
der Taste.

Ein [Modus](HyprVoice.md#modi-für-den-fertigen-text) überarbeitet das fertige
Transkript mit Foundation Models, Translation oder ChatGPT. HyprVoice legt die
verfügbaren Modelle beim Start des Diktats fest. Bei jedem Fehler bleibt es
beim gesprochenen Text.

Für den [Text vor dem Cursor](HyprVoice.md#text-vor-dem-cursor) prüft
HyprVoice die Freigabe der Ziel-App gesondert. Nach bestätigtem Start
darf es für dieselbe Kennung einmalig bis zu 500 UTF-16-Einheiten abfragen.
HyprMac prüft den Fokus vor und nach dem Bereichsabruf. Bei älteren
Gegenstellen bleibt der Abruf aus. Der öffentliche Socket gibt keinen
Feldinhalt zurück. Eine Wörterbuchfreigabe gilt nur für die Schreibweise.

[HyprTerm](HyprTerm.md) verwaltet mehrere Fenster in einem Prozess. Jedes
Fenster besitzt eine Sitzung mit eigener PTY und Shell, auch
[im Hintergrund](HyprTerm.md#sitzungen-im-hintergrund). Die Sitzungen enden
mit der App. Ein [eigener Sitzungsdienst](HyprTerm.md#trennen-und-wiederverbinden)
soll sie später weiterlaufen lassen. Die Sitzungsauswahl und die Adressleiste
des Browsers teilen Suchfeld und Trefferzeilen in `HyprWindowing`.
[Anpassungen der Darstellung](HyprTerm.md#darstellung-pro-fenster) hält das
Fenster im Speicher. Nur `terminal.view.save` schreibt sie in die App-Einstellungen.

[HyprAvatar](HyprAvatar.md) trennt Zustand und Darstellung. Swift prüft jeden
Befehl und besitzt die vollständige Szene samt dem letzten Aufruf jeder
Requisite. `HyprAvatarControl` enthält die Befehle, die Szene mit ihren
Grenzwerten und das daraus erzeugte MCP-Schema. `HyprAvatarApp` verwaltet
Konfiguration, Socket und Fenster.

Die Bühne in `AvatarStage/` nutzt [Three.js](https://threejs.org) in WebKit.
Sie erhält nach jeder Änderung den ganzen Zustand und kann deshalb jederzeit
neu geladen werden. Ein eigenes URL-Schema lädt sie aus dem App-Bundle. Sie
hat keinen Zugriff auf Netz oder Dateien, Folien und Fotos bereitet Swift als
Kopien auf. [Add-ons](AvatarAddons.md) liefern Figuren, Räume, Requisiten und
Firmendesigns. `AddonDesk` prüft und kopiert sie, ihre Module laufen unter
denselben Regeln in derselben Seite. Add-ons in `AvatarStage/addons/` gehören zur App: Sie
liegen im Bundle neben der Seite und gehen durch denselben Lader. Ihre IDs in
`AddonManifest.bundled` sind reserviert.

Jedes Bild folgt allein aus Zustand und Uhrzeit. Bei einem harten Schnitt geht
die Bühne die Zeit bis zur Ruhe durch, ohne ein Bild davon zu zeigen. Für einen
[Film](AvatarTalks.md#film) spielt `Director` den Vortrag mit einer Filmuhr
vorab durch. Eine zweite Bühne ohne Fenster zeichnet und komprimiert die
Bilder, `FilmFile` legt sie mit dem Ton in das MP4. Für ein PDF malt dieselbe
Bühne nur die Karten, und `SlideDocument` legt ihre Wörter unsichtbar über
jede Seite.

Aus einer [Aufnahme](HyprAvatar.md#aufnahme-als-figur) macht `TakeDesk` eine gewöhnliche Figur.
`TakeCutter` schreibt ein Video, das oben die Farben und unten die Maske von Vision zeigt. Das
erzeugte Add-on enthält nur dieses Video und den Umriss der Person. Gezeichnet wird sie mit
`src/presenter/` aus der Bühne, deshalb gelten Verbesserungen auch für ältere Aufnahmen.

Die [Live-Kamera](HyprAvatar.md#live-kamera) nutzt dieselbe Darstellung. BetterCam sendet Farben und Maske als H.264
über einen Unix-Socket im gemeinsamen App-Gruppen-Ordner. `LiveCamera` reicht die Bytes unverändert unter
`avatar://stage/live` weiter, `src/movie/feed.mjs` dekodiert sie mit WebCodecs. Die Verbindung ist zugleich der
Bedarf: Solange sie besteht, lässt BetterCam die Kamera an. BetterCam prüft Bundle-ID, Team und Hardened
Runtime des Empfängers, deshalb signiert `scripts/build.sh` HyprAvatar mit `Avatar/HyprAvatar.entitlements`.

Bei [Mach mich nach](HyprAvatar.md#mach-mich-nach) sucht BetterCam selbst nach dem Gesicht und sendet über einen
zweiten Socket je Bild eine Zeile JSON mit fünf Zahlen. Auch sie geht durch `LiveCamera`, unter `avatar://stage/face`.
`src/motion/mirror.mjs` macht daraus die Haltung der Figur. Wie die Mundformen des Mikrofons gehören die Bewegungen
nicht zum Zustand der Bühne, dort steht nur, ob der Modus an ist.

Swift holt auch die optionale [Stimme](AvatarTalks.md#stimme) bei Google Cloud,
der Gemini API oder ElevenLabs. Die Schlüssel liegen im Schlüsselbund.
[Eigene Stimmen](AvatarTalks.md#eigene-stimmen) kommen über den App-Server von Codex, der
selbst angemeldet ist. Beim
[Beobachten eines Projekts](HyprAvatar.md#ein-projekt-beobachten) fragt Swift
über `gh` und `acli` nach. Die Anmeldungen bleiben dort, HyprAvatar liest nur.

## Zuständigkeiten

| Prozess | Eigener Zustand | Schnittstelle zu macOS |
| --- | --- | --- |
| HyprMac | Workspaces, Fensterzuordnungen, Layouts, gewünschter Fokus | AppKit, Accessibility, Monitor- und Eingabeereignisse |
| [HyprVoice](HyprVoice.md) | Diktat, App-Regeln und Übergabe an das aktive Textfeld | AppKit, SwiftUI, Speech, AVFoundation und Accessibility |
| [HyprBrowser](HyprBrowser.md) | Profile, benannte Fenster, Tabs, Pins und Navigation | AppKit, SwiftUI und WebKit |
| [HyprAvatar](HyprAvatar.md) | Szene, Figur, Kamera, Vortrag, Hinweise, Sprache und eigene Lichtstimmungen | AppKit, WebKit mit WebGL, AVFoundation und Speech |
| [HyprTerm](HyprTerm.md#das-erste-native-fenster) | Eine temporäre Sitzung pro Fenster. Tabs und Splits sind geplant. | AppKit, SwiftUI und Ghostty mit Metal |
| [HyprTerm-Sitzungsdienst](HyprTerm.md#trennen-und-wiederverbinden) (geplant) | Prozesse, Terminalzustand, Ein- und Ausgabe | Pseudoterminals (PTYs) |

HyprMac legt die Position des Fensters auf dem Desktop fest.
Das gewählte [Browserprofil](BrowserGettingStarted.md#fenster-und-profile)
bestimmt die Website-Daten und die Tab-Liste innerhalb dieses Fensters.
Die beiden Workspace-Wechsel sind unabhängig voneinander.

## Werkzeugkataloge

Jede App beantwortet `tools/catalog` aus ihren eigenen öffentlichen
`Action`-Definitionen. Beim Build schreibt `HyprToolCatalog` dieselben
Daten vor der Signatur nach `Contents/Resources/HyprTools.json`. Beide
XcodeGen-Projekte führen diesen Schritt aus, auch das separate HyprTerm.
Der Katalog enthält keine Programme oder Socket-Adressen.

Nur der externe Client stellt seine Befehle bei der
[Werkzeugerkennung](Control.md#werkzeugerkennung) neu zusammen. Host, Lua und
IPC-Server behalten ihre eigenen Definitionen und prüfen die Aktionen lokal.
Tests mit `HYPRMAC_TEST_SESSION` verwenden ausschließlich private Test-Sockets.
Ist der Wert keine UUID, beenden sich HyprMac und `hyprmacctl` mit einem Fehler.
Für die Erkennung legen sie Test-Bundles unter
`/private/tmp/hyprmac-<UUID>/Applications` ab. Fehlt dieser Ordner, gilt
für bestehende Tests der im Client enthaltene Befehlssatz.

## Native Schreibtische

AppKit meldet [Space-Wechsel](https://developer.apple.com/documentation/appkit/nsworkspace/activespacedidchangenotification)
und ob die [Monitore eigene Spaces](https://developer.apple.com/documentation/appkit/nsscreen/screenshaveseparatespaces)
verwenden. [SkyLightSpaces](../Sources/HyprMacKit/SkyLightSpaces.swift)
lädt die privaten Funktionen zur Laufzeit. `SLSCopyManagedDisplaySpaces`
liefert die Schreibtische und `SLSCopySpacesForWindows` die Zugehörigkeit
einer Fensternummer. Als Referenzen dienen die [Deklarationen](https://github.com/asmvik/yabai/blob/master/src/misc/extern.h)
und die [Fensterabfragen in yabai](https://github.com/asmvik/yabai/blob/master/src/window.c).

Die Integration liest ausschließlich. Ein Test mit aktivem
[Systemintegritätsschutz (SIP)](GettingStarted.md#systemschutz-und-berechtigungen) auf
macOS 26.6.2 lieferte pro Monitor die aktuelle und die geordnete Liste der
verfügbaren Schreibtische. Ein minimiertes AppKit-Fenster behielt seine
Space-ID. Ein an alle Schreibtische angeheftetes Fenster meldete mehrere IDs.
Diese Beobachtungen sind keine API-Garantie.

[MissionControl](../Sources/HyprMacKit/MissionControl.swift) prüft die
Antworten. Der Layoutkern erhält Monitor- und Schreibtisch-UUID als Werte.
Eine neue Bildschirmkonfiguration verwirft laufende AX-Abfragen der alten
Konfiguration und stoppt die Platzierung auf den betroffenen Monitoren.
Bei unvollständigen Daten wartet HyprMac auf einen neuen Abgleich.

## Weg einer Änderung

1. Ein Shortcut, Lua, die CLI oder MCP fordert einen Workspace-Wechsel an.
   Alle verwenden dieselbe [Command API](Control.md).
2. HyprMac aktualisiert den Desktopzustand in einem serialisierten Schritt.
   Der Layoutkern berechnet die Zielrechtecke für die verfügbare Fläche.
3. Der [Reconciler](Synchronization.md) vergleicht Ziele, Beobachtungen und
   laufende Aufträge. Er liefert nur die erforderlichen Änderungen.
4. Die macOS-Integration führt sie über IPC oder Accessibility aus. Rückmeldungen
   erreichen HyprMac als neue Ereignisse. Eine langsame App darf die Verarbeitung
   weiterer Eingaben nicht blockieren.
5. Die [Persistenz](Persistence.md) sichert den logischen Zustand. Ein
   Zwischenbild der Animation verändert den gespeicherten Layoutbaum nicht.

## Grenzen im Code

Der Layoutkern kennt Fenster-IDs, Geometrien, Regeln und Layoutzustände.
Er lässt sich ohne laufenden WindowServer testen. AppKit, Accessibility,
IPC-Verbindungen und Dateizugriffe bleiben außerhalb dieses Kerns.

Alle fünf Apps verwenden `HyprIPC` für den Transport und `HyprConfig` für
Lua und Tastenkürzel. Bis auf HyprTerm beobachten alle zusätzlich
Dateiänderungen. `HyprBrowserControl` definiert die Browserbefehle
für HyprMac, HyprBrowser und die gemeinsame CLI. `HyprAvatarControl` erfüllt
dieselbe Aufgabe für HyprAvatar. Das
[Sitzungsmodell und die WebKit-Anbindung](HyprBrowser.md#module)
gehören ausschließlich zum Browser.

## Sprache der Apps

Jede App verwendet die in macOS für sie gewählte Sprache, sofern ihre
Lua-Datei keine eigene Sprache vorgibt. Alle fünf teilen
die Sprachwahl und Textsuche in `HyprConfig`. Jede App liefert ihren eigenen
`Localizable.xcstrings` im Xcode-Target mit. Englisch ist Entwicklungs- und
Quellsprache. Jeder Aufruf enthält den englischen Rückfalltext. Pflege alle
fünf Übersetzungen im Katalog auch für Texte aus Swift-Paketen.

CLI, MCP, Befehle, Lua-Schlüssel, Statusdaten und Diagnosen bleiben
sprachunabhängig.
