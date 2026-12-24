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

## Testgetriebene Entwicklung

**TDD ist für Features und Fehlerkorrekturen verbindlich.** Nutze Swift Testing
und prüfe beobachtbares Verhalten über öffentliche Schnittstellen.

1. Schreibe einen Test für genau ein Verhalten. Führe ihn aus und prüfe,
   dass er aus dem erwarteten Grund fehlschlägt.
2. Implementiere die einfachste Lösung, die den Test bestehen lässt.
3. Vereinfache den Code bei grünen Tests. Wiederhole den Ablauf für das
   nächste Verhalten.

Die Ausnahme gilt nur für experimentelle Prototypen, solange sie unbekanntes
Verhalten von macOS-APIs untersuchen. Halte die Beobachtungen fest. Für die
Übernahme des Verhaltens in den Produktivcode gilt wieder TDD.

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
  besitzt den Zustand, die Bühne zeichnet ihn nur. TDD, kleine Dateien und
  englische Kommentare gelten auch hier.
- `bash scripts/check-avatar-stage.sh` testet und bündelt die Bühne und rendert
  ein Bild ohne Fenster. Führe das Skript bei Änderungen in `AvatarStage/` aus.

## Rust in Keepr

- HyprKeepr liegt als eigenständiges Cargo-Paket in `Keepr/`. Der Swift-Build
  und der Cargo-Build dürfen nicht voneinander abhängen.
- TDD, kleine Dateien und englische Kommentare gelten auch hier. Führe in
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
