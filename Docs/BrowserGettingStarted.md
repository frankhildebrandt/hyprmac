# HyprBrowser 0.1 starten

Das lokale Entwicklungspaket enthält `HyprBrowser.app`, `hyprmacctl` und
`browser.lua`. Vorausgesetzt werden ein Mac mit Apple Silicon und macOS 26
oder neuer. Der Browser läuft eigenständig und benötigt weder HyprMac noch
Zugriff auf Bedienungshilfen oder Bildschirmaufnahme.

## Erste Schritte

Öffne `HyprBrowser.app` aus dem entpackten Ordner. Klicke ins Adressfeld
und gib zum Beispiel `swift.org` ein. Ohne Lua-Datei funktioniert die
Bedienung über die Oberfläche und die Menüleiste. Es sind keine
Tastenkürzel vorgegeben.

Die CLI im selben Ordner kann den laufenden Browser steuern. Die ersten
beiden Befehle öffnen benannte Fenster oder fokussieren sie erneut.

```sh
./hyprmacctl browser window activate Development
./hyprmacctl browser window activate Docs
./hyprmacctl browser window mode Docs horizontal
./hyprmacctl browser tab open Docs https://swift.org/documentation/
./hyprmacctl browser tab search Docs swift 0
./hyprmacctl browser status
```

Der Browser akzeptiert HTTP, HTTPS und `about:blank`. Bei Hostnamen mit
Punkt ergänzt er HTTPS, bei `localhost` und Loopback-Adressen HTTP.
Die Adressleiste sendet Suchbegriffe an keinen externen Suchdienst.

## Fenster und Profile

Ein Workspace ist ein Browserprofil. Jedes Fenster behält pro Profil
seine eigene Tab-Liste. Öffnest du in zwei Fenstern dasselbe Profil,
teilen sich diese Fenster den WebKit-Speicher, etwa die Anmeldung auf
einer Website. Andere Profile verwenden eigene Website-Daten.

```sh
./hyprmacctl browser workspace create research
./hyprmacctl browser workspace switch Docs research
./hyprmacctl browser tab list Docs 0
./hyprmacctl browser workspace switch Docs default
```

Im Ansichtsmenü neben der Navigation kannst du **Fenster benennen …**
wählen. Im Profilmenü legt **Neuer Workspace …** ein Profil an. Wähle es
anschließend aus, wenn du in diesem Fenster dorthin wechseln möchtest.

Benannte Fenster behalten ihre Sammlung auch beim Schließen. Beim
Schließen eines unbenannten Fensters wird seine Sammlung entfernt.
Mit `browser window rename <Fenster-ID> <Name>` gibst du ihm vorher
einen Namen. Die IDs stehen in `browser status`. Beim Beenden der App
bleiben die noch offenen Sitzungen gespeichert.

Wähle im Menü **Ansicht** vertikale oder horizontale Tabs, die
Minimalleiste oder die Inhaltsansicht. In der Inhaltsansicht öffnet
sich die Seitenleiste am linken Fensterrand. Eine manuelle Auswahl
gilt für dieses Fenster bis **Lua-Vorgabe übernehmen**.

## Freiwillige Lua-Konfiguration

Für Lua benötigt der Browser LuaJIT unter
`/opt/homebrew/opt/luajit/bin/luajit`. Nach der Installation mit
`brew install luajit` lässt sich die mitgelieferte Vorlage übernehmen.
`cp -n` lässt eine vorhandene Konfiguration unverändert.

```sh
mkdir -p ~/.config/hyprbrowser
cp -n browser.lua ~/.config/hyprbrowser/config.lua
./hyprmacctl browser config reload
```

Die Vorlage legt `work` und `private` an. Beide speichern Website-Daten
dauerhaft. Der Name `private` bezeichnet hier keinen Inkognito-Modus.
Nach dem Speichern liest HyprBrowser Änderungen automatisch ein.
Ein Fehler erscheint in `browser status` unter `configError`. Die letzte
gültige Konfiguration bleibt aktiv. Autostart und Wiederherstellung
greifen erst beim jeweiligen Öffnen.

In der Vorlage aktivieren ⌘⌃⌥1 und ⌘⌃⌥2 die Fenster `Development` und
`Docs`, solange der Browser läuft. Vergib jedes globale Kürzel nur in
einer App. Für einen Start über HyprMac kann die entsprechende Bindung in
dessen Lua-Datei stehen. Innerhalb des Browsers belegen die Beispiele
unter anderem ⌘L für die Adresse, ⌘T für einen neuen Tab und ⌘W zum
Schließen des Tabs. Ohne die jeweiligen `bind`-Zeilen bleiben die Kürzel frei.

## CLI, MCP und gespeicherte Daten

`./hyprmacctl --help` listet die Befehle. Für einen MCP-Client verwende
den absoluten Pfad dieser `hyprmacctl` als Programm und `mcp` als
einziges Argument. Die Verbindung läuft über die Standardein- und
-ausgabe. Das Tool `browser_window_activate` nimmt beispielsweise
`{"window":"Docs"}` entgegen. Statusabfragen starten keine Anwendung.

Die Sitzungen einschließlich Titel und URLs liegen in
`~/.hyprbrowser/session.sqlite3`. WebKit verwaltet Cookies und weitere
Website-Daten getrennt davon. Tab-Listen und Suche können sensible URLs
ausgeben. Verbinde nur vertrauenswürdige MCP-Clients. Das Beenden des
Browsers schließt den lokalen Socket `~/.hyprbrowser/control.sock`.

## Umfang der ersten Version

Beim Wiederherstellen lädt HyprBrowser nur die ausgewählten Webseiten.
Einmal geladene Seiten können bis zum Schließen des Tabs oder Fensters
Speicher belegen. Formularinhalte und der vollständige Verlauf werden
beim Neustart nicht wiederhergestellt. Pins, Smart Folders, UserScripts,
UserStyles und automatisches Entladen gehören zu den nächsten Etappen.
Das Paket ist ein lokaler Entwicklungsbuild für die Erprobung.
