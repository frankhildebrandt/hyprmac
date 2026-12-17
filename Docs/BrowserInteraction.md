# Bedienung von HyprBrowser

[Architektur und Etappen](HyprBrowser.md) · [Lua und Live Reload](Control.md#lua-und-live-reload)

Die [Beispielkonfiguration](../Examples/browser.lua) und die
[Command API](Control.md#browserbefehle) beschreiben die erste Version.
Weitere Ausbaustufen stehen unter Oberfläche, Pins und Speicherverwaltung.

## Benannte Fenster

```lua
workspace("work")
window("Development", {
    workspace = "work", mode = "vertical", restore = true, autostart = true
})
bind({global = "cmd+ctrl+alt+1"}, "browser.window.activate", "Development")
bind("cmd+t", "browser.tab.new", "current")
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

## Konfiguration und Start

`~/.config/hyprbrowser/config.lua` gehört nur dem Browser. Für diese Datei
benötigt er LuaJIT unter `/opt/homebrew/opt/luajit/bin/luajit`. Ohne Datei
gibt es keine registrierten Tasten. Die Browser-Lua verwendet normale
`bind("cmd+t", …)`-Aufrufe für lokale Kürzel und `bind({global = "…"}, …)`
für systemweite Kürzel im laufenden Browser. In der separaten HyprMac-Lua
bleibt `bind("cmd+ctrl+alt+1", "browser.window.activate", "Development")`
global. Nur eine der beiden Apps sollte diese Kombination registrieren.

Die Deklarationen werden zuerst vollständig geprüft. Ein Reload darf Profile
ergänzen und die Darstellung ändern. Er schließt keine Fenster und wendet
keine geänderten Startvorgaben auf offene Tabs an. Eine ungültige Datei oder
ein belegtes Kürzel lässt die letzte funktionierende Konfiguration aktiv.

- Ohne Optionen verwendet ein Fenster `default`, `restore = true` und
  `autostart = false`. Bei einem normalen Start öffnet der Browser konfigurierte
  Autostart-Fenster und übernimmt andere zuvor offene, unkonfigurierte Fenster.
  Falls keines geöffnet ist, erscheint ein leeres Fenster.
- Bei einem gezielten Start aus HyprMac entfallen das zusätzliche leere
  Fenster und das Öffnen der übrigen konfigurierten Autostart-Fenster.
- `restore = false` entfernt beim erneuten Öffnen alle Tab-Sammlungen dieses
  Fensters und verwendet den konfigurierten Workspace. Die Website-Daten und
  die Sammlungen anderer Fenster bleiben erhalten.
- `option("mode", "vertical")` setzt die globale Vorlage. Ein Fenster kann
  sie mit `mode` überschreiben. `option("sidebar_width", 232)` erlaubt
  160 bis 480 Punkte.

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
