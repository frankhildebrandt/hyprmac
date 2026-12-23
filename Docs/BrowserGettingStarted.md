# HyprBrowser starten

HyprBrowser ist ein eigenständiger WebKit-Browser für Apple Silicon ab
macOS 26. Jedes Fenster hat seine eigenen Tabs. Über Profile kannst du
zum Beispiel berufliche und private Anmeldungen trennen. Der Browser
läuft auch ohne HyprMac und braucht weder Bedienungshilfen noch Bildschirmaufnahme.

## Installierte App oder eigener Build

Ziehe `HyprBrowser.app` aus der
[gemeinsamen DMG](https://github.com/frankhildebrandt/hyprmac/releases/latest) nach **Programme**.
Die App enthält LuaJIT. `browser.lua` und `hyprmacctl` liegen in `Extras`.
Im App-Menü kannst du [nach Updates suchen und tägliche Prüfungen einschalten](GettingStarted.md#updates-mit-sparkle).
Du kannst HyprBrowser auch separat bauen. [HyprMac](GettingStarted.md),
[HyprTerm](HyprTerm.md), [HyprVoice](HyprVoice.md) und [HyprAvatar](HyprAvatar.md) sind optional und haben eigene Bauanleitungen.

Ist `HyprBrowser.app` schon in **Programme**, öffne sie dort. Liegt
`hyprmacctl` im Suchpfad, kannst du in den folgenden Beispielen das `./`
vor dem Befehl weglassen.

Für einen eigenen Build brauchst du Xcode mit dem macOS-26-SDK, Swift 6.2
oder neuer und XcodeGen. Führe im [Projekt](https://github.com/frankhildebrandt/hyprmac)
folgenden Befehl aus.

```sh
bash scripts/build.sh HyprBrowser
```

Entpacke `.build/HyprBrowser-arm64.zip`. Der Ordner `HyprBrowser` enthält
die App, `hyprmacctl`, `browser.lua` und diese Anleitung. Führe die weiteren
Befehle im Terminal in diesem Ordner aus. Der Build von HyprMac enthält
dieselbe CLI. Im entpackten Ordner verweist diese Anleitung direkt auf
`browser.lua`. Links zu weiteren Kapiteln führen bei einem Build aus dem
Git-Repository zum jeweiligen Commit auf GitHub.

## Erste Schritte

Starte `HyprBrowser.app`. Klicke ins Adressfeld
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
Das feste Adressfeld nimmt URLs entgegen. Für die Kombination aus
Adresse, Tab-Suche und Websuche öffne **Ablage → Adresse oder Suche**.

## Schwebende Adressleiste

Mit der [Lua-Vorlage](#freiwillige-lua-konfiguration) öffnet **⌘L** die
markierte Adresse des aktuellen Tabs. **⌘T** oder das **+** öffnet
dieselbe Leiste mit einem leeren Eingabefeld. Erst wenn du eine Adresse
oder Websuche bestätigst, entsteht bei ⌘T ein neuer Tab. **Escape** oder
ein Klick außerhalb der Leiste verwirft den Entwurf.

Gib etwa `swift` ein. Unter der ersten Zeile siehst du bis zu sechs
passende Tabs und Pins des aktuellen Fensters und Profils. Wähle mit **↑** oder **↓**
einen Treffer und drücke **Return**, um zu diesem Tab zu wechseln.
Das öffnet auch bei ⌘T keine Kopie. Bleibst du in der ersten Zeile,
öffnet Return eine Adresse oder sucht mit DuckDuckGo nach dem Text.
Beim Tippen fragt HyprBrowser keinen externen Dienst ab.

### Kürzel und Suchmaschine einstellen

Die folgenden Zeilen gehören in `~/.config/hyprbrowser/config.lua`.
Wenn du bereits die ältere Vorlage nutzt, ersetze die beiden bisherigen
Belegungen für ⌘L und ⌘T. Jede Kombination darf nur einmal vorkommen.

```lua
option("search_engine", "https://duckduckgo.com/?q={query}")
bind("cmd+l", "browser.location.show", "current", "current")
bind("cmd+t", "browser.location.show", "current", "new")
```

Du kannst eine andere HTTPS-Suchadresse mit genau einem Parameterwert
`{query}` angeben, zum Beispiel `https://www.google.com/search?q={query}`.
Der Browser kodiert den Suchtext für diesen Parameter. Die Suchadresse
kann wie jede andere aufgerufene URL in der Sitzung gespeichert werden.

## Fenster und Profile

Ein Browser-Workspace ist ein Profil. Der Wechsel verschiebt kein Fenster
auf einen anderen HyprMac-Workspace oder macOS-Schreibtisch.
Jedes Fenster behält pro Profil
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

### Tab anheften

Klicke auf den Globus im Adressfeld einer Webseite. Wähle **In diesem
Profil anheften** oder **Im ganzen Fenster anheften**. Ein fensterweiter
Pin zeigt sein Herkunftsprofil. Öffnest du ihn in einem anderen Profil,
behält er seine Anmeldung. Ein externer Link öffnet einen normalen Tab im
Herkunftsprofil und wechselt dorthin. Bei Problemen mit der Anmeldung
hilft **Startseite im normalen Tab öffnen** im Pin-Menü. Mehr dazu unter
[Links und Anmeldung](BrowserInteraction.md#links-und-anmeldung).

Über das Pin-Symbol kannst du den Bereich wechseln, die Startadresse,
den Namen und das Icon bearbeiten oder den Pin loslösen. Beim Loslösen
bleibt er als normaler Tab im Herkunftsprofil erhalten.

**Vor dem ersten Pin** beachte den [Schemawechsel](Persistence.md#browser-sitzung).
Ältere Builds, die nur Schema 1 kennen, können die Sitzung danach nicht
mehr öffnen.

```sh
./hyprmacctl browser tab pin Docs current workspace
./hyprmacctl browser tab pin Docs current window
./hyprmacctl browser tab list Docs 0
```

### Tab oder Fenster schließen

Mit der Browser-Lua-Vorlage entlädt **⌘W** einen ausgewählten Pin.
Speichere vorher offene Eingaben. Beim nächsten Auswählen öffnet sich
die Startadresse. Auch der letzte Pin bleibt erhalten.
Bei einem normalen Tab schließt **⌘W** den Tab. Wenn keine weiteren
Tabs oder Pins sichtbar sind, schließt auch das Fenster. Ein bereits
leeres Fenster schließt ebenfalls. **⌘⇧W** schließt das ganze Fenster.

Bei einem benannten Fenster bleiben die übrigen Tabs gespeichert.
Mit `restore = false` verwirft der Browser sie erst beim nächsten Öffnen.
Hat ein unbenanntes Fenster Pins oder Tabs in anderen Profilen, zeigt
HyprBrowser zuerst deren Anzahl. **Abbrechen** erhält alle Tabs und Pins.
Wenn du die Sitzung behalten möchtest, brich ab und benenne das Fenster.
**Alle Tabs verwerfen** entfernt die Sammlungen dieses Fensters.
Die Website-Daten der Profile bleiben erhalten.

### Ansicht wählen

Im Menü **Fenster** holst du ein benanntes Fenster samt Tabs zurück.
Das Menü **Ansicht** steuert die Darstellung pro Fenster. Eine manuelle
Auswahl gilt bis **Lua-Vorgabe übernehmen**.

| Ansicht | Wo finde ich meine Tabs? |
| --- | --- |
| **Vertikale Tabs** (`vertical`) | In der Seitenleiste mit Suchfeld links. |
| **Horizontale Tabs** (`horizontal`) | In der Tabzeile über der Seite. |
| **Kompakte Leiste** (`minimal`) | Im Menü mit der Tab-Anzahl neben der Adresse. |
| **Nur Inhalt** (`content`) | Bewege den Zeiger zum linken Fensterrand, um die Seitenleiste einzublenden. |

Wenn HyprMac das Fenster kachelt, verschwinden Titelleiste und Ampel.
Zum Verschieben dient der [Griff in der Browserleiste](BrowserInteraction.md#titelleiste-beim-kacheln).
Bei Floating, pausiertem Tiling oder ohne HyprMac siehst du die native Titelleiste.

### Viele Tabs durchsuchen

Gib in **Tabs durchsuchen** einen Teil des Titels, der Adresse, des
Pin-Namens oder der Startadresse ein. Return wählt den ersten Treffer.
Du findest dabei alle sichtbaren Pins, auch die aus anderen Profilen
dieses Fensters. Über die CLI erhältst du höchstens
20 Treffer auf einmal. Falls die Antwort `next` enthält, verwende diesen
Wert anstelle der `0` für die nächste Seite. Die Abfrage lädt keine Webseite.

## T3 Code öffnen

### Thread in der lokalen Web-App öffnen

Starte T3 Code auf diesem Mac. Füge in eines der beiden Adressfelder
einen Link wie `t3-thread://v2/env/thread:123` oder
`https://app.t3.codes/threads/env/thread%3A123` ein. Ersetze die
Beispiel-IDs durch die deines Threads. **Return** öffnet die Original-Web-App
des laufenden Desktops unter `http://127.0.0.1:<Port>/env/thread%3A123`.
HyprBrowser ermittelt den Port selbst. Der HTTPS-Link liefert nur die IDs.
Auch eine direkte Threadadresse der aktuellen lokalen Instanz funktioniert.

Ist der Desktop nicht erreichbar oder gehört der Thread zu einer anderen
Umgebung, bleibt der Tab unverändert. Prüfe die Instanz und den Link.
HyprBrowser weicht weder auf die Cloud noch auf eine Websuche aus.
Verwende einen reinen Threadlink ohne zusätzliche Parameter oder Fragment.
Bei einem für die Web-App reservierten Pfad bleibt der native v2-Tab verfügbar.

**Desktop, Website und Suche haben getrennte Sitzungen.** Auch bei laufendem
T3 Code kann die Website ein neues Browserprofil zur Kopplung auffordern.
Folge dann dem Dialog der lokalen Website. HyprBrowser koppelt das Profil
nie automatisch und übernimmt keine Anmeldedaten aus dem Desktop. Einen
bekannten Thread kannst du ohne MCP-Freigabe öffnen.

### Lokale Threads suchen

1. Öffne mit **⌘L** oder **⌘T** die schwebende Leiste und gib `@t3` ein.
   Sie zeigt den lokalen MCP-Endpunkt des Desktops an. Ein nativer Tab
   ist dafür nicht nötig.
2. Prüfe die Adresse und klicke auf **Anmeldung öffnen**. Gib im
   Systembrowser nur den benötigten Zugriff für dieses Profil frei.
   Bei einer anderen bestehenden Verbindung entscheide selbst, ob du
   sie mit **Trennen** für alle Fenster des Profils beenden möchtest.
   Die Website bleibt davon unberührt.
3. `@t3` zeigt die jüngsten Threads. Mit `@t3 swift` filterst du nach
   Threadtitel oder Projektname. **Return** öffnet den ersten Treffer.
   Wähle mit den Pfeiltasten einen anderen Treffer oder klicke ihn an.
   **Escape** verwirft die Eingabe.

Ohne Präfix erscheinen passende lokale Threads zusätzlich zu offenen Tabs.
Die erste Zeile bleibt für Adresse oder Websuche reserviert. **⌘L** ersetzt
eine normale Webseite, **⌘T** öffnet einen neuen Web-Tab. Pins und native
Tabs bleiben erhalten. Ist der Thread im selben Fenster und Profil in der
aktuellen lokalen Web-App offen, wechselt der Browser dorthin.

Nach einem Neustart von T3 Code kann sich der Port ändern. Öffne den
Thread erneut über seinen Link und prüfe den Vorschlag unter `@t3`.
Die Suche benötigt bei einem Instanzwechsel eine neue Verbindung.
Für die Website gilt die WebKit-Sitzung des Profils. Ein anderer Port
ändert den Origin, Cookies sind aber nicht nach Port getrennt.
HyprBrowser kopiert weder Cookies noch Tokens. Die Website kann dich
erneut zur Kopplung auffordern.

### Native Ansicht verwenden

1. Füge einen Thread-Link im Format `t3-thread://v2/env/thread:123` in
   die schwebende Adressleiste ein. **T3-Tab öffnen** öffnet den Tab im
   aktuellen Profil. **Eigenes T3-Fenster öffnen** zeigt den Thread
   in einem eigenen HyprBrowser-Fenster. Wiederholtes Öffnen findet es auch
   nach einer Umbenennung. Ist das benannte Fenster geschlossen und gilt
   für dieses Fenster `restore = false`, öffnet der Link den Thread in einem
   neuen Fenster. Die übrigen Tabs des geschlossenen Fensters bleiben zu.
   Die bisherige Webseite bleibt erhalten.
2. Kopiere die **MCP URL** aus **Settings → Sharing & access** der gewünschten
   T3-Umgebung. Prüfe den Server, gib die URL im T3-Tab ein und wähle
   **Anmeldung öffnen**. Erlaube im Systembrowser nur den benötigten Zugriff.
   [Verbindungsdetails](T3Client.md) erklären die zulässigen Endpunkte.
3. **Aktualisieren** lädt den jüngsten Verlauf und den Status. Für längere
   Gespräche gibt es **Ältere Nachrichten laden**. Bei laufenden Aufgaben
   aktualisiere erneut. **Projekte** zeigt die Projekte des verbundenen
   Servers. Wähle ein Projekt und öffne einen seiner Threads als Tab oder Fenster.
4. Bei Schreibzugriff sendet **Senden** eine Nachricht an den angezeigten
   Thread. Schreibgeschützte Unteragenten lassen sich nur lesen. Für einen
   neuen Thread wähle unter **Projekte** zuerst das Projekt, gib die erste
   Nachricht ein und wähle **Neuen Thread starten**. Öffne das Ergebnis über
   **Thread gestartet**. Bei unklarer Rückmeldung prüfe vor einem erneuten
   Versuch den Verlauf oder die Projektliste.

Ein unbestätigter Auftrag sperrt weitere Schreibaktionen dieser Verbindung.
Du kannst weiterhin lesen. Mit **Start bei T3 prüfen** kannst du einen
Thread nach einer verlorenen Antwort wiederfinden. Unterstützt der Server
diese Abfrage nicht, prüfe die Threadliste selbst. Bei ungewissem Versand
prüfe den Gesprächsverlauf. **Manuell geprüft – Schreiben wieder freigeben**
hebt nur die Sperre auf.
Ein Agent kann eine Eingabe verfasst haben. Die Ansicht zeigt die Herkunft
und, wenn verfügbar, die ID des sendenden Threads an.
**Über MCP** bezeichnet Eingaben ohne bekannten Absenderthread, die über
MCP eingegangen sind. Dazu zählen auch selbst in HyprBrowser verfasste Nachrichten.

Ist nur die Sitzung abgelaufen, wähle **Erneut verbinden**. Solange diese
Schaltfläche erscheint, bleiben die Freigabe und ein noch offener Auftrag
auch nach einem Verbindungsfehler erhalten. Versuche es später erneut und
lade nach dem Verbindungsaufbau den Verlauf über **Aktualisieren** neu.
Ist die Freigabe abgelaufen, wähle **Anmeldung öffnen**. Die neue
Anmeldung übernimmt keine alten Belege. Prüfe vor einem weiteren Auftrag
den Verlauf oder die Threadliste. HyprBrowser wiederholt keine Schreibaktion.

Mit **Trennen** kannst du den Server wechseln. Das betrifft alle Fenster
dieses Profils. Auch nach dem Schließen des letzten T3-Tabs kannst du im
Workspace-Menü **T3 im aktuellen Profil trennen** wählen. Schließen und
Entladen entfernen nur die Browseransicht. Die Aufgabe in T3 läuft weiter. Ein
fensterweiter Pin zeigt in anderen Profilen nur seine Herkunft. Mit
**Zum Profil wechseln** kehrst du zum Thread zurück. Nach einem Neustart
musst du die Verbindung ausdrücklich neu herstellen. Entwürfe bleiben
beim Wechsel des Tabs oder Profils ungespeichert.

## Freiwillige Lua-Konfiguration

Nur der Einzelbuild benötigt LuaJIT unter
`/opt/homebrew/opt/luajit/bin/luajit` aus `brew install luajit`.
Wechsle für die folgenden Befehle in `Extras` oder den entpackten ZIP-Ordner.
`cp -n` lässt eine vorhandene Konfiguration unverändert.

```sh
mkdir -p ~/.config/hyprbrowser
cp -n browser.lua ~/.config/hyprbrowser/config.lua
./hyprmacctl browser config reload
```

Im Repository liegt die [Vorlage](../Examples/browser.lua) unter
`Examples/browser.lua`. Verwende dann diesen Pfad als Quelle für `cp -n`
und `.build/release/hyprmacctl` für die CLI.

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
[Schließen](#tab-oder-fenster-schließen). Ohne die jeweiligen `bind`-Zeilen
bleiben die Kürzel frei. Die zusätzlichen Beispiele für Pins sind
auskommentiert. Entferne das führende `--` bei den gewünschten Kürzeln.

Auch ⌘C zum Kopieren und ⌘V zum Einsetzen brauchen aktive Bindungen.
Die Vorlage setzt beide in einer Schleife. Ergänze in deiner eigenen
Konfiguration nur die Zeilen für noch freie Kürzel.

```lua
bind("cmd+w", "browser.tab.close", "current", "current")
bind("cmd+shift+w", "browser.window.close", "current")
bind("cmd+c", "browser.edit", "current", "copy")
bind("cmd+v", "browser.edit", "current", "paste")
```

### Sprache der Oberfläche

Ohne Vorgabe gilt die macOS-Sprachwahl für diese App. Für Französisch
füge in ihrer `config.lua` die Zeile `option("language", "fr")` ein.
Erlaubt sind `de` (Deutsch), `en` (Englisch), `fr` (Französisch),
`es` (Spanisch) und `it` (Italienisch). Ohne Lua-Vorgabe verwendet macOS
die erste unterstützte Sprache deiner Liste. Passt keine davon oder fehlt
eine einzelne Übersetzung, erscheint der Text auf Englisch.

Beim Speichern wechseln Menüs und Ansichten die Sprache. Bei ungültigen
Werten bleibt die letzte gültige Konfiguration aktiv. Entferne die Zeile,
um zur macOS-Auswahl zurückzukehren. Andere Apps bleiben unverändert.

## CLI, MCP und gespeicherte Daten

`./hyprmacctl --help` listet die Befehle. Für einen MCP-Client verwende
den absoluten Pfad dieser `hyprmacctl` als Programm und `mcp` als
einziges Argument. Die Verbindung läuft über die Standardein- und
-ausgabe. Das Tool `browser_window_activate` nimmt beispielsweise
`{"window":"Docs"}` entgegen. Die [Browserbefehle](Control.md#browserbefehle)
für CLI und MCP setzen eine laufende Browser-App voraus. Mit
`browser_status` kannst du zuerst die Fensternamen und IDs abfragen.
Auch geschlossene benannte Sitzungen stehen in `windows`. Achte auf `open`.

Die Sitzungen einschließlich Titel und URLs liegen in
`~/.hyprbrowser/session.sqlite3`. WebKit verwaltet Cookies und weitere
Website-Daten getrennt davon. Tab-Listen und Suche können sensible URLs
ausgeben. Verbinde nur vertrauenswürdige MCP-Clients. Das Beenden des
Browsers schließt den lokalen Socket `~/.hyprbrowser/control.sock`.

## Grenzen der Wiederherstellung

Beim Wiederherstellen lädt HyprBrowser nur die ausgewählten Webseiten.
Einmal geladene Seiten können bis zum Schließen des Tabs oder Fensters
Speicher belegen. Formularinhalte und der vollständige Verlauf werden
beim Neustart nicht wiederhergestellt. Smart Folders, UserScripts,
UserStyles und automatisches Entladen gehören zu den nächsten Etappen.
Das Paket ist ein lokaler Entwicklungsbuild für die Erprobung.
Weitere Details findest du unter [Bedienung](BrowserInteraction.md)
und [Architektur und Etappen](HyprBrowser.md).
