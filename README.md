<img src="assets/icon.png" width="64" height="64" alt="">

# HyprMac

HyprMac ist ein nativer Tiling Window Manager für macOS, inspiriert von
Hyprland. Im Mittelpunkt stehen dynamische Layouts, flüssige Animationen und
eine vollständige Steuerung über Tastatur, CLI und MCP. SIP bleibt aktiviert.

**[Basis-App starten](Docs/GettingStarted.md)** · [Lua-Beispiel](Examples/config.lua)

Die Menüleisten-App für Apple Silicon ab macOS 26 startet beim ersten Mal
pausiert und merkt sich danach den Tiling-Zustand. Sie bietet
Dwindle und Master, getrennte [Workspaces je Monitor und macOS-Schreibtisch](Docs/Workspaces.md#schreibtische-in-mission-control)
mit [Navigation und Verlauf](Docs/GettingStarted.md#zwischen-workspaces-wechseln)
und [festen Monitorregeln](Docs/GettingStarted.md#workspaces-monitoren-zuordnen),
[Anordnen und Größenänderungen mit Vorschau](Docs/GettingStarted.md#tiling-vorschau),
einen [Kurzbefehl für Schreibtischsymbole](Docs/GettingStarted.md#schreibtischsymbole-freilegen),
[Tastatursteuerung und temporäres Maximieren](Docs/GettingStarted.md#tastatursteuerung),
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
bewegt standardmäßig eigene Testfenster. Der optionale Live-Test steuert
drei ausgewählte App-Fenster über Accessibility.

## HyprBrowser 0.1

Der [eigenständige WebKit-Browser](Docs/BrowserGettingStarted.md) hat pro
Fenster eigene Tabs und teilt Website-Daten nur innerhalb eines Browserprofils.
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
Browserfenster mit lokalen Testseiten. Vor jedem Lauf ist Franks Zustimmung
erforderlich. Die normalen Swift-Tests erzeugen keine Fenster.

## Architektur

| Dokument | Leitfrage |
| --- | --- |
| [Systemaufbau](Docs/Architecture.md) | Welche Anwendung besitzt welchen Zustand? |
| [HyprBrowser](Docs/HyprBrowser.md) | Wie teilen Fenster Website-Daten und behalten ihre eigenen Tabs? |
| [Browser-Bedienung](Docs/BrowserInteraction.md) | Wie arbeiten benannte Fenster, Pins, Lua und Seitenleiste zusammen? |
| [Workspaces und Layouts](Docs/Workspaces.md) | Was bleibt beim Wechsel von Dwindle zu Master erhalten? |
| [Fenstersynchronisation](Docs/Synchronization.md) | Wie reagiert HyprMac auf Eigenheiten fremder Apps und manuelle Eingriffe? |
| [Persistenz](Docs/Persistence.md) | Was passiert nach einem Absturz, einem Neustart oder einem Monitorwechsel? |
| [Command API, IPC und Lua](Docs/Control.md) | Wie steuern Benutzer, Skripte und Agenten dieselben Funktionen? |
| [Animationen unter macOS](Docs/Animations.md) | Was können wir direkt steuern und was müssen wir messen? |

Die Dokumente unterscheiden vereinbarte Ziele von technischen Vorschlägen
und offenen Fragen. Befehlsnamen und Datenformate sind Entwürfe.
