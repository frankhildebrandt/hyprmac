# HyprMac

## Zielplattform und Architektur

- Entwickle zunächst für **Apple Silicon (arm64) und macOS 26 oder neuer**.
  SIP bleibt vollständig aktiviert. Kapsle private APIs in der macOS-Integration.
- Lies vor Änderungen die relevanten [Architekturdokumente](README.md#architektur).
  Halte den Layoutkern unabhängig von AppKit, Accessibility, IPC und Dateizugriffen.
- HyprMac, HyprTerm, HyprBrowser, HyprVoice und HyprAvatar laufen unabhängig
  voneinander. Jede App hat einen eigenen IPC-Server. Mache jede Benutzeraktion über die gemeinsame
  [Command API](Docs/Control.md) für CLI und MCP zugänglich.
- Definiere sämtliche globalen Tastenkürzel ausschließlich per `bind(...)`
  in Lua. Pflege die Standardbelegung in [Examples/config.lua](Examples/config.lua).
  Ohne aktive Lua-Bindings bleiben alle Tasten frei. In Swift gibt es keine
  Standard- oder Ersatzbelegung.

## Tests

Nutze Swift Testing und prüfe beobachtbares Verhalten über öffentliche
Schnittstellen.

- **Schreibe bei Logik und Fehlerkorrekturen den Test zuerst.** Prüfe, dass er
  aus dem erwarteten Grund fehlschlägt, und implementiere dann die einfachste
  Lösung, die ihn bestehen lässt.
- Bei Optik, Texten, Konfiguration und Prototypen brauchst du keinen Test
  vorab. Prüfe das Ergebnis so, wie es zur Änderung passt, zum Beispiel an einem
  gerenderten Bild. Halte bei Prototypen die Beobachtungen fest.
- Nutzt eine Änderung einen externen Dienst, probiere sie vor dem Merge mit dem
  echten Dienst aus. Frage Frank vorher, wenn der Lauf Geld kostet oder ein
  Konto verändert. Fehlt der Probelauf, schreibe das in den PR.

## Umsetzung und Prüfung

- Verwende idiomatisches Swift 6 mit strikter Concurrency-Prüfung. Halte
  Dateien klein, trenne Verantwortlichkeiten und führe Abstraktionen erst
  bei konkretem Bedarf ein.
- Schreibe Code und Funktionskommentare auf Englisch, Projektdokumentation
  auf Deutsch. Aktualisiere Kommentare und Dokumentation bei Verhaltensänderungen.
- Nutze Swift Package Manager für Pakete und Xcode für native App-Bundles.
  Führe `swift build` und `swift test` im jeweiligen Paketverzeichnis aus.
  Prüfe die Formatierung geänderter Swift-Dateien mit `swift-format lint`.
- Frage Frank vor jedem Test, der Fenster erzeugt oder verändert, und
  warte auf seine ausdrückliche Zustimmung für den benannten Lauf. Das
  gilt auch für isolierte Hilfsfenster. Eine technische Freigabe für
  einen Shell-Befehl ersetzt die Rückfrage nicht.
- Starte Systemtests mit echten Fenstern separat. Ein normales `swift test`
  darf den Desktop des Benutzers nicht verändern.

## JavaScript in AvatarStage

- Die Bühne von HyprAvatar liegt als eigenes npm-Paket in `AvatarStage/`. Swift
  besitzt den Zustand, die Bühne zeichnet ihn nur. Die Testregeln, kleine Dateien und
  englische Kommentare gelten auch hier.
- `bash scripts/check-avatar-stage.sh` testet und bündelt die Bühne und rendert
  ein Bild ohne Fenster. Führe das Skript bei Änderungen in `AvatarStage/` aus.

## Rust in Keepr

- HyprKeepr liegt als eigenständiges Cargo-Paket in `Keepr/`. Der Swift-Build
  und der Cargo-Build dürfen nicht voneinander abhängen.
- Die Testregeln, kleine Dateien und englische Kommentare gelten auch hier. Führe in
  `Keepr/` vor jedem Commit `cargo fmt --check`,
  `cargo clippy --all-targets -- -D warnings` und `cargo test` aus.
- Tests verwenden nur temporäre Git-Repositories und ein Ersatzprogramm für
  `gh`, nie echte Repositories oder das Netz. Gegen echte Repositories darf
  nur der lesende `scan` laufen.

## Git und gemeinsames Review

- Verwende für jedes Feature einen eigenen Branch und erstelle nach Abschluss
  einen eigenen Pull Request zum gemeinsamen Review.
- Halte Commits klein und fachlich zusammenhängend. Nutze Conventional Commits.
  Prüfe vor dem PR Build, Tests, Formatierung und relevante Dokumentation.
- Weise bei PRs und Issues am Ende darauf hin, dass du als Agent im Namen
  von Frank handelst. Bei Kommentaren gehört der Hinweis an den Anfang,
  möglichst in eine Infobox.
