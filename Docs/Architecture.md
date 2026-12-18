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

Für das Swift-Monorepo planen wir drei eigenständige native Anwendungen. Jede soll
sich separat starten, bedienen und über ihren eigenen IPC-Server steuern lassen.
HyprTerm und [HyprBrowser](HyprBrowser.md) sind die Arbeitstitel für Terminal und Browser.
Sie behalten ihre Fenster und Sitzungen, wenn nur der Window Manager neu startet.

## Zuständigkeiten

| Prozess | Eigener Zustand | Schnittstelle zu macOS |
| --- | --- | --- |
| HyprMac | Workspaces, Fensterzuordnungen, Layouts, gewünschter Fokus | AppKit, Accessibility, Monitor- und Eingabeereignisse |
| HyprTerm | Terminalsitzungen, Prozesse, Ein- und Ausgabe | Eigene AppKit-Fenster mit eingebettetem Ghostty |
| HyprBrowser | Profile, benannte Fenster, Tabs und Navigation | Eigene AppKit-Fenster, zuerst WebKit |

Terminal und Browser verwenden eigenständige native Fenster. Die normalen
macOS-Rahmen reichen für den Einstieg. HyprMac kann auch fremde Anwendungen
verwalten. Welche Effekte dabei möglich sind, hängt von der jeweiligen
[Fensterintegration](Animations.md) ab.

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

Als Umsetzung schlagen wir einen Swift-Actor für den Desktopzustand vor.
Eine einzelne Zustandsänderung enthält kein `await`. Externe Arbeit läuft
getrennt und liefert ihr Ergebnis zurück. Ein globaler Event-Bus ist dafür
nicht erforderlich.

Gemeinsame Swift-Packages entstehen bei konkretem Bedarf. Naheliegende Grenzen
sind `HyprCore` für die Desktoplogik, `HyprIPC` für die Kommunikation und
`HyprAnimation` für Zeit und Interpolation. Die Apps teilen sich Code, ihre
laufenden Zustände bleiben getrennt.

## Reihenfolge

Die erste Ausbaustufe umfasst Dwindle und Master, eigene virtuelle Workspaces,
Persistenz, Floating Windows, Regeln, Gaps, Keybindings, optionalen Mausfokus
und Lua mit Live Reload. CLI und MCP gehören von Anfang an zur API.
Scrolling-Layout und Plugin-System folgen später. Vor der Festlegung des
Animationsverfahrens stehen [Messungen auf echter Hardware](Animations.md) an.
