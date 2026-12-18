# Bedienung von HyprBrowser

[Architektur und Etappen](HyprBrowser.md) · [Lua und Live Reload](Control.md#lua-und-live-reload)

Dieses Zielbild hält die Entscheidungen für HyprBrowser fest. Die Beispiele
beschreiben die geplante API. Erst die jeweilige Implementierung schaltet sie frei.

## Benannte Fenster

```lua
workspace("work")
window("Development", {
    workspace = "work", mode = "vertical", restore = true, autostart = true
})
bind("cmd+ctrl+alt+1", "browser.window.activate", "Development")
```

| Aktion | Bedeutung |
| --- | --- |
| `browser.window.activate` | Fenster wiederverwenden, falls nötig öffnen oder aus der Minimierung holen und fokussieren |
| `browser.window.toggle` | Sichtbarkeit des Fensters umschalten, Sitzung behalten |
| `browser.window.summon` | Fenster zum aktuellen HyprMac-Workspace holen |
| `browser.window.close` | Fenster schließen und benannte Sitzung erhalten |

CLI, MCP und Lua verwenden denselben Befehl, beispielsweise
`hyprmacctl browser window activate Development`,
`browser_window_activate` und `browser.window.activate`. Skripte können auch
eine stabile ID angeben. HyprMac soll den bei Bedarf beendeten Browser bei
einer ausdrücklichen Aktivierung starten. Ein Statusabruf startet keine App.
Bei einem nicht erreichbaren Ziel darf eine andere Sitzung keine Aktion erben.

Für jede globale Taste gibt es einen Besitzer. Wer HyprMac zum Starten nutzt,
definiert die Kombination dort. Im eigenständigen Betrieb kann HyprBrowser
die Kombination über seine eigene Lua-Datei registrieren. Ohne aktive
`bind(...)`-Deklaration bleibt sie frei. Der Live Reload prüft alle
Deklarationen gemeinsam und behält bei einem Fehler die letzte gültige Fassung.
Ein Layoutwechsel in HyprMac verändert keine Browser-Workspace-Auswahl.

## Oberfläche

Der Standard orientiert sich an einer kompakten vertikalen Seitenleiste mit
Adresse, Pins, Tabs, Suche und Workspace-Auswahl. Horizontale Tabs, eine
einzeilige Minimalansicht und die reine Inhaltsansicht sind weitere Vorlagen.
Lua steuert Position, Sichtbarkeit, Größe, Abstände, Farben, Transparenz,
Radien und Animationen einzelner Elemente. Globale Vorgaben können Workspace,
Fenster und gezielte Website-Regeln verfeinern.

- Eine versteckte Seitenleiste beansprucht keinen Platz. Am Fensterrand
  erscheint sie als Overlay. Als Startwerte sind fünf Punkte, 150 ms bis
  zum Einblenden, 300 ms bis zum Ausblenden und 180 ms Animation mit
  Bézier-Kurve `(0.25, 0.1, 0.25, 1)` vorgesehen.
- Per Tastenkürzel kann die Leiste ein- und ausgeblendet oder angeheftet
  werden. Angeheftet reserviert sie Platz innerhalb des Fensters. Die Wahl
  bleibt pro Fenster erhalten und hat Vorrang vor automatischen Breitenregeln.
- Bei einer animierten Größenänderung wird die adaptive Ansicht erst nach
  dem Übergang neu gewählt. Ein manueller Eingriff darf ihn unterbrechen.

## Pins und Smart Folders

Normale Tabs und lokal angeheftete Tabs gehören zur Sammlung des Fensters
im jeweiligen Workspace. Ein übergreifender Pin bleibt in allen Sammlungen
desselben Fensters sichtbar. Herkunft und Website-Daten ändern sich dabei
nicht. Eine Markierung macht den ursprünglichen Workspace erkennbar.

Ein Pin besitzt eine Startadresse und optional einen eigenen Namen und ein
Icon. Standardmäßig bleibt Navigation auf der vorgesehenen Domain im Pin.
Externe Links öffnen einen neuen Tab. Zusätzliche Domains lassen sich
zulassen. Alternativen sind freie Navigation und eine festgehaltene
Startadresse. Vor der Freigabe müssen wir Anmeldeumleitungen, Pop-ups,
Formulare und ungespeicherte Eingaben prüfen.

Der Schließbefehl für einen Pin soll die Startadresse für die nächste Nutzung
vormerken und die WebView freigeben. Loslösen macht ihn zum normalen Tab.
Ein Schließkürzel wie `cmd+w` wird über Lua festgelegt.

Smart Folders sind gespeicherte Filter, etwa über Host, Pfad, Wiedergabe oder
letzte Nutzung. Sie können einen Workspace oder ein Fenster durchsuchen.
Treffer verweisen auf die ursprünglichen IDs. Ein Tab kann in mehreren
Ergebnissen auftauchen. Die Suche lädt keine schlafenden Webseiten.

## Speicher und Wiederaufnahme

Beim Start werden zuerst nur die für offene Fenster ausgewählten Seiten
geladen. Normale Tabs kommen nach 30 Minuten, Pins nach zwei Stunden
Inaktivität für das Entladen infrage. Speicherdruck bevorzugt lange ungenutzte
Tabs. `keep_alive` wirkt ab dem ersten Laden. Audio, Konferenzen, laufende
Downloads und erkannte ungespeicherte Änderungen brauchen Schutz. Die
Erkennung und ihre Grenzen sind vor automatischem Entladen zu erproben.

Die Tab-ID bleibt beim Entladen erhalten. Beim erneuten Öffnen verwendet der
Tab den ursprünglichen Datenspeicher. Ein Plugin-System, vollwertige
Browsererweiterungen und eine Übertragung laufender Sitzungen zwischen
Engines sind keine Voraussetzung für die erste WebKit-Version.
