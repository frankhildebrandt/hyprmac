<img src="assets/icon.svg" width="64" height="64" alt="">

# HyprMac

HyprMac ist ein geplanter nativer Tiling Window Manager für macOS, inspiriert von
Hyprland. Im Mittelpunkt stehen dynamische Layouts, flüssige Animationen und
eine vollständige Steuerung über Tastatur, CLI und MCP. SIP bleibt aktiviert.

**HyprMac ist in der Entwurfsphase.** Der [Animationsprototyp](Experiments/WindowAnimation/README.md)
ist ein ausführbares Swift-Paket. Standardmäßig bewegt er eigene Testfenster.
Der optionale Live-Test steuert drei ausgewählte App-Fenster über Accessibility.

## Architektur

| Dokument | Leitfrage |
| --- | --- |
| [Systemaufbau](Docs/Architecture.md) | Welche Anwendung besitzt welchen Zustand? |
| [Workspaces und Layouts](Docs/Workspaces.md) | Was bleibt beim Wechsel von Dwindle zu Master erhalten? |
| [Fenstersynchronisation](Docs/Synchronization.md) | Wie reagiert HyprMac auf Eigenheiten fremder Apps und manuelle Eingriffe? |
| [Persistenz](Docs/Persistence.md) | Was passiert nach einem Absturz, einem Neustart oder einem Monitorwechsel? |
| [Command API, IPC und Lua](Docs/Control.md) | Wie steuern Benutzer, Skripte und Agenten dieselben Funktionen? |
| [Animationen unter macOS](Docs/Animations.md) | Was können wir direkt steuern und was müssen wir messen? |

Die Dokumente unterscheiden vereinbarte Ziele von technischen Vorschlägen
und offenen Fragen. Befehlsnamen und Datenformate sind Entwürfe.
