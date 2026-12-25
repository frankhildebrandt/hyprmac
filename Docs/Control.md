# Command API, IPC und Lua

[Übersicht](../README.md) · [Systemaufbau](Architecture.md) · [Animationen](Animations.md)

Die [Basisversion](GettingStarted.md#cli-und-mcp) bietet eine lokale
JSON-RPC-Anfrage pro Socket-Verbindung und einen speicherbegrenzten
Ereignisverlauf. Abonnements, Vorlagen und weitere Lua-Funktionen sind geplant.

Jede Benutzeraktion soll über CLI und MCP steuerbar sein. Der zuständige
Prozess implementiert eine Aktion einmal mit typisierten Parametern, Ergebnis
und Fehlern. In der [Lua-Konfiguration](Lua.md) verknüpft `bind` diese
Aktionen mit globalen Tastenkürzeln.

## Unabhängige IPC-Server

| Ziel | Domains | Beispiel |
| --- | --- | --- |
| HyprMac | `app`, `config`, `desktop`, `events`, `window`, `workspace`, `layout`, `animation`, `launcher`, `action` | `workspace.focus` |
| [HyprBrowser](BrowserInteraction.md) | `browser` | `browser.window.activate` |
| [HyprTerm](HyprTerm.md#steuerung-und-schutz) | `terminal` | `terminal.copy` |
| [HyprVoice](HyprVoice.md) | `voice` | `voice.status` |
| [HyprAvatar](HyprAvatar.md) | `avatar` | `avatar.gesture` |

CLI und MCP wählen den Server anhand der Domain. `browser.status` erreicht
den laufenden [Browser](BrowserGettingStarted.md) auch bei beendetem HyprMac.
`workspace.focus` wechselt den Tiling-Workspace. `browser.workspace.switch`
wählt ein Profil innerhalb eines Browserfensters. Die Fenster-IDs der
beiden Apps stammen jeweils aus ihrer eigenen Statusantwort.

Mit `hyprmacctl app new_terminal` oder dem MCP-Werkzeug `app_new_terminal`
ohne Argumente öffnet HyprMac ein neues [HyprTerm-Fenster](HyprTerm.md#das-erste-native-fenster).
Der Befehl `app.new_terminal` setzt den separat installierten Prototyp unter
`/Applications/HyprTerm.app` voraus. HyprMac verwendet die laufende App oder
startet sie und fordert genau ein Fenster über ihren privaten Socket an.
`accepted` bestätigt, dass HyprMac den Auftrag angenommen hat.
Spätere Startfehler meldet `desktop.status` unter `error`. Der Befehl kann
weder Eingaben an die Shell senden noch Ausgaben lesen.

`hyprmacctl app open_terminal_tool stats` und das MCP-Werkzeug
`app_open_terminal_tool` mit `name` bitten HyprMac, das
[persönlich definierte Werkzeug](HyprTerm.md#werkzeuge-starten) in HyprTerm zu öffnen.
Nur der Name wird übertragen. Lege nur Programme an, die über diese
Schnittstellen gestartet werden dürfen. Programm, Argumente, Ordner und
`reuse` kommen aus `~/.config/hyprterm/config.lua`. HyprMac bestätigt
mit `accepted` die Anfrage. Ein unbekannter Name oder ein fehlendes Programm
führt in HyprTerm zu einem Hinweis. Es wird keine Ersatz-Shell gestartet.

`hyprmacctl app close_terminal` und das MCP-Werkzeug `app_close_terminal`
fordern HyprMac ohne Argumente auf, das aktive HyprTerm-Fenster zu schließen.
`app.close_terminal` prüft die Vordergrund-App, den Installationspfad und die
Bundle-ID. `accepted` bestätigt die Annahme durch HyprMac. HyprTerm prüft
beim Empfang erneut den Fokus und fragt bei laufenden Jobs im betroffenen
Fenster nach. Der Befehl kann die Rückfrage weder bestätigen noch das
Ende erzwingen. Andere Sitzungen laufen weiter.

`hyprmacctl terminal copy` und `hyprmacctl terminal paste` sowie die MCP-Tools
`terminal_copy` und `terminal_paste` gehen direkt an die aktive installierte
HyprTerm-App. Ihr gemeinsamer Socket leitet die Anfrage an das fokussierte
Fenster weiter. Die Befehle
`terminal.copy` und `terminal.paste` nehmen keine Argumente an.
`accepted` bedeutet, dass HyprTerm die Rückfrage geöffnet hat.
Erst nach deiner Bestätigung kopiert es die Auswahl oder fügt den Text
der Zwischenablage ein. Fehlt der Fokus oder ist eine Rückfrage offen,
lehnt HyprTerm die Anfrage ab. Terminaltext, Zwischenablage und Tastenfolgen
bleiben lokal im Fenster. Die [lokalen Kürzel](Lua.md#hyprterm)
funktionieren unabhängig davon.

[HyprKeepr](HyprKeepr.md#cli-und-mcp) läuft ohne IPC-Server. Das Programm
bringt eigene CLI-Befehle und mit `hyprkeepr mcp` einen eigenen MCP-Server mit.

## Werkzeugerkennung

Mit [`--toolsets`](GettingStarted.md#mcp-toolsets-auswählen) beschränkst du
die Anweisungen, die Werkzeugliste und die Änderungsmeldungen des MCP-Servers
auf die gewählten Apps. Ein `tools/call` für eine ausgeschlossene App scheitert
auch vor dem ersten `tools/list` mit `-32601`. Der Server prüft dabei weder
die Installation der App noch kontaktiert er ihren Socket. Ohne die Option
berücksichtigt er alle verfügbaren Apps.

Vor einem CLI-Befehl oder `tools/call` fragt `hyprmacctl` nur die zuständige
App über ihren privaten Socket nach `tools/catalog` mit leeren Parametern.
Die Abfrage startet keine App und liest weder Fokus noch Statusdaten. Der
Client wartet bis zu fünf Sekunden auf den Katalog. Bei einer
Zeitüberschreitung meldet er den Verbindungsfehler und sendet keine Aktion.
Er wiederholt eine gesendete Aktion nicht.

Für `--help`, `tools/list` und den Hintergrundabgleich fragt der Client die
Apps parallel mit einer gemeinsamen Frist von 250 ms ab. Nur vollständige
Abgleiche können eine Änderung der Werkzeugliste melden.

Laufen mehrere HyprTerm-Prozesse mit derselben Bundle-ID, muss genau einer
davon regulär unter `/Applications/HyprTerm.app` laufen und den Start
abgeschlossen haben. Sonst bleiben die Werkzeuge verborgen. Ein einzelner
Entwicklungsbuild kann seinen Katalog melden. Terminalaktionen erfordern
weiterhin die reguläre Installation und je nach Befehl den Fokus.

Der laufende Server bestimmt den Katalog, selbst wenn sein Build gelöscht
oder ersetzt wurde. Bei geschlossenen Apps prüft der Client die bekannten
Bundles zuerst in `/Applications`, dann in `~/Applications`. Fehlt einer
älteren App der Katalog oder antwortet sie mit `-32601` (Methode unbekannt),
gilt der eingebaute Befehlssatz aus der Zeit vor Einführung der Kataloge.
Bei HyprVoice ist das der Umfang der veröffentlichten Version 0.2.0.
Von HyprAvatar gibt es keinen älteren Befehlssatz.
Spätere Ergänzungen setzen einen Katalog voraus. Das gilt auch für eine bekannte
laufende App ohne erreichbaren Socket. Ungültige Kataloge, abgebrochene
Antworten und Zeitüberschreitungen blenden die App in der Liste aus.

[Katalogversion 1](Architecture.md#werkzeugkataloge) enthält die Bundle-ID
und pro Befehl den Methodennamen, die Beschreibung, die Feldreihenfolge und
die Eingabeschemata. Ein gültiger Katalog ersetzt alle bisherigen Befehle
seiner App. Der Client akzeptiert höchstens 512 KiB und 256 Befehle pro App,
nur die zugeordneten Domains und die unterstützten Schematypen. Beschreibungen
von Befehlen und Feldern dürfen höchstens 1024 UTF-8-Bytes und keine
Steuerzeichen oder Zeilenumbrüche enthalten. Neue Domains oder inkompatible
Formate erfordern ein Client-Update.

MCP prüft vor der Umwandlung in IPC-Text alle Pflichtfelder und JSON-Typen.
Zusätzliche Felder sind unzulässig. Ein boolesches Feld erwartet `true`
oder `false`. Ein Zahlenfeld erwartet eine JSON-Zahl. Ein Objekt muss als
Objekt übergeben werden. Für ein Zeichenkettenfeld wie `value` bei
`terminal_view_set` bleibt auch eine Schriftgröße eine Zeichenkette.
CLI und MCP prüfen die übermittelten Feldregeln. Die App entscheidet über
die fachliche Bedeutung, etwa den gültigen Größenbereich, auch bei gleich
gebliebenen Feldnamen und Typen. Lokale Bestätigungen bleiben erforderlich.

Der stdio-Server meldet `tools.listChanged: true` bei `initialize`. Nach
`notifications/initialized` prüft er die Kataloge auch bei ruhender Eingabe
etwa einmal pro Sekunde. Bei einer Änderung sendet er
`notifications/tools/list_changed`. Der Client kann dann mit `tools/list`
neu einlesen. Bei Clients mit dauerhaft gespeicherter Liste hilft ein
erneutes Verbinden.

## App-Updates

Für die [Apps aus der DMG](GettingStarted.md#updates-mit-sparkle) stehen
drei Befehle bereit. Ersetze `app` für HyprMac durch `browser`, `terminal`
oder `voice` für eine andere laufende App. HyprTerm braucht kein fokussiertes Fenster.

| CLI | MCP | Wirkung |
| --- | --- | --- |
| `hyprmacctl app update status` | `app_update_status` | Meldet `available` und bei verfügbarem Updater `automatic` und `canCheck`. |
| `hyprmacctl app update check` | `app_update_check` | Öffnet die manuelle Suche. `accepted` bestätigt den Aufruf. |
| `hyprmacctl app update automatic true` | `app_update_automatic` | Schaltet die tägliche Suche mit `enabled` ein oder mit `false` aus. |

Auch bei ausgeschalteter täglicher Suche prüft die offizielle App beim
Start. Für eine Installation ist deine lokale Zustimmung erforderlich.
Die Befehle akzeptieren keine Downloadadressen oder Versionsvorgaben.

## HyprVoice

Die [Diktier-App](HyprVoice.md) muss bereits laufen.
Aus `voice.status` wird `hyprmacctl voice status`
oder das MCP-Werkzeug `voice_status`.

| Aktion | Wirkung |
| --- | --- |
| `voice.status` | Liefert `phase` (`idle`, `listening` oder `transcribing`), `pendingCopy` und `confirmationRequired`. |
| `voice.start` | Aufnahme im aktuellen Feld anfragen. |
| `voice.stop` | Diktat abschließen und Text einfügen lassen. |
| `voice.mode` | Zum nächsten [Modus](HyprVoice.md#modi-für-den-fertigen-text) dieses Diktats wechseln. |
| `voice.copy` | Zurückgehaltenen Text lokal in die Zwischenablage kopieren. |
| `voice.cancel` | Diktat, Hinweis oder zurückgehaltenen Text verwerfen. |
| `voice.settings` | Einstellungen öffnen. |
| `voice.dictionary` | Das Wörterbuch auf diesem Mac öffnen. |
| `voice.word.set <target> <spelling> <variants> <sharing>` | Persönlichen Wörterbucheintrag anlegen oder ersetzen lassen. |
| `voice.word.favorite <target> <spelling> <favorite>` | Persönlichen Favoriten mit `on` setzen oder mit `off` entfernen lassen. |
| `voice.reset_usage` | Wortzähler für alle Apps zurücksetzen lassen. |
| `voice.word.remove <target> <spelling>` | Entfernen eines persönlichen Eintrags anfragen. |
| `voice.chatgpt` | Die lokale Kontoverwaltung öffnen. Anmeldung und Abmeldung erfolgen am Mac. |
| `voice.preference <setting> <value>` | Eine befristete Änderung anfragen. |
| `voice.context <bundle> <mode>` | Dauerhafte Regel für den Text vor dem Cursor in einer App anfragen. |
| `voice.reset` | Zurück zu Lua anfragen. |
| `voice.download <model>` | Lokales Modell laden. Beide Apple-Modelle nutzen die aktuell gewählte Standardsprache. |
| `voice.cancel_download` | Laufenden Whisper- oder Parakeet-Download abbrechen. |
| `voice.reload` | Lua-Datei, persönliches Wörterbuch und Feldkontextregeln im Ruhezustand neu laden. |
| `voice.quit` | Bei inaktiver Aufnahme und leerer Kopiervorschau beenden. |

Für `model` sind `apple`, `apple-dictation`, `whisper-tiny`, `whisper-base`, `whisper-small`,
`parakeet`, `openai`, `openai-live`, `groq-whisper-large-v3` und
`groq-whisper-large-v3-turbo` verfügbar. Die Cloud-Modelle lassen sich mit
`voice.download` nicht herunterladen. Beide Groq-Modelle und `openai`
senden beim Loslassen, `openai-live` schon beim Sprechen. Die Schlüssel
für OpenAI und Groq hinterlegst du ausschließlich in den App-Einstellungen.
Weitere Einstellungen sind `locale` (etwa `de-DE`), `punctuation` (`keep`,
`sentence`, `trim`), `rewrite` (`off`, `chatgpt`),
`mode` (`off`, `proofread`, `english` oder ein eigener Modus),
`activation` (`on`, `off`) und `language` (`de`, `en`, `fr`, `es`, `it`).
Für die [Wiedergabe beim Diktieren](HyprVoice.md#musik-und-videos-während-der-aufnahme)
gibt es `playback` (`off`, `lower`, `pause`) und `playback_volume` (`0` bis `1`,
standardmäßig `0.4`). Der Wert gilt auch bei unklarem Playerstatus im Modus `pause`.
Bestätige Änderungen, Zurücksetzen und Downloadaktionen in den Einstellungen.
Start, Abschluss, Moduswechsel und Kopieren über den Socket erfordern die lokale Bestätigung
im Overlay. `confirmationRequired` ist keine Erfolgsmeldung für die Aktion.
Bei einer fehlerhaften Lua-Datei antwortet `voice.reload` mit Zeile und Grund,
nie mit Quelltext oder Werten aus der Datei. Ist noch ein Diktat, ein Hinweis
oder eine andere Änderung offen, nennt die Absage diesen Grund.
Der Server liefert keine Aufnahmen, Transkripte, Wörterbucheinträge, Zielinformationen oder
Schlüssel. `voice.hold` verbindet Drücken und Loslassen und ist ausschließlich
eine [lokale Lua-Belegung](HyprVoice.md#tastatur-und-vorschau).

### Wörterbuch ändern

```sh
hyprmacctl voice dictionary
hyprmacctl voice word set '*' HyprVoice '["Hyper Voice","Hyper-Voice","HyperVoice"]' local
hyprmacctl voice word set com.example.editor CodeKit '[]' cloud
hyprmacctl voice word favorite com.example.editor CodeKit on
hyprmacctl voice reset_usage
hyprmacctl voice word remove com.example.editor CodeKit
```

Mit `voice_word_favorite` (`target`, `spelling`, `favorite` als `on` oder `off`)
änderst du nur die Priorität eines vorhandenen persönlichen Eintrags für
Groq. `voice_reset_usage` löscht nach Bestätigung am Mac die lokalen
Wortzähler aller Apps. Kein Befehl gibt Zählerstände zurück. `voice.reset`
behält die Zähler, `set` behält den Favoritenstatus.

Weitere MCP-Tools sind `voice_dictionary`, `voice_word_set` und `voice_word_remove`.
Für `set` sind alle vier Argumente Zeichenketten. `target` ist `*` oder
eine exakte Bundle-ID, `spelling` die gewünschte Schreibweise. Wie im
Wörterbuch gelten pro Schreibweise und Variante höchstens 128 Zeichen und
512 UTF-8-Bytes. Die vollständige IPC-Anfrage muss in 1 MiB passen.
`variants` enthält ein JSON-Array **als Zeichenkette**,
etwa `"[\"Code Kit\"]"` oder `"[]"`. `sharing` ist ausdrücklich `local` oder
`cloud`. `remove` verwendet nur `target` und `spelling`.

Bestätige jede Anfrage einzeln am Mac. `set` ersetzt bei gleicher Ziel-App
und Schreibweise (ohne Beachtung der Großschreibung) alle Varianten und
die bisherige Freigabe. Für `cloud` musst du die Übermittlung zusätzlich am
Mac erlauben. Der gewählte Sprachanbieter kann die Schreibweise auch dann
erhalten, wenn du sie nicht aussprichst. `local` widerruft die Freigabe des
Eintrags. Entfernen kann eine frühere Lua- oder globale Freigabe wieder
wirksam machen. Die Lua-Datei ändert sich dabei nicht. `voice.reset` lässt
alle persönlichen Einträge bestehen.

Die Antwort auf Änderungsanfragen enthält nur `confirmationRequired`. Es
gibt keine Abfrage von Einträgen oder ihrer Existenz. Für vertrauliche
Begriffe nutze direkt das [Wörterbuch](HyprVoice.md#persönliches-wörterbuch),
da Shell und MCP-Client die übergebenen Argumente speichern können.

### Feldkontext festlegen

Mit `hyprmacctl voice context com.example.editor local` oder dem MCP-Werkzeug
`voice_context` (`bundle`, `mode`) schlägst du eine Regel für eine exakte
Bundle-ID vor. Bestätige sie am Mac. `off` deaktiviert den Feldzugriff,
`local` erlaubt lokale Hinweise, `cloud` zusätzlich den Versand des
[Textausschnitts](HyprVoice.md#text-vor-dem-cursor) an das gewählte
Spracherkennungsmodell für die gesamte App. `lua` entfernt die gespeicherte
Regel. Wenn damit oder durch `cloud` der Versand des Ausschnitts erlaubt
wird, musst du ihn im Dialog gesondert aktivieren. `voice.reset` lässt
gespeicherte Regeln bestehen. Kein Befehl liefert Feldtext zurück.

## HyprAvatar

Die [Bühne](HyprAvatar.md) nimmt alle Befehle direkt an und braucht dafür
HyprMac nicht. Die [Befehlsliste](HyprAvatar.md#mit-cli-und-mcp-steuern) nennt
Werte und Grenzen.

Einige Befehle nehmen ein Objekt entgegen, etwa `scene` in `avatar.scene.set`.
Über MCP übergibst du es als Objekt. `tools/list` beschreibt die festen Felder
mit ihren Grenzwerten. CLI und Lua übergeben dasselbe Objekt als JSON-Text
mit höchstens 16 KiB. Ein ungültiger Wert verwirft die ganze Änderung.
Dasselbe gilt für `photo` in `avatar.photo.set`, `display` in `avatar.display.set`,
`notice` in `avatar.notice.set`, `voice` in `avatar.voice.set`, `prop` in
`avatar.prop.set` und `values` in `avatar.prop.call` und `avatar.addon.call`.
Welche `values` eine Funktion kennt, zeigen `avatar.prop.list` und `avatar.addon.list`.
`deck` in `avatar.deck.open` und `film` in `avatar.film.export` dürfen bis zu
256 KiB groß sein. In einer Lua-Datei müssen alle Deklarationen zusammen
[unter 64 KiB](Lua.md) bleiben.

Der MCP-Server beschreibt sich beim Verbinden mit einem kurzen Hauptprompt
(`instructions`). Er weist das Modell auf Requisiten und die Anzeige für Folien hin. Welche es gibt und was
sie können, steht erst in `avatar.prop.list`
und `avatar.addon.list`, damit `tools/list` kurz bleibt.

## HyprTerm-Sitzungen

Mit `hyprmacctl terminal scroll -20` gehst du im fokussierten Terminal
20 Zeilen zurück. Positive Werte gehen zur aktuellen Ausgabe. Das MCP-Werkzeug
`terminal_scroll` erwartet `rows` als Zeichenkette. Zulässig sind ganze
Zahlen von −10.000 bis 10.000 außer 0 sowie `top` und `bottom`. Der Befehl
verschiebt ausschließlich den sichtbaren Ausschnitt. Er sendet weder Tasten
noch Mausereignisse an das Programm.

Mit `hyprmacctl terminal session` und dem jeweiligen Unterbefehl steuerst du
die laufende App unter `/Applications/HyprTerm.app`. Nur `background` benötigt
ein fokussiertes Terminal. Die Auswahl funktioniert auch, wenn alle Fenster
im Hintergrund sind.

| CLI | MCP | Wirkung |
| --- | --- | --- |
| `show` | `terminal_session_show` | Öffnet die durchsuchbare Auswahl. |
| `background` | `terminal_session_background` | Blendet das fokussierte Fenster aus und erhält die Sitzung. |
| `list` | `terminal_session_list` | Liefert `sessions` mit `id`, `number` und `state` (`current`, `open`, `background`). |
| `activate <id>` | `terminal_session_activate` mit `id` | Holt eine laufende Sitzung nach vorn. |

Verwende die UUID aus `list`. Nach dem Ende der Sitzung verfällt sie.
Programm, Ordner und Terminalausgabe bleiben lokal. Eine Bestätigung zum
Beenden lässt sich über diese Befehle nicht erteilen.

## HyprTerm-Darstellung

Die Befehle gelten für die aktive, unter `/Applications/HyprTerm.app`
installierte Instanz. Ihr Terminal oder ihr Einstellungsfenster muss den
Fokus haben. Sie wirken direkt und geben bei Annahme `accepted` zurück.
Die CLI verwendet die unten angegebenen Argumente nach `hyprmacctl terminal view`.
Alle MCP-Argumente sind Zeichenketten, auch Zahlen.

| CLI | MCP | Wirkung |
| --- | --- | --- |
| `open colors` | `terminal_view_open` mit `section` | Öffnet `background`, `colors` oder `font`. |
| `set font_size 18` | `terminal_view_set` mit `key`, `value` | Ändert einen Wert im aktuellen Fenster. |
| `shader hot-pink-clouds glow 0.9` | `terminal_view_shader` mit `shader`, `parameter`, `value` | Ändert einen Regler für dieses Motiv. |
| `save` | `terminal_view_save` | Speichert die Anpassungen dieses Fensters als Standard für neue Fenster. |
| `restore` | `terminal_view_restore` | Lädt den gespeicherten Standard ins aktuelle Fenster. |
| `reset` | `terminal_view_reset` | Verwendet die persönlichen Lua-Werte vom Fensterstart. |

Für `set` gelten die [persönlichen Optionen](HyprTerm.md#darstellung-pro-fenster)
`font_size`, `font_family`, `foreground_color`, `background_color`,
`cursor_color`, `background_opacity`, `background_shader` und
`background_shader_opacity`. Schreibe Farben in der Shell in
Anführungszeichen, etwa `set cursor_color '#F74796'`.
Für `shader` gelten Namen und Bereiche aus dem [Shader-Katalog](HyprTermShaders.md).
Andere Fenster bleiben unverändert. `reset` gefolgt von `save` entfernt
die gespeicherten Anpassungen. Die Lua-Datei bleibt erhalten.

## Browserbefehle

Die CLI bildet `hyprmacctl browser window activate Development` auf
`browser.window.activate` ab. Das MCP-Tool `browser_window_activate` nimmt
`{"window":"Development"}` entgegen. Der Aufruf geht direkt an den Browser.
Die [Befehlsliste](../Sources/HyprBrowserControl/BrowserCommand.swift) erzeugt
die CLI-Hilfe und die MCP-Werkzeuge. Bei fehlender Verbindung startet HyprMac
den Browser nur für ein explizites `browser.window.activate`. HyprTerm kann
ihn beim [⌘-Klick auf einen Weblink](HyprTerm.md#weblinks-öffnen) selbst starten.
Bereits versendete Anfragen werden nicht wiederholt.

`browser.link.open` und das MCP-Werkzeug `browser_link_open` erwarten etwa
`{"target":"new_window","url":"https://swift.org"}`. Erlaubt sind vollständige
HTTP- und HTTPS-Adressen ohne Zugangsdaten. Die Antwort enthält die IDs
`window` und `tab`. Sie bestätigt das Öffnen des Tabs. Die Seite kann noch laden.

| Nach `hyprmacctl browser` | Ziel und Wirkung |
| --- | --- |
| `status` | Fenster-IDs, Namen, Profil-IDs, Anzahl der Tabs und aktuelle Auswahl |
| `window new` | Unbenanntes Fenster erstellen |
| `link open new_window https://swift.org` | Pro Link ein Fenster öffnen. `new_tab` verwendet das zuletzt aktive Fenster, `window:Terminal` das benannte Fenster. |
| `window activate Development` | Öffnen oder fokussieren |
| `window toggle Development` | Sichtbarkeit wechseln oder geschlossenes Fenster wieder öffnen |
| `window rename current Docs`, `window close Docs` | Fenster umbenennen oder schließen. Ein benanntes Fenster behält seine Tabs. |
| `window resolve_close <UUID> cancel` | Eine offene Rückfrage abbrechen. `discard` verwirft nach Bestätigung alle Tabs und Pins des unbenannten Fensters. |
| `window mode Docs minimal` | `vertical`, `horizontal`, `minimal` oder `content` für das Fenster festlegen. `configured` entfernt die manuelle Wahl |
| `workspace create work`, `workspace switch Docs work` | Profil anlegen und für ein Fenster wählen |
| `tab new Docs`, `tab open Docs https://swift.org` | Leeren Tab oder Adresse öffnen |
| `location show Docs current`, `location show Docs new` | [Schwebende Adressleiste](BrowserGettingStarted.md#schwebende-adressleiste) für den aktuellen oder einen neuen Tab öffnen. Die Tab-Liste bleibt vorerst unverändert. |
| `location cancel Docs` | Den Entwurf dieses Fensters verwerfen |
| `location open Docs new "swift concurrency"` | Eine Websuche oder Adresse direkt öffnen. `current` verwendet den aktuellen Tab. |
| `tab list Docs 0` | Maximal 20 Tabs ab dem angegebenen Index einschließlich Adresse und Titel. Bei weiteren Treffern folgt `next` |
| `tab search Docs swift 0` | Sichtbare Tabs und Pins nach Titel, Adresse, Pin-Name oder Startadresse filtern. Gleiche Seiteneinteilung wie bei `list` |
| `tab select Docs <UUID>` | Tab auswählen oder einen entladenen Pin mit seinem ursprünglichen Speicher laden |
| `tab pin Docs current workspace` | Tab in seinem Herkunftsprofil anheften oder einen fensterweiten Pin auf dieses Profil beschränken |
| `tab pin Docs current window` | Tab in allen Profilen von `Docs` anheften |
| `tab configure_pin Docs current https://swift.org Swift 📚` | Startadresse, Name und Icon eines Pins setzen |
| `tab open_start Docs current` | Gespeicherte Startadresse als normalen Tab im Herkunftsprofil öffnen und dorthin wechseln |
| `tab unpin Docs current` | Pin als normalen Tab im Herkunftsprofil behalten |
| `tab close Docs current` | Einen Pin entladen oder einen normalen Tab schließen. Ohne weitere sichtbare Tabs oder Pins schließt auch das Fenster. |
| `tab next Docs`, `tab previous Docs` | Zyklisch wechseln |
| `navigate Docs https://swift.org` | Im ausgewählten Tab navigieren, bei Bedarf ersten Tab öffnen |
| `back Docs`, `forward Docs`, `reload Docs`, `stop Docs`, `address Docs` | Verlauf, Ladevorgang und Eingabefeld |
| `edit current copy` | Nur bei aktivem Browser im fokussierten Fenster. Unterstützt `undo`, `redo`, `cut`, `copy`, `paste` und `select_all` |
| `config reload`, `quit` | Browserkonfiguration laden und Browser beenden |

`status` nennt in `windows` auch geschlossene benannte Sitzungen.
`open` gibt an, ob das Fenster existiert. `visible` listet die IDs der
eingeblendeten, nicht minimierten Fenster. `tiled` enthält die Browser-IDs
der Fenster mit ausgeblendeter Titelleiste. `count` zählt alle im gewählten
Profil sichtbaren Tabs einschließlich der Pins. `view` beschreibt die wirksame Ansicht.
`loadedPages` zählt alle aktuell erzeugten WebViews, einschließlich derer
im Hintergrund. `configError` erscheint bei einem Konfigurationsfehler.
Erst `tab list` und `tab search` geben Titel und Adressen aus. Darin können
vertrauliche URL-Parameter stehen. Bearbeitungsbefehle liefern ausschließlich
die Bestätigung oder einen Fehler. Sie können die Zwischenablage ändern.

Eine Fenster-ID ist auch nach dem Umbenennen gültig. `current` erfordert ein
aktuelles Browserfenster. Ein unbekannter UUID-Wert erzeugt kein neues Fenster.
Namen sind eindeutig, unterscheiden Groß- und Kleinschreibung und dürfen weder
`current` noch selbst UUIDs sein. HTTP(S)-Adressen und `about:blank` sind
zulässig. Schemalose Hostnamen mit Punkt verwenden HTTPS, lokale Entwicklung
auf `localhost`, `127.0.0.1` oder `[::1]` standardmäßig HTTP.

`browser_location_show` nimmt zum Beispiel
`{"window":"Docs","destination":"new"}` entgegen. Mit
`browser_location_open` und einem zusätzlichen `input` wie `"swift concurrency"`
startet der Client direkt eine Navigation oder Websuche. Für reine
Tab-Abfragen ohne Webzugriff verwende `browser_tab_search`. `browser_navigate`
und `browser_tab_open` akzeptieren weiterhin ausschließlich Adressen.

### T3 Code

Die Suche und das Öffnen als Webseite verwenden ausschließlich den
[laufenden lokalen T3-Desktop](T3Client.md#lokalen-desktop-erkennen).
Eine entfernte native Verbindung bleibt unberührt. `browser.t3.search`
mit `window` und `query` durchsucht private Threadtitel und Projektnamen
über die passende MCP-Verbindung des aktiven Profils. Das MCP-Tool
`browser_t3_search` nimmt `{"window":"Docs","query":"@t3 swift"}` entgegen.
Für die jüngsten Threads genügt `@t3`. Die Antwort enthält `state` und bis zu
sechs Einträge in `threads`, jeweils mit `key`, `title` und `project`.
Bei `ready` zeigt `partial` an, ob der Index unvollständig ist. Das kann
durch fehlende Links, fremde Umgebungen, das Seitenlimit oder eine ungültige Seitenfolge
passieren. Auch dann kannst du die verfügbaren Treffer öffnen.
Bei `loading` bleibt die Ergebnisliste leer. Wiederhole die Abfrage, bis
der Ladevorgang abgeschlossen ist. Bei `failed` prüfe die Verbindung
und versuche es nach einer Minute erneut. Gib die privaten Treffer nur an
vertrauenswürdige Clients weiter.

Bei `offline` bleibt `threads` leer. Prüfe `reason`, bevor du fortfährst.

| `reason` | Bedeutung |
| --- | --- |
| `desktopUnavailable` | Kein lokaler Desktop verifiziert. Die Antwort enthält keinen `endpoint`. |
| `signInRequired` | `endpoint` ist die geprüfte lokale MCP-Adresse. Nur auf ausdrücklichen Wunsch mit `browser.t3.connect` verbinden. |
| `differentEndpoint` | Die Profilverbindung gehört zu einer anderen Adresse oder Instanz. `endpoint` bezeichnet den aktuellen Desktop. Nur mit Zustimmung trennen und neu verbinden. |

`browser.t3.status` beschreibt die vorhandene native Profilverbindung.
Auch bei `connected: true` kann die lokale Suche daher `offline` sein.
Weder die Suche noch `open_web` startet eine Anmeldung.

Verwende `browser.t3.open_web` oder `browser_t3_open_web` mit
`{"window":"Docs","destination":"new","input":"https://app.t3.codes/threads/env/thread%3A123"}`.
Als `input` dienen reine v2-Links, offizielle HTTPS-Threadlinks,
Threadadressen der aktuellen lokalen Instanz oder der temporäre
`key` aus dem aktuellen Suchindex. Nur der Schlüssel erfordert dieselbe aktive
Verbindung. Solange der Thread im Index derselben Sitzung bleibt, behält
er seinen Schlüssel auch bei einer Aktualisierung.
Die Eingabe liefert die IDs für die lokale Route. Die HTTPS-Adresse wird
nicht aufgerufen. Sowohl `current` als auch `new` verwenden den passenden
lokalen Web-Tab im selben Fenster und Profil wieder. Andernfalls ersetzt
`current` nur eine normale Webseite. Die Antwort nennt den gewählten `tab`.
Bei fehlender Instanz, fremder Umgebung oder veraltetem Schlüssel bleibt
der Tab unverändert und der Aufruf meldet einen Fehler.

```sh
hyprmacctl browser t3 search Docs "@t3 swift"
hyprmacctl browser t3 open_web Docs new 'https://app.t3.codes/threads/env/thread%3A123'
```

```lua
bind("cmd+ctrl+9", "browser.t3.open_web", "current", "new", "t3-thread://v2/env/thread:123")
```

Das Ziel ist ein offenes Browserfenster. `browser.t3.open` verwendet sein
aktives Profil und antwortet mit `window` und `tab`. Im Tab-Modus sucht
HyprBrowser nur im Zielfenster, im Fenstermodus unter den eigenen
T3-Fensteransichten dieses Profils. Die Identität besteht aus Umgebung
und Thread-ID. Prozentsequenzen wie `%3A` bleiben Teil der ID.
`browser.location.open` öffnet v2-Links weiterhin nativ. Bestätigte
HTTPS-Threadlinks öffnen die lokale Web-App. Für v2-Links in der lokalen
Web-App verwenden beide Adressfelder `browser.t3.open_web`.
Die [native Ansicht](BrowserGettingStarted.md#t3-code-öffnen) benötigt
keinen Protokollhandler in macOS.

```sh
hyprmacctl browser t3 open Docs window 't3-thread://v2/env/thread:123'
```

Das MCP-Tool `browser_t3_open` nimmt dazu
`{"window":"Docs","placement":"window","link":"t3-thread://v2/env/thread:123"}`
entgegen. Für die Thread-Befehle verwende das zurückgegebene Fenster
und wähle den T3-Tab im Herkunftsprofil. `Docs` steht hier für das
Fenster mit dem ausgewählten Thread. `connect`, `disconnect` und `status` arbeiten
auch ohne ausgewählten Thread im aktiven Profil. In diesem Fall liefert
`status` nur `connected`, `busy` und `canResume`.

| Nach `hyprmacctl browser t3` | Wirkung |
| --- | --- |
| `open Docs tab <Link>` | Thread aktivieren. Mit `window` ein eigenes Fenster öffnen oder wiederverwenden. |
| `origin Docs` | Zum T3-Pin in seinem Herkunftsprofil wechseln. |
| `connect Docs https://server.example/mcp` | Die Sitzung am geprüften [Endpunkt](T3Client.md) wiederherstellen oder OAuth für dieses Profil anfordern. |
| `disconnect Docs` | T3 für das aktive Profil dieses Fensters trennen, auch ohne geöffneten Thread. |
| `status Docs` | Verbindung, laufenden Zugriff, Tab-UUID, Freigaben, Verlaufslänge, Threadstatus, Fehler und Versandstatus abfragen. |
| `refresh Docs`, `earlier Docs` | Neueste bzw. ältere Nachrichten in der Ansicht laden. `hasEarlier` zeigt weitere Seiten an. |
| `projects Docs first` | Projekte des Servers laden. Für weitere Seiten `next` verwenden. |
| `threads Docs <Projekt-Key> first` | Projektseite mit Threads laden. Auch hier blättert `next` weiter. |
| `catalog Docs` | Zuletzt geladene Projekte und Threads mit vertraulichen Titeln und temporären Schlüsseln abrufen. |
| `choose Docs tab <Thread-Key>` | Ein Ergebnis als Tab oder mit `window` im eigenen Fenster öffnen. |
| `receipt Docs <requestID>` | Den letzten Schreibauftrag dieser Anmeldung anhand seiner UUID abfragen. |
| `lookup Docs <requestID>` | Bei einem unbestätigten Start prüfen, ob der Thread existiert. |
| `reviewed Docs <requestID>` | Nach manueller Prüfung die Schreibsperre lösen. Der Browser sendet dabei nichts. |
| `send Docs <Tab-UUID> "Bitte prüfen"` | Nach dem Laden genau eine Nachricht in den ausgewählten, beschreibbaren Thread senden. |
| `launch Docs <Projekt-Key> "Bitte prüfen"` | Einen Thread starten. Anschließend den Schlüssel `launched` aus `catalog` mit `choose` öffnen. |

Ist die Sitzung abgelaufen, zeigt `status` mit `canResume: true` an,
dass `connect` am selben Endpunkt die bisherige Freigabe verwenden kann.
Prüfe nach einem Verbindungsfehler erneut `canResume`. Solange die Freigabe
gilt, bleiben die `requestID` und die Schreibsperre eines unbestätigten
Auftrags erhalten. Lade nach dem Wiederaufbau Verlauf und Projektliste neu.
Nach Entzug der Freigabe erfordert `connect` eine neue Anmeldung.
Alte Belege werden dabei verworfen.
Vor einem Serverwechsel ist `disconnect` erforderlich.

`accepted` bestätigt bei asynchronen Aktionen nur die Annahme. Prüfe
`browser_t3_status` auf `busy` und `error`. Bei `send` und `launch`
liefert der Browser eine `requestID`. Frage mit dieser UUID über
`browser_t3_receipt` den Stand ab. `pending` bedeutet in Arbeit,
`sent` und `launched` bestätigen den jeweiligen Auftrag. Bei `failed`
prüfe den Fehler, bei `unconfirmed` bleibt Schreiben für diese Verbindung
gesperrt. `lookup` kann einen Start bestätigen. Bei `pendingOrUnknown`
oder `unsupported` überprüfe die Threadliste manuell. Für den Versand
prüfe den Verlauf. Erst nach dieser Kontrolle darf `reviewed` die Sperre
lösen. Der Browser behält nur den letzten Beleg der Anmeldung im Speicher.
Wiederhole Schreibaktionen niemals automatisch, auch nach einem Abbruch
oder Neustart. Start und Versand erfordern ausdrückliche Zustimmung.
Nachrichten in Shell-Befehlen können im Verlauf stehen.

`catalog` liefert `projects[].key`, `threads[].key`, `moreProjects` und
`moreThreads`. Die Schlüssel gelten nur für diese Verbindung und die
aktuelle Seite. Die allgemeine Statusantwort enthält keine Threadtexte.
Über die Command API lassen sich weder Nachrichtentexte auslesen noch
beliebige MCP-Aufrufe weiterleiten.

### Pins über CLI und MCP

Für `window` kannst du Name, UUID oder `current` angeben. Für `tab` verwende
die UUID aus `browser_tab_list` oder `browser_tab_search`. Auch `current` für
den ausgewählten Tab ist gültig. Ein Tab muss im gewählten Fenster und
Profil sichtbar sein. Ein fensterweiter Pin erfüllt dies in allen Profilen
dieses Fensters. Seine Auswahl wechselt das aktive Profil nicht.

| MCP-Tool | Argumente in CLI-Reihenfolge |
| --- | --- |
| `browser_tab_list` | `window`, `offset` |
| `browser_tab_search` | `window`, `query`, `offset` |
| `browser_tab_select`, `browser_tab_close`, `browser_tab_unpin`, `browser_tab_open_start` | `window`, `tab` |
| `browser_tab_pin` | `window`, `tab`, `scope` mit `workspace` oder `window` |
| `browser_tab_configure_pin` | `window`, `tab`, `start`, `name`, `icon` |

Alle Felder außer dem ganzzahligen `offset` sind Zeichenketten.
`browser_tab_pin` übernimmt beim ersten Anheften die aktuelle HTTP(S)-Adresse.
Solange die geladene Hauptseite und die Tab-Adresse noch nicht übereinstimmen,
meldet der Befehl einen Fehler und lässt den Tab unverändert. Warte, bis die
Navigation abgeschlossen ist, und prüfe vor dem erneuten Aufruf die Adresse
über `browser_tab_list`. Für wiederhergestellte Tabs ohne WebView genügt die
gespeicherte Adresse. Bei einem vorhandenen Pin ändert der Befehl nur den
Bereich, auch während die Seite lädt.

Für `browser_tab_configure_pin` sind alle Felder erforderlich.
Leere Strings löschen Name oder Icon.
Der Name darf höchstens 256 UTF-8-Bytes und keine Steuerzeichen oder
Leerzeichen am Rand enthalten. Das Icon ist ein Zeichen oder Emoji mit bis
zu 64 UTF-8-Bytes. Vor einem Wechsel der Website den Pin entladen und
anschließend seine UUID verwenden.

In `tabs[]` haben angeheftete Tabs ein zusätzliches Objekt `pin` mit
`scope`, `workspace`, `start`, `unloaded` sowie optional `name` und `icon`.
`pin.workspace` entspricht der UUID des Herkunftsprofils in
`browser_status.workspaces[]`. Das aktuelle Profil steht in `windows[].workspace`.
Bei einer Navigation im Pin über `browser_navigate` oder
`browser_location_open` mit `destination: "current"` öffnet ein externes
Ziel einen normalen Tab im Herkunftsprofil. `destination: "new"` öffnet
einen Tab im aktiven Profil. Die [Navigationsregeln](BrowserInteraction.md#links-und-anmeldung)
gelten auch für Anmeldeseiten.

### Schließen mit Bestätigung

Wenn beim Schließen eines unbenannten Fensters Pins oder Tabs in anderen
Profilen verloren gingen, antworten `browser.tab.close` und
`browser.window.close` mit `confirmationRequired: true`. `window` nennt das
Fenster und `request` die einmalige ID der Rückfrage. `otherTabs` zählt
die Tabs mit anderem Herkunftsprofil, `pins` alle Pins des Fensters.
Die beiden Werte können dieselben Tabs enthalten. Alle Tabs sind noch offen.
Erneutes Schließen desselben Fensters liefert dieselbe offene Rückfrage.

Der Nutzer kann im Fenster entscheiden. Über CLI oder MCP verwendet ein
Client die ID aus `request` für `browser.window.resolve_close` bzw.
`browser_window_resolve_close`. `decision` ist `cancel` oder nach
ausdrücklicher Zustimmung `discard`. Bei geändertem Tab-Bestand, Änderungen an Pins,
Profilwechsel oder Benennung des Fensters verfällt die Rückfrage. Eine
bereits beantwortete ID ist ungültig.

### Kachelstatus im Browser

Ändert sich die Menge der Kacheln, sendet HyprMac eine lokale macOS-Mitteilung
ohne Fenstermetadaten. HyprBrowser liest daraufhin `desktop.status` über den
privaten Socket. `windows[].tiled` kennzeichnet ein aktiv gekacheltes Fenster.
Der Browser gleicht nur die eigene Prozess-ID (`pid`) und die aktuelle
WindowServer-Nummer (`number`) ab. Beide Werte sind flüchtig. Für Befehle
bleibt die jeweilige `id` maßgeblich. Bei fehlender Verbindung oder inaktivem
Tiling zeigt der Browser die native Titelleiste.

[HyprTerm](HyprTerm.md#das-erste-native-fenster) nutzt dafür dasselbe Modul
`HyprWindowing`. Alle Fenster teilen sich die Prozess-ID. Jedes Fenster
prüft zusätzlich seine eigene Fensternummer.

## Ein Befehl auf vier Wegen

| Zugang | Beispiel für denselben Auftrag |
| --- | --- |
| Lua, beim Drücken von ⌃⌥W | `bind("ctrl+alt+w", "workspace.focus", "development")` |
| CLI | `hyprmacctl workspace focus development` |
| MCP | Tool `workspace_focus` mit Argument `workspace` |
| IPC | Methode `workspace.focus` mit Parameter `workspace` |

Die CLI bietet strukturierte JSON-Ausgabe. Für Agenten sind explizite IDs und
Zielwerte wichtig. `window.set_floating` mit Fenster-ID und gewünschtem Wert
bleibt bei Wiederholung eindeutig. Ein Toggle für das gerade fokussierte
Fenster ist nur als interaktive Abkürzung sinnvoll.

`window.drop` erwartet `window` (ID oder `focused`), `x` und `y`. Die Zahlen
bezeichnen globale Punkte ab der linken oberen Ecke des Hauptmonitors,
wie in `windows[].frame`. Negative Werte sind erlaubt. CLI und MCP
verwenden `hyprmacctl window drop focused -200 400` bzw. `window_drop`.
Das Ziel folgt denselben [Regeln](Workspaces.md#direkte-manipulation)
wie das Loslassen der Maus. Ein frei platziertes Fenster wird bei einem
Befehl am Zielpunkt zentriert.

Bei aktivem Tiling liefert `desktop.status` (MCP `desktop_status`) unter
`nativeSpaces` je Monitor eine Liste regulärer Mission-Control-Schreibtische.
Jeder Eintrag enthält `id`, `uuid`, `active`, `workspace` und `layout`.
`displays` ordnet den aktuell nutzbaren Monitoren ihre sichtbaren Workspaces zu.
`windows[].nativeSpace` bezeichnet den zugeordneten Schreibtisch,
`onActiveSpace` dessen Aktivität. Ein auf dem aktiven Schreibtisch minimiertes
Fenster kann daher `onActiveSpace: true` melden. Ist die Zuordnung eines
bekannten Fensters uneindeutig, fehlt `nativeSpace` und `onActiveSpace` ist
`false`. Der Befehl `desktop.refresh` liest die Zuordnungen erneut ein.

Für die [SCStream-Auswahl](GettingStarted.md#scstream-pro-app) setzt
`animation.stream` mit `bundle` und `enabled` den gewünschten Zustand einer
App. Wiederholungen sind idempotent. CLI, MCP und Tastenbelegungen ändern
die laufende Sitzung. Beim erfolgreichen Reload ersetzt die Liste der
`stream("…")`-Deklarationen diese Auswahl. Ohne Deklaration ist sie leer.
`desktop.status` liefert die Auswahl und Zähler, keine Bilddaten.
`app.screen_permissions` öffnet die macOS-Einstellungen zur Bildschirmaufnahme.
Eine Freigabe kann nur der Benutzer dort erteilen.

### Workspace-Regeln

| CLI | IPC | MCP |
| --- | --- | --- |
| `hyprmacctl workspace set_rule chat portrait master` | `workspace.set_rule` | `workspace_set_rule` |
| `hyprmacctl workspace clear_rule chat` | `workspace.clear_rule` | `workspace_clear_rule` |
| `hyprmacctl workspace set_apps chat '2:com.example.a,com.example.b+com.example.c'` | `workspace.set_apps` | `workspace_set_apps` |
| `hyprmacctl workspace clear_apps chat` | `workspace.clear_apps` | `workspace_clear_apps` |

Alle Parameter sind Zeichenketten. `workspace.set_rule` erwartet `workspace`,
`monitor` (`main`, `portrait` oder eine Monitor-UUID) und `layout` (`dwindle`
oder `master`). Vorhandene Workspaces behalten ihr aktuelles Layout und
ihre [festen App-Plätze](Workspaces.md#feste-app-plätze).

`workspace.set_apps` ersetzt bei einer vorhandenen Regel die App-Liste.
Übergib `workspace` und `apps`. Ein Komma trennt Reihen und ein Pluszeichen
trennt Bundle-IDs innerhalb derselben Reihe. Eine Zahl vor dem Doppelpunkt
gewichtet die Reihe, Standard ist `1`. Für das [Lua-Beispiel](Lua.md#feste-app-plätze)
lautet der Wert `37:com.example.a,37:com.example.b,26:com.example.c+com.example.d`.
Bei einer ungültigen oder doppelt vergebenen Kennung bleibt die Regel erhalten.

Für den Vorrang gegenüber Fensterregeln zählt die Position von `workspace`
in Lua, auch wenn du die App-Liste erst später setzt, löschst oder ersetzt.
Eine mit `workspace.set_rule` neu angelegte Regel folgt allen Lua-Fensterregeln.

Beide Löschbefehle erwarten nur `workspace`. `workspace.clear_apps` entfernt
die App-Plätze und behält die Monitorbindung. `workspace.clear_rule` entfernt
die ganze Regel. Der Workspace bleibt am aktuellen Ort.

Alle vier Aktionen gelten bis zum nächsten erfolgreichen Lua-Reload oder
App-Neustart. Bei pausiertem Tiling, während einer Geste oder bei einem
Monitorwechsel wartet die [Platzierung](Workspaces.md#monitorregeln)
auf den nächsten stabilen Abgleich.

`desktop.status` meldet die zuletzt bestätigte Hauptmonitor-UUID in
`primaryDisplay` und die Regeln nach Workspace-Name in `workspaceRules`.
Jeder Eintrag enthält `monitor`, `initialLayout` und `pending`. Bei festen
App-Plätzen enthält `apps` pro Reihe eine Liste von Bundle-IDs, auch bei
einer einzelnen App. `weights` enthält die Gewichte in derselben Reihenfolge.
Beide Felder beschreiben die Regel unabhängig von der aktuellen Belegung. `display`
gibt die tatsächliche Zuordnung an, sofern vorhanden. Bei stabilem aktivem
Tiling zeigt `targetDisplay` das aufgelöste Ziel und `fallback`, ob der
Hauptmonitor einspringt. `pending` ist wahr, wenn die Zuordnung aussteht
oder derzeit kein bestätigtes Ziel vorliegt. Ob die einzelnen Fenster ihren
Rahmen erreicht haben, steht separat in `windows[].atTarget`.

### Workspace-Navigation

Die drei Befehle verwenden den aktiven Monitor und dessen aktuellen
macOS-Schreibtisch. Sie haben keine Argumente. Sie legen keine Workspaces
an und fordern keinen Wechsel in Mission Control an.

| CLI | IPC und Lua | MCP |
| --- | --- | --- |
| `hyprmacctl workspace next` | `workspace.next` | `workspace_next` |
| `hyprmacctl workspace previous` | `workspace.previous` | `workspace_previous` |
| `hyprmacctl workspace last` | `workspace.last` | `workspace_last` |

`desktop.status` liefert unter `workspaceNavigation` die aktuell erreichbaren
Zielnamen, zum Beispiel `{"next":"10","previous":"1","last":"leer"}`.
Bei fehlendem Ziel entfällt der jeweilige Schlüssel. Während einer Pause
oder eines Monitorabgleichs ist das Objekt leer.

`next` und `previous` durchlaufen [belegte Workspaces](Workspaces.md#navigation-auf-dem-aktuellen-schreibtisch)
im Kreis. `last` berücksichtigt auch den zuletzt verlassenen leeren Workspace.
Fehlt ein Ziel, wird der Befehl bei aktivem Tiling ohne Fokuswechsel angenommen.
Die drei Namen bleiben für `workspace.focus` frei. Mit
`hyprmacctl workspace focus last` öffnest du den Workspace namens `last`.

### Globale Suche

Die [Suche](GettingStarted.md#globale-suche) führt nur Befehle aus, die auch
CLI und MCP kennen.

| CLI | MCP | Wirkung |
| --- | --- | --- |
| `launcher show` | `launcher_show` | Öffnet die Suche oder schließt sie wieder. |
| `launcher list` | `launcher_list` | Liefert `entries` mit `kind`, `title` und den Befehlen in `steps`. |
| `window activate <ID>` | `window_activate` mit `window` | Holt ein beliebiges offenes Fenster nach vorn. |
| `action run Calendar` | `action_run` mit `name` | Führt eine [Lua-Aktion](Lua.md#aktionen-für-die-suche) aus. |
| `app open com.apple.mail` | `app_open` mit `bundle` | Öffnet eine installierte App. |

`launcher.list` enthält private Fenstertitel. `desktop.status` gibt sie nicht
aus. Browser-Tabs fehlen in der Liste, dafür gibt es `browser.tab.search`.
`window.activate` braucht im Gegensatz zu `window.focus` kein aktives Tiling.
Verwende IDs aus `launcher.list` oder `desktop.status`.

### Navigation per Richtung

`desktop.status` meldet die fokussierte Fenster-ID unter `focused`.
`window.focus` akzeptiert neben einer ID und `next` die Richtungen
`left`, `right`, `up` und `down`. In der gewählten Richtung zählt die
nächste überlappende Kante. Bei gleichem Abstand gewinnt das Fenster,
dessen Mitte näher an der Achse des Ausgangsfensters liegt. Am Rand
springt der Fokus nicht auf die Gegenseite.

| CLI | MCP | Argumente |
| --- | --- | --- |
| `hyprmacctl window focus left` | `window_focus` | `window` |
| `hyprmacctl window swap focused up` | `window_swap` | `window`, `direction` |
| `hyprmacctl window move_monitor focused right` | `window_move_monitor` | `window`, `direction` |
| `hyprmacctl window resize_step focused down 40` | `window_resize_step` | `window`, `direction`, `points` |

`points` ist eine ganze Zahl ab zwei Punkten. Die Richtung legt das
Vorzeichen fest. Beim Tauschen verändert sich nur das aktive Layout.
Der Monitorwechsel nutzt den sichtbaren Workspace des Zielmonitors.

### Temporäres Maximieren

`hyprmacctl window maximize focused toggle` und das MCP-Tool `window_maximize`
verwenden dieselben Argumente. `window` ist eine sichtbare Fenster-ID oder
`focused`. `mode` akzeptiert `on`, `off` und `toggle`. Ein gezieltes `off`
für ein anderes Fenster lässt die aktuelle Vergrößerung unverändert.
`desktop.status` meldet pro Fenster `maximized`. Die Vergrößerung bleibt
aus dem gespeicherten Layout heraus. Ein Fokuswechsel innerhalb desselben
Workspaces oder ein erneutes Umschalten stellt die Kacheln wieder her.

### Größenänderungen und Schreibtischrand

`animation.live_resize` verwendet dieselben Argumente wie `animation.stream`.
Die Allowlist für direkten AX-Zugriff schließt die betreffende App von der
Bildschirmaufnahme aus. `desktop.reveal` mit `mode` gleich `on`, `off` oder
`toggle` steuert die temporäre Verkleinerung der Arbeitsfläche auf dem
Hauptmonitor. Die Statusfelder heißen `liveResizeApps` und `desktopEdge`.

### Tiling-Vorschau

`desktop.preview` nimmt `enabled` als booleschen Wert an. Die Einstellung
gilt bis zum nächsten erfolgreichen Reload. Der Status meldet sie unter
`dragPreview`. Während einer Geste enthält `drag` die ID des gegriffenen
Fensters, die Aktion (`kind` gleich `drop` oder `resize`), die berechneten
Zielrechtecke (`frames`), die direkt angepassten Nachbarn (`live`) und die
Zahl der sichtbaren Vorschaufenster (`panels`). Die Koordinaten haben die
Form `[x, y, Breite, Höhe]` in globalen Punkten.

## Transport und Ergebnisse

Das Swift-Modul [HyprIPC](../Sources/HyprIPC) bündelt den lokalen Transport.
Jeder Server akzeptiert nur die für ihn registrierten Methoden. Eine Verbindung
transportiert eine Zeile [JSON-RPC 2.0](https://www.jsonrpc.org/specification)
und höchstens eine Antwort. Eine Notification hat keine Antwort.
Ereignisabonnements auf derselben Verbindung sind ein späterer Ausbau.

Desktop, Browser, Diktat und Bühne verwenden `control.sock` unter
`~/.hyprmac`, `~/.hyprbrowser`, `~/.hyprvoice` und `~/.hypravatar`.
HyprTerm verwendet `/private/tmp/hyprterm-<UID>-<PID>/control.sock`.
Jeder Prozess sperrt sein eigenes Verzeichnis. Dieses gehört dem aktuellen
Benutzer und lässt keine Gruppen- oder Fremdzugriffe zu. Der Socket hat Modus
`0600`. Der Server prüft die Benutzer-ID des Clients. Das unterscheidet
keine verschiedenen Programme desselben Benutzers.

`LocalServer.stop()` gibt den Socket und die Verzeichnissperre vor der
Rückkehr frei. Ein neuer Server kann denselben Pfad sofort übernehmen.
Wiederholtes Stoppen lässt den neuen Besitzer unberührt. Bereits
angenommene Anfragen dürfen ihre Antwort auf der bestehenden Verbindung
abschließen. Der Server wartet beim Stoppen nur auf die Freigabe des
Endpunkts, damit der Hauptthread für diese Antworten verfügbar bleibt.

Der MCP-Adapter spricht über [stdio](https://modelcontextprotocol.io/specification/latest/basic/transports)
mit dem Agenten und übersetzt [MCP-Tools](https://modelcontextprotocol.io/specification/latest/server/tools)
in die jeweilige Command API. Ein offener Netzwerkport ist nicht erforderlich.

Bei länger laufenden Aktionen bestätigt die Antwort nur die Annahme. Wie es
weitergeht, zeigt der Statusbefehl der jeweiligen App, bei Fenstern
`desktop.status` und bei einem Film `avatar.status`. HyprMac meldet Änderungen
außerdem über `events.since`. Eine Option `--wait`, die bis zum Abschluss
wartet, ist geplant.

## Berechtigungen

Nur Programme deines Benutzerkontos erreichen die [Sockets](#transport-und-ergebnisse).
Zwischen diesen Programmen unterscheiden die Server nicht. Verbinde deshalb
nur MCP-Clients, denen du vertraust. Eigene Rechte pro MCP-Client sind geplant.
Ein Filter im MCP-Adapter allein würde die IPC-Server nicht schützen.

## Lua und Live Reload

Beim Laden wertet HyprMac die Datei in einer neuen Lua-Umgebung aus und
sammelt Deklarationen. Der Lader prüft unter anderem die Namen und Argumente
der [Befehle für `bind`](Lua.md#befehle-für-bind). Bei aktivem Tiling müssen
sich auch alle Kürzel registrieren lassen, bevor HyprMac die vorherige
Konfiguration ersetzt. Fehler meldet `desktop.status` unter `configError`.

Die aktuelle Version unterstützt die [Lua-Funktionen](Lua.md#verfügbares-lua)
für Einstellungen, Kürzel, Aktionen und Regeln. Workspace-Vorlagen, Event-Handler
und eigene Layouts sind Ideen für spätere Versionen. Ein allgemeiner
IPC-Befehl zur Ausführung beliebigen Lua-Codes ist nicht vorgesehen.
