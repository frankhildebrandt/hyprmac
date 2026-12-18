# Bedienung von HyprBrowser

[Schnellstart](BrowserGettingStarted.md) · [Architektur und Etappen](HyprBrowser.md) · [Lua und Live Reload](Control.md#lua-und-live-reload)

Die [Beispielkonfiguration](../Examples/browser.lua) und die
[Command API](Control.md#browserbefehle) beschreiben HyprBrowser 0.1.
Die Abschnitte zu Pins, Smart Folders und automatischem Entladen beschreiben spätere Etappen.

## Benannte Fenster

```lua
workspace("work")
window("Development", {
    workspace = "work", mode = "vertical", restore = true, autostart = true
})
bind({global = "cmd+ctrl+alt+1"}, "browser.window.activate", "Development")
bind("cmd+l", "browser.location.show", "current", "current")
bind("cmd+t", "browser.location.show", "current", "new")
bind("cmd+w", "browser.tab.close", "current", "current")
```

| Aktion | Bedeutung |
| --- | --- |
| `browser.window.activate` | Fenster wiederverwenden, falls nötig öffnen oder aus der Minimierung holen und fokussieren |
| `browser.window.toggle` | Sichtbarkeit des Fensters umschalten, Sitzung behalten |
| `browser.window.mode` | Fensteransicht auswählen oder mit `configured` zur Lua-Vorgabe zurückkehren |
| `browser.window.summon` | Geplant, soll ein Fenster zum aktuellen HyprMac-Workspace holen |
| `browser.window.close` | Fenster schließen und benannte Sitzung erhalten |

CLI, MCP und Lua verwenden denselben Befehl, beispielsweise
`hyprmacctl browser window activate Development`,
`browser_window_activate` und `browser.window.activate`. Skripte können auch
eine stabile ID angeben. Ein entsprechendes globales HyprMac-Binding kann bei
einer Aktivierung den installierten Browser starten. Ein Statusabruf startet keine App.
Bei einem nicht erreichbaren Ziel darf eine andere Sitzung keine Aktion erben.

`browser.tab.close` schließt mit dem letzten Tab des aktiven Profils auch
das Fenster. Bei einem benannten Fenster entfernt die Aktion nur diesen
Tab aus der gespeicherten Sitzung. `browser.window.close` erhält in diesem
Fall alle Tabs. Vor einem Verlust von Tabs anderer Profile in einem
unbenannten Fenster gilt für beide Aktionen die [Rückfrage](Control.md#schließen-mit-bestätigung).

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

Die vertikale Seitenleiste (`vertical`) enthält Adresse, Tabs, Suche und
Workspace-Auswahl. `horizontal` setzt Adress- und Tabzeile über die Webseite.
**Kompakte Leiste** (`minimal`) fasst die Tabs in einem Menü zusammen.
**Nur Inhalt** (`content`) zeigt die Webseite
mit einer ausblendbaren Leiste am linken Rand. Eine manuelle Auswahl gilt pro Fenster und
hat bis `configured` Vorrang vor den Lua-Vorgaben.

### Titelleiste beim Kacheln

Wenn HyprMac ein Browserfenster kachelt, nutzt HyprBrowser auch die Fläche
der Titelleiste. Die Ampel verschwindet. Mit dem gepunkteten Griff in
der Navigationsleiste oder Seitenleiste kannst du das Fenster weiterhin
ziehen. Bei **Nur Inhalt** bewege den Zeiger zuerst an den linken Rand.

Ein schwebendes Fenster behält die normale Titelleiste. Beim Pausieren
oder Beenden von HyprMac kehrt sie auch in den übrigen Fenstern zurück.
Das verändert weder die gewählte Ansicht noch das Profil oder die Tabs.
Ältere HyprMac-Versionen ohne Kachelstatus behalten die normale Darstellung.

Im Ansichtsmenü bietet **Fenster benennen …** den bisherigen Namen zur
Bearbeitung an. **Neuer Workspace …** im Profilmenü legt ein zusätzliches
Profil an. Der Wechsel dorthin bleibt eine eigene Aktion.

Die Suche filtert gespeicherte Titel und Adressen im aktiven Profil dieses
Fensters. Beim Anlegen eines Tabs, Wechsel der Darstellung oder Wechsel des
Profils wird sie zurückgesetzt. `browser.tab.search` verwendet dieselbe
Suche, ohne die sichtbare Auswahl oder den Suchtext zu ändern.

Die [schwebende Adressleiste](BrowserGettingStarted.md#schwebende-adressleiste)
nutzt denselben lokalen Filter. Sie zeigt bis zu sechs Treffer und kann
auch eine Adresse oder Websuche öffnen. Ein Wechsel des gewählten Tabs
oder Profils verwirft den Entwurf. Die Suchmaschine wird beim Bestätigen
aus der aktuellen Browserkonfiguration gelesen.

- Eine versteckte Seitenleiste beansprucht keinen Platz. Am Fensterrand
  erscheint sie als Overlay. Die Randzone ist fünf Punkte breit.
  Einblenden beginnt nach 150 ms, Ausblenden nach 300 ms. Die Animation
  dauert 180 ms mit der Bézier-Kurve `(0.25, 0.1, 0.25, 1)`.
- **Seitenleiste anheften** wechselt zu `vertical`, **Seitenleiste ausblenden**
  zu `content`. Für eigene Kürzel in der Browser-Lua verwende dafür
  `browser.window.mode` mit dem Ziel `current` und der jeweiligen Ansicht.

Später soll Lua Position, Abstände, Farben, Transparenz, Radien und Animationen
für einzelne Elemente steuern. Geplant sind Vorgaben je Workspace, Fenster und
Website. Eine adaptive Ansicht soll die Fensterbreite erst nach einer animierten
Größenänderung auswerten. Ein manueller Eingriff darf den Übergang unterbrechen.

## Geplante Pins und Smart Folders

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
geladen. In 0.1 bleiben geladene Seiten im Hintergrund erhalten, bis der
Tab oder das Fenster geschlossen wird. Für das automatische Entladen planen
wir 30 Minuten Inaktivität bei normalen Tabs und zwei Stunden bei Pins. Speicherdruck bevorzugt lange ungenutzte
Tabs. `keep_alive` wirkt ab dem ersten Laden. Audio, Konferenzen, laufende
Downloads und erkannte ungespeicherte Änderungen brauchen Schutz. Die
Erkennung und ihre Grenzen sind vor automatischem Entladen zu erproben.

Die Tab-ID bleibt beim Entladen erhalten. Beim erneuten Öffnen verwendet der
Tab den ursprünglichen Datenspeicher. Ein Plugin-System, vollwertige
Browsererweiterungen und eine Übertragung laufender Sitzungen zwischen
Engines sind keine Voraussetzung für die erste WebKit-Version.
