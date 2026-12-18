# Bedienung von HyprBrowser

[Schnellstart](BrowserGettingStarted.md) · [Architektur und Etappen](HyprBrowser.md) · [Lua und Live Reload](Control.md#lua-und-live-reload)

Die [Beispielkonfiguration](../Examples/browser.lua) und die
[Command API](Control.md#browserbefehle) verwenden dieselben Aktionen wie
die Oberfläche. Smart Folders und automatisches Entladen sind geplant.

[T3 Code öffnen](BrowserGettingStarted.md#t3-code-öffnen) beschreibt die
lokale Web-App und die native Ansicht. Webadressen aus einem T3-Tab öffnen einen eigenen Web-Tab.
T3-Pins teilen ihre Sichtbarkeit mit anderen Profilen nur im Bereich
`window`. Dort ist der Inhalt bis zum ausdrücklichen Profilwechsel geschützt.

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

`browser.tab.close` schließt mit dem letzten normalen Tab auch das Fenster,
wenn darin keine Pins mehr sichtbar sind. Bei einem benannten Fenster
entfernt die Aktion nur diesen Tab aus der Sitzung. `browser.window.close`
behält bei benannten Fenstern alle Tabs und Pins. Vor dem Verlust von
Pins oder Tabs anderer Profile in einem unbenannten Fenster gilt für
beide Aktionen die [Rückfrage](Control.md#schließen-mit-bestätigung).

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
- `restore = false` entfernt beim erneuten Öffnen alle Tabs und Pins dieses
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

Die Suche filtert Titel, Adressen, Pin-Namen und Startadressen der sichtbaren
Tabs in diesem Fenster. Sie findet auch entladene Pins, ohne die Seiten zu
laden. Normale Tabs und lokale Pins anderer Profile bleiben verborgen.
Ein neuer Tab, eine andere Ansicht oder ein Profilwechsel setzt den Filter
zurück. Dasselbe gilt, wenn der Filter den neu ausgewählten Tab verdecken
würde. `browser.tab.search` verwendet dieselbe Suche und lässt die Auswahl
und den Suchtext im Fenster unverändert.

Die [schwebende Adressleiste](BrowserGettingStarted.md#schwebende-adressleiste)
nutzt denselben lokalen Filter für bis zu sechs Tabs und ergänzt bis zu sechs
T3-Treffer des aktiven Profils aus dem laufenden lokalen Desktop. Mit `@t3`
erscheinen ausschließlich Threads. Fehlt die passende MCP-Freigabe,
zeigt die Leiste den geprüften lokalen Endpunkt oder einen Hinweis zum
Starten von T3 Code. Nur ein Klick startet die Anmeldung. Auch neben
Tabtreffern fragt der Browser keine entfernte T3-Verbindung ab.
Solche Anfragen und defekte Threadlinks gehen nie an die Suchmaschine.
Ein Wechsel des gewählten Tabs oder Profils verwirft den Entwurf. Die Suchmaschine
wird beim Bestätigen aus der aktuellen Browserkonfiguration gelesen. Die Auswahl
eines Threads navigiert nie im Pin und öffnet keine Seite im Profil eines
fremden Pins.

Beide Adressfelder öffnen bestätigte Threadlinks in der lokalen Web-App.
Bestätigst du die unveränderte Adresse des sichtbaren lokalen Threads
mit **Return**, bleibt die aktuelle Ansicht samt geöffneten Seitenleisten
erhalten. Für eine neue Navigation verwende den reinen Threadlink ohne
Parameter oder Fragment.
In der schwebenden Leiste kannst du bei einem v2-Link auch ausdrücklich
einen nativen Tab oder ein eigenes T3-Fenster wählen. Normale Webseiten,
lokale Entwicklungsserver und die Navigation innerhalb von WebKit
behalten ihr gewohntes Verhalten.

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

## Angeheftete Tabs

Öffne eine Webseite und klicke links im Adressfeld auf den Globus.
Bei vertikalen und horizontalen Tabs kannst du auch das Kontextmenü
eines Tabs öffnen. Bei **Nur Inhalt** bewege den Zeiger zuerst an den
linken Fensterrand. In der **Kompakten Leiste** wählst du Tabs über die
Tab-Anzahl und bearbeitest auch inaktive Pins unter **Pins verwalten**.

| Aktion | Sichtbarkeit |
| --- | --- |
| **In diesem Profil anheften** (`workspace`) | Nur in diesem Fenster und seinem gewählten Browserprofil |
| **Im ganzen Fenster anheften** (`window`) | In allen Profilen dieses Fensters. Beim Pin steht das Herkunftsprofil. |
| **Pin loslösen** | Als normaler Tab im Herkunftsprofil desselben Fensters |

Ein Browserprofil ist unabhängig vom Workspace des Window Managers. Auch
zwei Fenster mit demselben Profil haben eigene Pins. Wähle im Menü des
Pins den anderen Bereich, um die Sichtbarkeit zu wechseln. Die Tab-ID
und der WebKit-Speicher bleiben erhalten. Beschränkst du einen Pin aus
„Arbeit“ in „Privat“ auf „Arbeit“ oder löst ihn dort los, verschwindet er
aus „Privat“. Dort kehrt die vorherige lokale Auswahl zurück, sofern es
sie noch gibt.

Die Tab-Liste beginnt mit fensterweiten Pins, danach folgen die Pins des
aktiven Profils und die normalen Tabs. Jeder Tab erscheint genau einmal.
`browser.tab.next` und `browser.tab.previous` verwenden diese Reihenfolge.
Jedes Profil merkt sich pro Fenster seine Auswahl, auch bei einem Pin aus
einem anderen Profil.

### Startadresse und Entladen

Beim ersten Anheften übernimmt der Pin die aktuelle HTTP- oder HTTPS-Adresse.
Während eines Seitenwechsels musst du warten, bis der Browser die neue
Hauptseite bestätigt hat. Das gilt auch bei Weiterleitungen. Hat ein
wiederhergestellter Tab noch keine WebView, kannst du seine gespeicherte
Adresse direkt anheften, ohne die Seite zu laden.

Wähle **Pin bearbeiten …**, um die Startadresse, einen Namen und ein Icon
(ein Zeichen oder Emoji) einzutragen. Ohne Namen verwendet der Pin den
Seitentitel oder Hostnamen. Für den Wechsel auf eine andere Website musst
du den Pin zuerst entladen. Wähle beim Anheften möglichst eine dauerhafte
Adresse ohne vertrauliche Anmeldeparameter.

**Pin entladen**, das Schließsymbol und `browser.tab.close` (mit der
[Lua-Vorlage](../Examples/browser.lua) **⌘W**) geben die WebView frei.
Ungespeicherte Formulare und der Seitenverlauf können dabei verloren gehen.
Das ungefüllte Pin-Symbol bleibt in der Liste, auch beim letzten Pin.
Erst die nächste Auswahl lädt die Startadresse im ursprünglichen Profil.
Die [Befehle für Pins](Control.md#pins-über-cli-und-mcp) funktionieren
auch mit der UUID eines entladenen Pins.

### Links und Anmeldung

**Beispiel mit zwei Profilen.** Du bist in „Privat“ und wählst einen
fensterweiten Pin aus „Arbeit“. Das Fenster bleibt in „Privat“. Die Seite
verwendet weiterhin die Anmeldung aus „Arbeit“. Klickst du im Pin auf
einen externen Link, wechselt dasselbe Fenster sichtbar zu „Arbeit“ und
öffnet dort einen normalen Tab. Das gilt auch für ein externes Ziel im
aktuellen Tab über **⌘L**. Öffnest du über **⌘T** ausdrücklich einen
neuen Tab, entsteht er im aktiven Profil.

Im Pin kannst du auf demselben Host mit demselben Protokoll und Port
navigieren. Der Wechsel von HTTP auf Port 80 zu HTTPS auf Port 443 ist
erlaubt. Subdomains, der Rückweg zu HTTP und andere Portwechsel liegen
außerhalb des Pins. Aktivierst du einen GET-Link per Klick oder mit der
Eingabetaste, öffnet HyprBrowser ein solches Ziel in einem normalen Tab
im Herkunftsprofil. Das gilt auch für Links mit `target="_blank"`.
Die Aktivierung gilt einmalig für das genaue Linkziel. Ändert ein Skript
das Ziel, bricht es den Klick ab oder kann HyprBrowser die Aktivierung
nicht bestätigen, öffnet sich kein neuer Tab.

Automatische Umleitungen über diese Grenze, externe Formularsendungen
und skriptgesteuerte Klicks oder Pop-ups öffnen keinen externen Tab
und wechseln das Profil nicht. HyprBrowser spielt keine POST-Daten
nach und übergibt die abgelehnte Adresse keinem anderen
Profil. Die Grenze gilt für die Hauptseite. Eingebettete Frames dürfen
weiterhin Ressourcen anderer Hosts laden.

Auch für Single Sign-on (SSO) gibt es keine pauschale Ausnahme.
Bei einer gesperrten Hauptnavigation erscheint ein Hinweis. Wähle dort
oder im Pin-Menü **Startseite im normalen Tab öffnen**. HyprBrowser
öffnet die gespeicherte Startadresse im Herkunftsprofil. Melde dich
bei Bedarf dort an, wähle den Pin wieder aus und lade ihn neu. Verlangt
die Website bei jedem Aufruf eine externe Umleitung, nutze den normalen Tab.

Die bisherige Seite kann nach der Ablehnung weiterhin Titel und Adresse
innerhalb ihrer Website aktualisieren. **Neu laden** verwendet im
gesperrten Pin die Startadresse. Nach dem Loslösen lädt der normale Tab
wieder die aktuelle Seite. Für nicht unterstützte Ziele wie `mailto:`,
`tel:` oder `blob:` erscheint kein Anmeldehinweis.

## Geplante Smart Folders

Smart Folders sollen gespeicherte Filter sein, etwa über Host, Pfad, Wiedergabe oder
letzte Nutzung. Sie können einen Workspace oder ein Fenster durchsuchen.
Treffer verweisen auf die ursprünglichen IDs. Ein Tab kann in mehreren
Ergebnissen auftauchen. Die Suche lädt keine schlafenden Webseiten.

## Speicher und Wiederaufnahme

Beim Start werden zuerst nur die für offene Fenster ausgewählten Seiten
geladen. Geladene Seiten bleiben im Hintergrund erhalten, bis der
Tab oder das Fenster geschlossen wird. Für das automatische Entladen planen
wir 30 Minuten Inaktivität bei normalen Tabs und zwei Stunden bei Pins. Speicherdruck bevorzugt lange ungenutzte
Tabs. `keep_alive` wirkt ab dem ersten Laden. Audio, Konferenzen, laufende
Downloads und erkannte ungespeicherte Änderungen brauchen Schutz. Die
Erkennung und ihre Grenzen sind vor automatischem Entladen zu erproben.

Die Tab-ID bleibt beim Entladen erhalten. Beim erneuten Öffnen verwendet der
Tab den ursprünglichen Datenspeicher. Ein Plugin-System, vollwertige
Browsererweiterungen und eine Übertragung laufender Sitzungen zwischen
Engines sind keine Voraussetzung für die erste WebKit-Version.
