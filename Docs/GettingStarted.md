# HyprMac ausprobieren

HyprMac 0.1 ist eine lokale Basisversion für Apple Silicon ab macOS 26.
Sie verwendet normale macOS-Rahmen. SIP kann aktiviert bleiben.
Die App benötigt Zugriff auf **Bedienungshilfen**. Bildschirmaufnahme
braucht nur der separate Animationsprototyp.

## Bauen und starten

Vorausgesetzt sind Xcode mit dem macOS-26-SDK oder neuer, Swift 6.2 oder
neuer und XcodeGen. Lua-Konfigurationen benötigen das Homebrew-Paket
`luajit` unter `/opt/homebrew/opt/luajit`. Ohne Konfigurationsdatei
reichen die eingebauten Vorgaben.

```sh
bash scripts/build.sh
open .build/xcode/Build/Products/Release/HyprMac.app
.build/release/hyprmacctl desktop status
```

Der Build erzeugt außerdem `.build/HyprMac-arm64.zip` mit der lokal
signierten App, CLI, Beispielkonfiguration und dieser Anleitung.
HyprMac startet pausiert. Das Pausensymbol in der Menüleiste öffnet
das Menü. Bei fehlender Freigabe über **Bedienungshilfen öffnen** die
gebaute App hinzufügen und zulassen. macOS kann nach einem neuen lokalen
Build erneut eine Freigabe verlangen. Erst **Tiling starten** ordnet die
erkannten Fenster aller Monitore an. Vorhandene Größen und Positionen
können sich dabei ändern. Beim Pausieren oder regulären Beenden holt
HyprMac selbst minimierte Fenster zurück. Die zuletzt gesetzten
Fenstergrößen und Positionen bleiben bestehen.

| Tastenkürzel ohne Konfigurationsdatei | Aktion |
| --- | --- |
| Ctrl + Option + 1 oder 2 | Workspace 1 oder 2 fokussieren |
| Ctrl + Option + D oder M | Dwindle oder Master auswählen |
| Ctrl + Option + N | Nächstes Fenster fokussieren |

Die IDs der ersten Workspaces folgen den Monitoren von links nach rechts.
Ein bereits sichtbarer Workspace bleibt auf seinem Monitor. Ein neuer Name
öffnet einen Workspace auf dem aktiven Monitor. Im Menü sind die ersten vier
Nummern und alle vorhandenen Workspaces erreichbar.

Dwindle und Master passen die Aufteilung an bestätigte Mindestgrößen der
Fenster an. Passen die Master-Spalten selbst dann nicht nebeneinander, steht
das Hauptfenster über dem Stapel, bis wieder genug Platz ist. Mit
`hyprmacctl desktop refresh` lässt sich die Messung neu starten. Abweichungen
zeigt `hyprmacctl desktop status` pro Fenster unter `atTarget` an.

## CLI und MCP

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

## Lua

Die [Beispielkonfiguration](../Examples/config.lua) zeigt alle Optionen.
Die Datei `~/.config/hyprmac/config.lua` ersetzt die eingebauten Bindings.
Beim Speichern liest HyprMac die Datei neu ein. Ungültige Definitionen
lassen den letzten gültigen Stand aktiv. Fehler stehen im Menü und in
`desktop status` unter `configError`. `config reload` lädt manuell neu.

- `option("gap", 8)` setzt innere und äußere Abstände in Punkten von 0 bis 128.
- `layout_ms`, `move_ms` und `resize_ms` wählen 0 bis 2000 ms. 0 deaktiviert die
  jeweilige Animation. `bezier(x1, y1, x2, y2)` erwartet vier Werte von 0 bis 1.
- `focus_mouse` ist standardmäßig aus. Überdeckt eine Systemebene das
  Fenster, prüft HyprMac das Ziel zusätzlich per Accessibility.
  Der Mausfokus aktiviert die Anwendung
  unter dem Zeiger.
- `bind` kombiniert `ctrl`, `alt`, `cmd` und optional `shift` mit physischen
  ANSI-Tasten A bis Z, 0 bis 9 oder `space`. Ein Konflikt mit einer bestehenden
  globalen Belegung kann die Aktivierung verhindern.
- `rule` prüft die Bundle-ID und optional einen Teil des Fenstertitels.
  Die erste passende Regel bestimmt bei der ersten Erfassung Workspace und
  Floating. Ein leerer Workspace-Name verwendet den aktuell sichtbaren.
  Ein Reload überschreibt keine manuell geänderten Fensterzuordnungen.

## Grenzen dieser Version

- Die virtuellen Workspaces verwenden die macOS-Minimierung. Dock-Animationen
  haben eigene Laufzeiten. Ein Fenster, das Minimierung ablehnt, kann sichtbar
  bleiben. Nach einem Absturz sind minimierte Fenster über das Dock erreichbar.
- Die Zuordnung verwendet Display-UUID, Boot-Sitzung, Prozess, Startzeit soweit
  verfügbar und die private Funktion `_AXUIElementGetWindow`. Fenster ohne
  verlässliche Nummer werden übersprungen. Für Vollbildfenster, Dialoge,
  Programme mit unvollständiger AX-Unterstützung und mehrere native Spaces
  ist keine lückenlose Verwaltung zugesichert.
- `~/.hyprmac/state.json` enthält den versionierten Desktopzustand. Beim
  Systemneustart bleiben Layoutpräferenzen erhalten. Fenster werden neu
  zugeordnet. Unlesbare Zustände werden unter einem separaten Namen aufbewahrt.
- Die App animiert echte AX-Fenster direkt. Die Geschwindigkeit hängt von
  der Zielanwendung ab. Bei Fenstern mit eigenen Systemanimationen können
  Größenänderung und Bewegung nacheinander ablaufen. Der [SCStream-Versuch](../Experiments/WindowAnimation/ParkingStream.md)
  und die [adaptive Maske](../Experiments/WindowAnimation/AdaptiveParking.md)
  bleiben Experimente. Spezial-Workspaces, Drag-to-Swap, eigene Lua-Plugins
  und programmierbare Event-Handler sind spätere Ausbaustufen.

## Prüfen

```sh
swift build
swift test
xcrun swift-format lint --strict --recursive Sources Tests App Package.swift
bash scripts/build.sh
python3 scripts/test-app.py
```

Nur der letzte Befehl öffnet Testfenster. Er verwendet ein temporäres
Verzeichnis, einen eigenen App-Prozess und einen separaten Hilfsprozess.
Der Test begrenzt die Fensterverwaltung auf dessen PID und registriert
keine globalen Tastenbelegungen. Der Prozess braucht Bedienungshilfen.
Er prüft Tiling, Workspace-Wechsel, Live Reload, den Neustart bei offenen
Fenstern, Ereignisse, MCP und den Erhalt extern minimierter Fenster.
Für Master verwendet er Fenster mit Mindestbreiten von 35 und 75 Prozent
der Arbeitsfläche und prüft den Wechsel zwischen Stapel und Spalten.
