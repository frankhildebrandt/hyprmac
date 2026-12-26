# Diktieren mit HyprVoice

Setze den Cursor in ein Textfeld. Halte die **rechte Wahltaste (⌥)** gedrückt,
sprich und lass sie zum Einfügen los. Während du sprichst, erscheinen die letzten
Zeilen direkt am Eingabefeld. Die Welle folgt der Lautstärke. Mit **×** verwirfst
du das Diktat. Das Kürzel gilt nach Aktivierung der Vorlage.

HyprVoice läuft in der Menüleiste auf Apple Silicon ab macOS 26.
[HyprMac](GettingStarted.md), [HyprBrowser](BrowserGettingStarted.md),
[HyprTerm](HyprTerm.md) und [HyprAvatar](HyprAvatar.md) kannst du unabhängig davon bauen und verwenden.

## Bauen und starten

Ziehe `HyprVoice.app` aus der
[gemeinsamen DMG](https://github.com/frankhildebrandt/hyprmac/releases/latest) nach **Programme**.
Die App bringt LuaJIT und die lokale Erkennung mit. Sprachmodelle richtest du
in den Einstellungen ein. In `Extras` liegen `voice.lua` und `hyprmacctl`.
Über das Menüleistensymbol kannst du [nach Updates suchen und tägliche Prüfungen einschalten](GettingStarted.md#updates-mit-sparkle).

### Eigener Build von HyprVoice

Du brauchst Xcode mit dem macOS-26-SDK, Swift ab 6.2, XcodeGen und für die
Lua-Datei LuaJIT unter `/opt/homebrew/opt/luajit/bin/luajit`.
Führe im [Projekt](https://github.com/frankhildebrandt/hyprmac) den Build aus.
Der erste Build lädt die statische arm64-Bibliothek von
[sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v2.0.4),
den passenden C-Header und Lizenztexte. Er prüft ihre SHA-256-Werte und
baut den lokalen Sprachhelfer. Das App-Archiv enthält keine Modellgewichte.

```sh
brew install xcodegen luajit
bash scripts/build.sh HyprVoice
```

Entpacke `.build/HyprVoice-arm64.zip` und ziehe `HyprVoice.app` nach
**Programme**. Das Archiv enthält auch `hyprmacctl`, die Anleitung und
`voice.lua`.

### Erster Start

Öffne HyprVoice. Der erste Start zeigt die Einstellungen.

1. Wähle **Vorlage verwenden**. HyprVoice prüft die [Vorlage](../Examples/voice.lua)
   und legt `~/.config/hyprvoice/config.lua` nur an, wenn die Datei fehlt.
   Ohne aktives `bind(...)` bleibt die Tastatur frei.
2. Erlaube HyprVoice den Zugriff auf das **Mikrofon**. Steht neben
   **Bedienungshilfen** „Kürzel und Einfügen über HyprMac“, genügt die
   bestehende Freigabe für HyprMac. Sonst erlaube HyprVoice den Zugriff unter
   **Systemeinstellungen → Datenschutz & Sicherheit → Bedienungshilfen**.
   Starte HyprVoice nach der Freigabe bei Bedarf erneut.
3. Prüfe unter **Modelle** die **Lokale Vorschau**. **Einrichten** kann das
   passende Apple-Sprachmodell herunterladen. Bei **Bereit** kannst du diktieren.
4. Öffne zum Beispiel ein leeres TextEdit-Dokument und diktiere „Hallo neue
   Zeile bis morgen“. Die Vorlage wandelt „neue Zeile“ nur in Mail um.
   Über das Wellensymbol erreichst du die Einstellungen und kannst ein Diktat
   auch ohne Tastenkürzel starten, einfügen oder abbrechen.

## Bedienungshilfen über HyprMac

Hat HyprVoice eine eigene Freigabe, verwendet es diese. Sonst verbindet es sich
mit dem laufenden HyprMac, auch wenn du HyprMac erst später öffnest. Dafür
müssen beide Apps mit derselben Apple-Team-ID und Hardened Runtime signiert
sein. Bei Ad-hoc-Builds braucht HyprVoice eine eigene Freigabe.

HyprMac erkennt bei aktiver Lua-Belegung die rechte Wahltaste und merkt sich
das Eingabefeld für ein Diktat. HyprVoice erhält die Ziel-App sowie die
Position der Schreibmarke und die Fenstermaße, soweit die App sie meldet.
HyprMac erhält kein Audio. Zum Einfügen sendet HyprVoice den
fertigen Text über einen privaten lokalen Kanal an HyprMac. HyprMac prüft
Fenster, Feld und Auswahl erneut und fügt den Text auch dann
[in das ursprüngliche Feld](#das-diktat-bleibt-bei-seinem-feld) ein, wenn inzwischen
ein anderes Fenster den Fokus hat. Sonst bietet HyprVoice **Kopieren** an.
Beendest du HyprMac während der Aufnahme, bricht sie ab.

## Tastatur und Vorschau

`rightalt` wartet 160 Millisekunden. Eine weitere Taste bricht den Versuch
ab, damit du weiterhin Sonderzeichen tippen kannst. HyprVoice unterdrückt die
Tastenereignisse der Wahltaste nicht. Für ein anderes Kürzel ersetze das
`bind` in der persönlichen Datei. Pro Konfiguration ist eine Belegung für
`voice.hold` möglich.

```lua
bind("ctrl+alt+v", "voice.hold")
bind("ctrl+alt+x", "voice.cancel")
```

Beim Diktieren siehst du oben die Aufnahmezeit und den Verlauf deiner
Stimme. Sobald die Erkennung erste Wörter liefert, erscheint darunter ein
eigenes Textfenster. Es wächst bis auf drei Zeilen. Neue Wörter erscheinen
Zeichen für Zeichen. Ältere Zeilen gleiten nach oben und verblassen.
Korrigiert die Erkennung ein Wort, erscheint die Korrektur sofort.

Beim Loslassen hält die Uhr an. Während HyprVoice den Text verarbeitet,
leuchten anstelle der Welle drei Punkte nacheinander auf. Mit
**Bewegung reduzieren** bleiben sie gleichmäßig hell.

Das Textfenster lässt Klicks durch. Die Anzeige darüber nimmt sie nur an,
solange du dort einen [Modus](#modi-für-den-fertigen-text) wählen kannst.
Beide passen sich dem Platz am Eingabefeld an und lassen die Schreibmarke nach Möglichkeit frei. Meldet
die App nur die Größe und Position ihres Fensters, erscheinen beide Anzeigen
bei genügend Platz unten mittig in diesem Fenster. Das durchscheinende
macOS-Material greift die Farben im Hintergrund auf.
Dafür braucht HyprVoice keine Bildschirmaufnahme. **Transparenz reduzieren**
macht die Flächen deckend. Mit **Bewegung reduzieren** erscheinen die Wörter
direkt und die Pegelanzeige reagiert ohne seitliche Bewegung.

Für Ziel-App, Sprache und Modell halte den Mauszeiger über das
HyprVoice-Symbol in der Menüleiste. Dort kannst du auch **Einfügen** oder
**Abbrechen** wählen. Rückfragen, Fehler und **Kopieren** erscheinen bei
Bedarf in einem bedienbaren Fenster.

Ein Diktat endet nach spätestens fünf Minuten. Bei Erreichen der Zeitgrenze
verwirft HyprVoice die Aufnahme.

Enthält das Endergebnis Steuerzeichen, fügt HyprVoice es nicht ein und
meldet einen Fehler. Tabulatoren werden zu Leerzeichen.

Bei Stille oder einem leeren Endergebnis schließt sich das Overlay nach
dem Loslassen von selbst. Auch vorläufige Wörter verschwinden. Das Textfeld
und die Zwischenablage bleiben unverändert. Leere Audiopakete am Anfang
oder Ende sind unkritisch.

Bricht der Audioeingang ab oder kommen unvollständige Pakete an, öffnet
HyprVoice ihn während der Aufnahme im Hintergrund bis zu zweimal neu.
Erst nach drei fehlgeschlagenen Versuchen erscheint eine Fehlermeldung.
Eine fehlende Mikrofonfreigabe meldet HyprVoice sofort.

Das Diktat behält die bisherigen Wörter, das Modell und die ursprüngliche
Zeitgrenze. Sobald wieder Ton ankommt, fügt HyprVoice das Ergebnis beim
Loslassen wie gewohnt ein. Wörter aus der kurzen Unterbrechung können fehlen.
Lässt du vorher los, endet der Versuch ohne Einfügen. Auch bei
`openai-live` bleibt es bei einer Verbindung. Bereits übertragenes Audio
wird nicht erneut gesendet.

Die Vorschau nutzt standardmäßig [Apples lokale Spracherkennung](https://developer.apple.com/videos/play/wwdc2025/277/).
Für Whisper, Parakeet, eigene Programme, `openai` und beide Groq-Modelle ist sie optional.
Ohne passendes Apple-Modell erscheint bei ihnen erst der fertige Text.
Bei `openai-live` kommen Vorschau und Endtext direkt von OpenAI.
Einzelne Wörter können sich bis zum Loslassen noch ändern.

## Aktivierungswort

Mit **„Hey Computer“** beginnst du ein Diktat, ohne eine Taste zu halten. Das
Aktivierungswort ist aus, bis du es unter **Einstellungen → Diktat** oder in Lua
einschaltest. In Lua kannst du auch eigene Worte festlegen.

```lua
option("activation", "Hey Axo")
```

`"on"` steht für „Hey Computer“, `"off"` schaltet das Aktivierungswort aus.

Sag „Hey Computer“, warte kurz auf die Anzeige und sprich dann. Der Text landet
in dem Feld, das in diesem Moment den Fokus hat. Zwei Sekunden Pause beenden das
Diktat. Sagst du sechs Sekunden lang nichts, verwirft HyprVoice es.

- HyprVoice lässt das Mikrofon dafür offen. macOS zeigt so lange den orangefarbenen Punkt.
- Ein kleines Modell in der App hört auf dem Mac mit. Bis zum Aktivierungswort
  wird kein Ton gespeichert oder gesendet. Danach gilt das Modell deiner
  Einstellungen, bei `openai` oder Groq also die Cloud.
- Während eines Diktats, im Ruhezustand und bei ausgeschaltetem Bildschirm hört
  HyprVoice nicht mit.
- Ist ein Bluetooth-Mikrofon ausgewählt, bleibt das Aktivierungswort aus. Ein offenes
  Mikrofon würde den Klang der Kopfhörer sonst die ganze Zeit verschlechtern.

### Eigenes Aktivierungswort

Nimm zwei bis vier Wörter mit zusammen mindestens sechs Buchstaben, ohne Ziffern
und Satzzeichen. Umlaute und ß sind erlaubt. Einzelne oder sehr kurze Wörter lehnt
HyprVoice ab, weil sie im normalen Gespräch ein Diktat starten würden.

Nicht jedes Wort klappt gleich gut. Das Modell kennt nur englische Laute, und
HyprVoice leitet sie aus der Schreibweise ab. So oft verstand es neun
synthetische deutsche Stimmen:

| Aktivierungswort | Erkannt |
| --- | --- |
| Hey Computer | 7 bis 8 von 9 |
| Hey Axo | 4 bis 7 von 9 |
| Hey Jarvis | 2 von 9 |
| Hey Hyper | 1 von 9 |

In gut neun Minuten vorgelesenem Text gab es dabei keinen Fehlalarm. Ähnlich
klingende Anreden können HyprVoice aber auslösen, bei „Hey Axo“ zum Beispiel
„Hey Axel“ oder „Hey, exakt so“. Deine Stimme
kann besser oder schlechter abschneiden, probiere es also aus. Reagiert HyprVoice
selten, schreib das Wort so, wie du es sprichst, oder nimm eines mit deutlichen
Mitlauten wie K, P, T oder X. Laute Umgebungen und Stimmen aus Lautsprechern
können das Aktivierungswort auslösen oder stören.

## Temporäre Einstellungen

Wähle im Menü **Einstellungen → Diktat**. Du kannst Sprachmodell, gesprochene
Sprache, Satzschlusspunkt, Modus, Aktivierungswort und App-Sprache unabhängig voneinander ändern.
Jede Auswahl hat ab dem nächsten Diktat Vorrang vor den Lua-Regeln aller Apps.
Die übrigen Regeln bleiben erhalten. Änderungen in Lua werden weiter geladen.
**Zurück zu Lua** oder Beenden verwirft die Auswahl. Die Datei selbst bleibt
unverändert, heruntergeladene Modelle und persönliche Wörter bleiben erhalten.

## Musik und Videos während der Aufnahme

Unter **Einstellungen → Audio** wählst du, was während des Diktats mit der
Wiedergabe passiert. Die Auswahl gilt bis **Zurück zu Lua** oder zum Beenden.
In `~/.config/hyprvoice/config.lua` kannst du den Standard und Ausnahmen für
die App festlegen, in die du diktierst.

```lua
option("playback", "lower")
option("playback_volume", 0.4)
app("com.example.editor", { playback = "pause" })
app("com.example.chat", { playback = "lower", playback_volume = 0.2 })
app("com.example.call", { playback = "off" })
```

- **Leiser** (`lower`) dämpft die Wiedergabe auf dem aktuellen Ausgabegerät
  standardmäßig auf 40 % des bisherigen Pegels. `playback_volume` reicht von
  `0` bis `1`. Die private Dämpfungsfunktion von Core Audio lässt den
  Lautstärkeregler unverändert und funktioniert auch an USB-Ausgängen mit
  festem Pegel. Beim Loslassen, Abbrechen oder Scheitern der Aufnahme hebt
  HyprVoice die Dämpfung wieder auf. Falls Core Audio die Dämpfung ablehnt,
  verwendet HyprVoice einen verfügbaren Lautstärkeregler und stellt dessen
  Wert nur wieder her, wenn du ihn inzwischen unverändert gelassen hast.
- **Pausieren** (`pause`) nutzt die Mediensteuerung des Mac, etwa für Spotify
  oder ein Browser-Video. Die private macOS-Schnittstelle kann den Player
  oder seinen Status verbergen. Dann greift **Leiser** mit dem eingestellten
  Wert. Bereits pausierte Player bleiben pausiert. Nach einem eigenen
  Pause-Befehl fordert HyprVoice die Fortsetzung nur an, wenn macOS denselben
  Player-Prozess noch als pausiert meldet. Bei unklarem Status nach der
  Aufnahme kannst du selbst fortsetzen.
- **Aus** (`off`) lässt Lautstärke und Wiedergabe in Ruhe.

Ergänze die Felder bei vorhandenen App-Regeln im selben `app(...)`-Aufruf.

## Regeln pro App

Änderungen an der Lua-Datei gelten ab dem nächsten Diktat. Fehler lassen die
letzte gültige Konfiguration aktiv. Das Menü, die Einstellungen und
`hyprmacctl voice reload` nennen dann Zeile und Grund, etwa
`config.lua:12: Unknown voice option`. Den Lua-Quelltext und Werte daraus
zeigen sie nie, weil dort Schlüssel stehen können. `locale` wählt die gesprochene Sprache.
`language` betrifft nur die Oberfläche. Ohne Vorgabe folgt sie macOS und
verwendet Englisch, wenn keine angebotene Sprache passt.

```lua
bind("rightalt", "voice.hold")
option("locale", "de-DE")
option("model", "apple")
option("punctuation", "keep")
word("*", "HyprVoice", {"Hyper Voice", "Hyper-Voice", "HyperVoice"})

app("com.apple.mail", { newline = "neue Zeile", punctuation = "sentence" })
app("com.apple.dt.Xcode", { locale = "en-US", punctuation = "trim" })
replace("com.apple.dt.Xcode", "Swift U I", "SwiftUI")
app("com.apple.MobileSMS", { punctuation = "trim" })
```

`app` verwendet die exakte Bundle-ID und erbt alle nicht genannten Werte.
Eine Regel pro App genügt. Die ID von Mail findest du zum Beispiel mit
`osascript -e 'id of app "Mail"'`. Die Verarbeitung des fertigen Textes
erfolgt auf dem Mac.

- `replace` ersetzt ganze Begriffe lokal und unabhängig von der Großschreibung.
  `"*"` gilt überall, sonst ist die exakte Bundle-ID nötig. Muster wie
  `"com.example.*"` meldet HyprVoice als Fehler. Bei gleichem Begriff gewinnt die Regel der App.
  Beginnen mehrere Begriffe an derselben Stelle, gilt der längste.
  Jede Ersetzung gilt einmal für den gesprochenen Text. So bleibt „VS Code“
  als Ersatz für „Visual Studio Code“ auch bei einer eigenen Regel für „Code“ erhalten.
- `newline` ersetzt die gesprochene Wortfolge durch einen Zeilenumbruch.
- `punctuation` lässt mit `keep` die Satzzeichen stehen. `trim` entfernt einen
  einzelnen Punkt am Ende. `sentence` ergänzt einen Punkt nach einem Buchstaben
  oder einer Zahl.
- `option("language", "de")` wählt die Oberfläche. Möglich sind `de`, `en`,
  `fr`, `es` und `it`.

## Persönliches Wörterbuch

Öffne **Einstellungen → Wörterbuch → Wort hinzufügen**. Trage unter
**Gewünschte Schreibweise** etwa `HyprVoice` ein. Jede Erkennungsvariante
kommt in eine eigene Zeile. Wähle **Alle Apps** oder **Eine App** mit der
genauen Bundle-ID, etwa `com.apple.mail`. Speichere den Eintrag. Über
**Wort bearbeiten** kannst du ihn später ändern oder löschen. Die Suche
findet auch Varianten und Bundle-IDs.

Persönliche Einträge bleiben nach einem Neustart und bei **Zurück zu Lua**
erhalten. HyprVoice speichert sie atomar in `~/.hyprvoice/dictionary.json`
als unverschlüsseltes JSON nur für deinen Benutzer (`0600`, maximal 1 MiB).
Die Lua-Datei bleibt unangetastet. Über **Persönliche Kopie** übernimmst du
eine Lua-Regel ohne ihre Cloud-Freigabe.

Du kannst dieselben Regeln in `~/.config/hyprvoice/config.lua` pflegen.

```lua
word("*", "HyprVoice", {"Hyper Voice", "Hyper-Voice", "HyperVoice"})
word("com.apple.mail", "GitHub")
word("com.example.editor", "CodeKit", {"Code Kit"}, {cloud=true, favorite=true})
```

Bei jedem Modell korrigiert HyprVoice den fertigen Text auf dem Mac, nach
der optionalen ChatGPT-Korrektur. Auch ohne Varianten wird etwa `github` in
Mail zu `GitHub`. Es zählen nur ganze Wörter und Wortfolgen, unabhängig von
der Großschreibung. `Hyper Voices` bleibt unverändert. Beginnen mehrere
Treffer an derselben Stelle, gewinnt die längste Wortfolge. Das Ergebnis
wird nicht erneut ersetzt.

1. Regeln der Ziel-App haben Vorrang vor `"*"`. Im selben Bereich gelten
   zuerst persönliche Einträge, dann `word` in Lua, dann `replace`.
2. Belegt eine stärkere Regel die Zielschreibweise, entfällt der schwächere
   Eintrag samt Varianten. Überschneidet sich nur eine Variante, bleiben
   die übrigen Varianten nutzbar. In beiden Fällen entfällt die schwächere
   Freigabe. Löschen oder Ändern kann frühere Freigaben wieder aktivieren.
3. Innerhalb derselben Quelle und desselben Bereichs darf eine Wortfolge
   nur zu einem Wörterbucheintrag gehören. Schreibweisen und Varianten
   dürfen je bis zu 128 Zeichen und 512 UTF-8-Bytes lang sein. Leerzeichen
   am Rand, Zeilenumbrüche und Steuerzeichen sind unzulässig.

### Einzelne Schreibweisen freigeben

Die Cloud-Freigabe ist standardmäßig aus. **Der gewählte Cloud-Sprachanbieter
kann eine freigegebene Schreibweise auch dann erhalten, wenn du sie nicht
aussprichst.** Aktiviere die Freigabe deshalb einzeln im Editor oder mit
`{cloud=true}` in Lua. Nur die booleschen Werte `true` und `false` sind
zulässig. Ohne Varianten verwende `word("*", "CodeKit", {}, {cloud=true})`.
Ein Wechsel der Schreibweise oder der Ziel-App im Editor schaltet die
Freigabe aus. Die Freigabe selbst wählt kein Cloud-Modell aus.

- GPT-Transcribe erhält passende Schreibweisen als `keywords[]`,
  GPT-Live-Transcribe als `transcription.keywords` nach erneuter Zielprüfung
  beim Sitzungsaufbau. OpenAI bekommt keine Hinweise mit `<`, `>`, CR oder LF.
- Groq Whisper Large V3 und Turbo erhalten einen `prompt` mit ganzen
  Schreibweisen. Einschließlich der Trennzeichen gelten höchstens 224
  UTF-8-Bytes. Was nicht mehr hineinpasst, bleibt lokal.

HyprVoice gibt weder Varianten noch `replace`-Regeln oder App-IDs als
Hinweise weiter. ChatGPT erhält keine Wörterbuchliste. Wörter, die bereits
im Transkript stehen, können bei aktivierter Textkorrektur darin vorkommen.

Beide Dateien werden automatisch neu geladen. Ein laufendes Diktat behält
seine lokalen Regeln und Favoriten. Neue Freigaben gelten erst beim nächsten Diktat.
Vor dem Versand prüft HyprVoice bestehende Freigaben erneut. Bereits
übermittelte Hinweise lassen sich nicht zurückholen. Bei einer fehlerhaften
Datei bleiben die letzten gültigen lokalen Regeln aktiv und Cloud-Hinweise
pausieren. Eine fehlerhafte Wörterbuchdatei wird nicht überschrieben.

### Welche Wörter Groq zuerst erhält

**Favorit für Groq** im Wörterbuch und `favorite=true` in Lua erhöhen die
Priorität einer Schreibweise. Die Cloud-Freigabe bleibt davon unabhängig.
HyprVoice sortiert nur die weiterhin freigegebenen Einträge auf dem Mac.
Bei Gleichstand entscheidet jeweils das nächste Kriterium.

1. Schreibweise oder Variante kommt als ganzes Wort oder als Wortfolge im
   für die Cloud freigegebenen Text vor dem Cursor vor. Ein möglicherweise
   angeschnittener Treffer am Anfang des Ausschnitts zählt nicht.
2. Eintrag für die Ziel-App vor einem Eintrag für alle Apps.
3. Favoriten vor anderen Einträgen.
4. Häufigere Verwendung in dieser App, dann die bisherige Reihenfolge.

Für Feldtreffer und Wortzähler gewinnt an jeder Stelle die längste passende
Wortfolge. Ist etwa „Voice“ als Variante von „HyprVoice“ freigegeben und
„Voice Memos“ ein lokaler Eintrag, erhöht „Voice Memos“ weder den Rang
noch den Zähler von „HyprVoice“.

Bis zu 96 der 224 UTF-8-Bytes bleiben für das jüngste Satzende frei.
Ungenutzten Platz können die Wörter oder der Textausschnitt übernehmen.
Zu lange Einträge werden übersprungen. Nur Groq nutzt diese Reihenfolge.

Nach erfolgreichem Einfügen zählt HyprVoice jede freigegebene Schreibweise
im eingefügten Text höchstens einmal pro Diktat und App, unabhängig vom
Erkennungsmodell. Feldtext, Vorschau, Abbruch, Zeitüberschreitung und
manuelles Kopieren zählen nicht. `~/.hyprvoice/word-usage.json` enthält
höchstens 4096 Zähler mit SHA-256-Prüfsummen für App und Wörterbuchregel
(`0600` im Verzeichnis `0700`). Die Prüfsummen sind keine Verschlüsselung.
Die Datei enthält keine Diktate, Ausschnitte oder Zeitstempel. Bei 4096
Zählern steigen bestehende Zähler weiter. Neue kommen erst hinzu, wenn
wieder Platz frei ist.

Beim Laden gültiger Regeln entfernt HyprVoice nicht mehr freigegebene
Einträge aus der Statistik. Änderst du die Varianten eines Eintrags, beginnt
seine Zählung von vorn. Ein Wechsel des Favoritenstatus behält die Zähler
bei. Fehlerhafte Zählerdateien werden ignoriert.
Unter **Einstellungen → Wörterbuch → Wortzähler zurücksetzen** kannst du
alle Zähler löschen. Bestätige das Löschen am Mac. Favoriten und Freigaben
bleiben erhalten. Schon laufende Diktate zählen nach dem Löschen nicht mit.

## Text vor dem Cursor

Unter **Einstellungen → Diktat → Feldkontext** wählst du eine App aus
oder trägst ihre Bundle-ID ein. Unter **App-Regeln** findest du bereits
eingerichtete Apps. Wähle eine Regel und bestätige sie. Sie gilt für die
**gesamte App**, bei Browsern also für alle Websites und Profile.

- **Nur lokal** ist die Voreinstellung. **Apple Diktat** leitet aus dem
  Text vor dem Cursor mögliche Namen und Fachbegriffe wie SwiftUI ab.
  Deine Wörterbucheinträge haben Vorrang. Das bisherige Modell **Apple**
  sowie Whisper, Parakeet und eigene Programme erhalten keinen Feldtext.
- **Cloud erlauben** gibt zusätzlich den Textausschnitt für die gewählte
  Cloud-Spracherkennung frei. Der Ausschnitt kann auch Namen enthalten,
  die du im Wörterbuch nur für lokale Korrekturen eingetragen hast. Die
  Wörterbuchfreigabe allein erlaubt keinen Zugriff auf den Feldtext.
- **Aus** überspringt das Lesen. Dein Wörterbuch bleibt aktiv.
- **Lua** entfernt die gespeicherte Regel für diese App. Dann gilt wieder
  die Lua-Regel, die ebenfalls Cloud-Zugriff erlauben kann.

HyprVoice speichert die App-Regeln in `~/.hyprvoice/field-context.json`
und lässt die Lua-Datei unverändert. Eine gespeicherte Regel hat Vorrang,
auch nach einem Neustart oder **Zurück zu Lua** bei den temporären
Einstellungen. Ohne gespeicherte Regel kannst du den Kontext so steuern.
Fasse alle Optionen einer App in einem einzigen `app(...)`-Aufruf zusammen.

```lua
option("context", "local")
app("com.example.editor", { model = "apple-dictation", context = "local" })
app("com.example.chat", { model = "openai", context = "cloud" })
app("com.example.private", { context = "off" })
```

Ist `~/.hyprvoice/field-context.json` beschädigt oder für andere Benutzer
lesbar, bleibt der Feldkontext in allen Apps aus. Das Menüleistensymbol zeigt dann ein Warndreieck.

Für `option("context", ...)` sind nur `"off"` und `"local"` erlaubt.
`"cloud"` erfordert eine einzelne Bundle-ID. HyprVoice wählt dadurch
kein anderes Modell aus. Wechselst du später zu einem Cloud-Modell,
gelten vorhandene Freigaben auch für den neuen Anbieter. Beim Modellwechsel
erinnert HyprVoice dich daran.

HyprVoice fragt höchstens einmal pro Diktat die letzten 500 UTF-16-Einheiten
vor dem Cursor ab. Ein Emoji kann mehrere Einheiten belegen. Übernimmt
HyprMac den Feldzugriff, liefert er genau diesen Ausschnitt über die private
Verbindung. Mit einer älteren HyprMac-Version bleibt die Einfügung möglich,
der Ausschnitt entfällt. Bei einer Auswahl, einem geschützten Feld,
unklarem Fokus, fehlender Bereichsabfrage oder zu langsamer Antwort läuft
das Diktat ohne Kontext weiter. Bei voller Ausschnittlänge ignoriert Apple
Diktat ein möglicherweise angeschnittenes erstes Wort. HyprVoice speichert den
Ausschnitt nicht und gibt ihn weder an CLI und MCP noch separat an die
optionale ChatGPT-Textkorrektur weiter. Das Modell kann Wörter daraus im
Transkript verwenden.

`apple-dictation` nutzt die Hinweise zu Beginn. `openai-live` sendet den
freigegebenen Ausschnitt einmal beim Verbindungsaufbau. `openai` und beide
Groq-Modelle senden ihn erst beim Loslassen. Für Groq teilen sich freigegebene
Wörter und das Satzende maximal 224 UTF-8-Bytes. Bei einem Widerruf entfällt
die nächste Übermittlung. Bereits gesendete Daten kannst du damit nicht
zurückholen.

## Modelle und Datenschutz

`apple` ist die Voreinstellung. Unter **Einstellungen → Modelle** richtet macOS
das Apple-Modell für die gewählte Sprache ein. Für Whisper oder Parakeet
wählst du **Laden** und nach dem Download **Verwenden**. Du kannst einen
laufenden Download abbrechen. Die Modelle werden erst nach erfolgreicher
Prüfung unter `~/Library/Application Support/HyprVoice/Models` abgelegt.

**Apple Diktat** (`apple-dictation`) ist eine zweite lokale Auswahl.
Wähle unter **Modelle** die Sprache, bei Bedarf **Einrichten** und dann
**Verwenden**. Für eine einzelne App kannst du stattdessen in deren Lua-Regel
`model = "apple-dictation"` setzen. Das bisherige Modell `apple` bleibt Standard.

Apple Diktat erhält bis zu 100 [Worthinweise](https://developer.apple.com/documentation/speech/analysiscontext/contextualstrings)
pro Diktat. Zuerst kommen die Schreibweisen für die aktive App, dann die
globalen Einträge. Freie Plätze kann HyprVoice für Begriffe aus dem
[Text vor dem Cursor](#text-vor-dem-cursor) nutzen. Kurze Namen und
Fachbegriffe eignen sich besonders gut. Die Erkennung kann trotzdem
abweichen. Varianten wie „Hyper Voice“ werden bei allen Modellen nach der
Erkennung lokal ersetzt, auch für Einträge jenseits der ersten 100.

Die App lädt auf Wunsch mehrsprachige INT8-Modelle von Hugging Face.
Für Whisper stehen [Tiny](https://huggingface.co/csukuangfj/sherpa-onnx-whisper-tiny)
(104 MB), [Base](https://huggingface.co/csukuangfj/sherpa-onnx-whisper-base)
(161 MB) und [Small](https://huggingface.co/csukuangfj/sherpa-onnx-whisper-small)
(375 MB) zur Wahl. [Parakeet TDT 0.6B v3](https://huggingface.co/csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8)
(672 MB) erkennt die Sprache selbst. Die Erkennung läuft mit dem mitgelieferten
Helfer auf deinem Mac. Bei längeren Diktaten trennt er die Aufnahme an möglichst
leisen Stellen. Dabei können Wörter an den Grenzen ungenau sein.

Ohne eigenen Modellpfad nutzt `whisper` das geladene Base-Modell.
`option("whisper_size", "small")` wählt eine andere Größe. Zulässig sind
`tiny`, `base` und `small`. Für `parakeet` gilt ohne eigenen Pfad das
geladene v3-Modell. Fehlt das gewählte Modell, zeigt HyprVoice einen Hinweis.
Für eigene Programme und Gewichte kannst du stattdessen absolute Pfade
oder `~/` angeben. Eine Modellauswahl in der App hat Vorrang vor diesen Pfaden.

```lua
option("whisper_binary", "/opt/homebrew/bin/whisper-cli")
option("whisper_model", "~/Models/ggml-base.bin")
option("parakeet_binary", "~/.local/bin/parakeet-mlx")
option("parakeet_model", "~/Models/parakeet-tdt-0.6b-v3")
option("external_binary", "~/.local/bin/my-recognizer")
app("com.example.editor", { model = "parakeet", locale = "de-DE" })
app("com.example.notes", { model = "whisper", locale = "en-GB" })
```

| Modell | Verarbeitung |
| --- | --- |
| `apple` | Vorschau und Endergebnis auf dem Gerät mit `SpeechAnalyzer` und `SpeechTranscriber`. |
| `apple-dictation` | Lokale Vorschau und Endergebnis mit `DictationTranscriber` und Worthinweisen. |
| `whisper` | Lokales Modell mit Sprachkürzel. Bei eigenem Pfad erhält [whisper.cpp](https://github.com/ggml-org/whisper.cpp/tree/master/examples/cli) eine GGML-Datei. |
| `parakeet` | Lokale Erkennung mit automatischer Sprachwahl. Bei eigenem Pfad erhält [parakeet-mlx](https://github.com/senstella/parakeet-mlx) einen Ordner mit `config.json` und `model.safetensors`. `locale` steuert hier die Vorschau. |
| `external` | Dein Programm erhält genau drei Argumente in der Reihenfolge WAV-Pfad, Ausgabepfad für UTF-8-Text, Sprachkennung. Es beendet sich bei Erfolg mit Status 0. |
| `openai` | OpenAI API verarbeitet die fertige Aufnahme nach dem Loslassen. |
| `openai-live` | GPT-Live-Transcribe erhält das Audio während des Sprechens und liefert auch die Vorschau. |
| `groq-whisper-large-v3` | Groq erhält die fertige Aufnahme beim Loslassen und nutzt Whisper Large V3. |
| `groq-whisper-large-v3-turbo` | Groq verarbeitet dieselbe Art von Aufnahme mit der schnelleren Turbo-Variante. |

Lokale Zusatzprogramme erhalten für höchstens 90 Sekunden einen privaten
Arbeitsordner mit einer WAV-Datei (16 kHz, Mono, 16 Bit). HyprVoice räumt
ihn beim regulären Abschluss und Abbruch auf. Die Programme laufen mit
deinen Benutzerrechten. Prüfe ihre Herkunft und ihr Netzwerkverhalten.
`HF_HUB_OFFLINE=1` ist keine Netzwerksperre.

Unter **Einstellungen → Allgemein → Schlüssel verwalten** wählst du
**OpenAI** oder **Groq**. Drücke im geschützten Feld **⌘V** oder wähle
**Einfügen**. Mit **Schlüssel speichern** landet der API-Schlüssel im
macOS-Schlüsselbund. Jeder Anbieter hat seinen eigenen Eintrag. Das Speichern
allein aktiviert keine Cloud-Übertragung.

### Groq

Erstelle einen [Groq-API-Schlüssel](https://console.groq.com/keys) und
speichere ihn wie oben beschrieben. Wähle **Einstellungen → Diktat →
Sprachmodell → Groq · Whisper Large V3** oder **Groq · Whisper Large V3 Turbo**.
Die Auswahl gilt für alle Apps bis zum Beenden oder bis **Zurück zu Lua**.
Für einzelne Apps kannst du die [Groq-Modelle](https://console.groq.com/docs/speech-to-text)
so auswählen.

```lua
app("com.example.mail", { model = "groq-whisper-large-v3", locale = "de-DE" })
app("com.example.team", { model = "groq-whisper-large-v3-turbo", locale = "de-DE" })
```

Die Vorschau entsteht lokal. Beim Loslassen prüft HyprVoice, ob das Eingabefeld noch erreichbar ist,
und sendet die Aufnahme sowie gegebenenfalls [freigegebene Schreibweisen](#einzelne-schreibweisen-freigeben)
an Groq. Der Sprachhinweis entfällt, wenn der
Sprachcode mehr als zwei Buchstaben hat. Nur bei separater Freigabe für diese
App kann ein Ausschnitt vom [Text vor dem Cursor](#text-vor-dem-cursor)
hinzukommen. Die App-ID und die lokalen Ersetzungsregeln bleiben auf dem Mac.
Für den kostenlosen Tarif gelten
[Nutzungslimits](https://console.groq.com/docs/rate-limits). Je nach Tarif
können Kosten entstehen. Bei einem Fehler oder erreichten Limit sendet
HyprVoice die Aufnahme weder erneut noch an einen anderen Anbieter.

### OpenAI

Die folgende Regel wählt OpenAI nur für diese Beispiel-App.

```lua
app("com.example.chat", { model = "openai", locale = "en-US" })
```

Bei `openai` prüft HyprVoice nach dem Loslassen das Ziel erneut und sendet
die fertige Aufnahme mit der Sprache an [OpenAI](https://developers.openai.com/api/docs/guides/speech-to-text/)
(`gpt-transcribe`).

Für eine Live-Vorschau von OpenAI wähle **Einstellungen → Diktat →
Sprachmodell → GPT-Live-Transcribe**. Die Auswahl gilt bis zum Beenden
oder bis **Zurück zu Lua**. Für eine einzelne App nutze diese Regel.

```lua
app("com.example.live", { model = "openai-live", locale = "de-DE" })
```

Mit `openai-live` sendet HyprVoice bereits beim Sprechen Audiopakete
und die gewählte Sprache an die [Realtime-API](https://developers.openai.com/api/docs/guides/realtime-transcription).
Du brauchst dafür kein Apple-Sprachmodell. Beim Loslassen schließt HyprVoice
das Diktat ab. Nur der bestätigte Endtext wird verarbeitet und eingefügt.
Eine zweite Übertragung der Aufnahme entfällt. Bei Verbindungsfehlern
verwirft HyprVoice die Vorschau und sendet nichts erneut.

Für beide Optionen gilt die [separate API-Abrechnung](https://openai.com/api/pricing/).
Auch wenn du abbrichst, können für bereits übertragenes Audio Kosten anfallen.
Beide Optionen berücksichtigen [freigegebene Schreibweisen](#einzelne-schreibweisen-freigeben).
Den [Text vor dem Cursor](#text-vor-dem-cursor) kannst du je App gesondert
freigeben. Die App-ID und die lokalen Ersetzungsregeln bleiben auf dem Mac.
Ein lokales Modell wechselt nie automatisch in die Cloud.

## Modi für den fertigen Text

Ein Modus überarbeitet das Diktat nach dem Loslassen mit einem Sprachmodell.
Ohne Modus kommt der Text so an, wie du ihn gesprochen hast.

| Modus | Wirkung | Verarbeitung |
| --- | --- | --- |
| `proofread` (**Korrigieren**) | Rechtschreibung, Satzzeichen und offensichtliche Hörfehler | Apple Intelligence auf dem Mac |
| `english` (**Englisch**) | Übersetzung ins Englische | Apples Übersetzung auf dem Mac |

Während du sprichst, steht der Modus rechts neben der Welle. Ein Klick
wechselt zum nächsten, nach dem letzten folgt wieder **Wörtlich**. Die Wahl
gilt nur für dieses Diktat. Ein Wolkensymbol zeigt an, dass der Text an
ChatGPT geht. Ohne verfügbares Sprachmodell fehlt der Knopf.

Mit der Tastatur wechselst du den Modus, sobald du ihn in Lua belegst.
`rightalt+shift` braucht `voice.hold` auf `rightalt`: Halte die rechte
Wahltaste und tippe die Umschalttaste an.

```lua
bind("rightalt", "voice.hold")
bind("rightalt+shift", "voice.mode")
```

`option("mode", ...)` legt fest, womit jedes Diktat beginnt, `app` die
Ausnahme für eine App. `"off"` steht für den gesprochenen Text. Mit `mode`
ergänzt du eigene Modi oder änderst einzelne Felder der eingebauten.

```lua
option("mode", "proofread")
app("com.apple.Terminal", { mode = "off" })

mode("mail", {
  title = "E-Mail", engine = "chatgpt",
  prompt = "Rewrite the text as a polite e-mail with a greeting and a closing. Add no subject line and no placeholders."
})
mode("spanish", { title = "Español", engine = "translate", locale = "es-ES" })
```

- `title` erscheint in der Anzeige und hat höchstens 24 Zeichen.
- `prompt` beschreibt die Aufgabe mit bis zu 2000 Zeichen.
- `engine` ist `apple` (Vorgabe), `translate` oder `chatgpt`.
- `locale` bestimmt die Sprache des Ergebnisses. Ohne Angabe bleibt es bei
  der gesprochenen Sprache. `translate` braucht `locale` und keinen `prompt`.

`apple` setzt Apple Intelligence voraus. Für `translate` müssen beide Sprachen
unter **Systemeinstellungen → Allgemein → Sprache & Region → Übersetzungssprachen**
geladen sein. `chatgpt` braucht die [Anmeldung](#optionale-textkorrektur-mit-chatgpt).

Das Modell von Apple Intelligence ist klein. Es setzt Satzzeichen zuverlässig,
tauscht aber gelegentlich ein Wort. Beim Umschreiben zu einer E-Mail hat es
in unseren Versuchen eine diktierte Frage beantwortet, statt sie zu übernehmen.
Nutze für freie Umformungen besser `chatgpt` und lies das Ergebnis vor dem Senden.

Antwortet das Modell nicht, nicht rechtzeitig oder mit unzulässigen Zeichen,
fügt HyprVoice den gesprochenen Text ein. `proofread` darf außerdem keine
Zeilen ergänzen. Wörterbuch, lokale Ersetzungen und `newline` folgen danach.
Bei einer Übersetzung wird die gesprochene Wortfolge für `newline` mit übersetzt.
Parakeet erkennt die Sprache selbst. Ein Modus richtet sich trotzdem nach `locale`.

## Optionale Textkorrektur mit ChatGPT

Unter **Einstellungen → ChatGPT** öffnet **Mit ChatGPT fortfahren** die
[offizielle Anmeldung](https://developers.openai.com/siwc/token-sharing-open-source/sign-in)
im Standardbrowser. Berechtigte Plus- und Pro-Konten können dort die
Nutzung ihres Abos freigeben. Die [Vorschau](https://developers.openai.com/siwc/token-sharing-open-source/preview-limitations)
unterstützt Textkorrektur. Für die Spracherkennung wählst du weiterhin ein
eigenes Modell. Mit Apple, lokalem Whisper oder Parakeet bleibt der Ton
auf dem Mac. Für die Audio-APIs von OpenAI und Groq brauchst du jeweils
einen eigenen API-Schlüssel.

Die Korrektur ist standardmäßig aus. Wähle **Lua**, **Aus** oder **Alle Apps**.
Bei aktiver Korrektur zeigt der Hinweis am Menüleistensymbol neben dem
Sprachmodell **+ ChatGPT**.
Der Schalter und das Textmodell gelten bis **Zurück zu Lua** oder zum Beenden.
Bei **Lua** gilt die Regel der jeweiligen App. Ergänze bestehende Regeln
im selben Eintrag.

```lua
app("com.example.writer", { model = "apple", rewrite = "chatgpt" })
app("com.example.private", { rewrite = "off" })
```

`rewrite = "chatgpt"` lässt den [Modus](#modi-für-den-fertigen-text) **Korrigieren**
über ChatGPT laufen und beginnt jedes Diktat damit. Ein gesetztes `mode` geht vor.

Nach dem Loslassen prüft HyprVoice das Eingabefeld erneut. Es sendet nur
das Transkript und die Korrekturanweisung an die
[Responses API](https://developers.openai.com/siwc/token-sharing-open-source/models-and-inference).
Wörterbuch, lokale Ersetzungen und Zeilenumbrüche folgen danach. Prüfe korrigierte
Namen und Code. Bei fehlender Freigabe, Fehlern oder ausgeschöpftem Limit
bleibt das ursprüngliche Diktat verfügbar. Prüfe bei Bedarf die
[Nutzung](https://chatgpt.com/settings/usage) und wähle **Modelle neu laden**.
Es gibt keinen automatischen Wechsel zur API-Abrechnung.

HyprVoice speichert die Anmeldungen getrennt und verschlüsselt auf dem Mac.
Der Schlüssel liegt im Schlüsselbund. **Abmelden** beendet die gewählte
Sitzung. Kontozuordnung und Gerätekennung bleiben für die erneute Anmeldung
erhalten. Falls der Widerruf nicht bestätigt wird, prüfe die Verbindung
in den ChatGPT-Einstellungen. **Zurück zu Lua** meldet dich nicht ab.

## Einfügen und Abbrechen

HyprVoice prüft App, Fenster, Eingabefeld und die verfügbare Textauswahl.
Diese Prüfung liest keinen umgebenden Text. Erst beim Einfügen liest HyprVoice
oder HyprMac das eine Zeichen vor der Einfügemarke und setzt bei Bedarf ein
Leerzeichen davor, damit zwei Diktate hintereinander nicht zusammenkleben. Es
speichert das Zeichen nicht und gibt es nicht weiter, liest es aber auch bei
abgeschaltetem Feldkontext. Meldet die App es nicht, bleibt der Text
unverändert. Für die Erkennung gelten
die Regeln für [Text vor dem Cursor](#text-vor-dem-cursor). Geschützte Felder
sperren die Aufnahme.

### Das Diktat bleibt bei seinem Feld

Ein Diktat gehört zu dem Feld, in dem es begonnen hat. Bekommt während des
Sprechens oder der Verarbeitung ein anderes Fenster den Fokus, landet der
Text trotzdem im ursprünglichen Feld. Es gelten weiter die Regeln der App,
in der du begonnen hast, auch für Cloud-Modelle.

- Native Textfelder erhalten den Text im Hintergrund. Dein aktuelles Fenster
  behält den Fokus.
- Webeditoren und Electron-Apps brauchen zum Einfügen kurz den Fokus.
  HyprVoice holt ihr Fenster nach vorn, fügt ein und kehrt zu deinem
  Fenster zurück. Tippst du gerade, wartet es bis zu 1,2 Sekunden auf eine
  Pause. Ohne Pause bleibt dein Fenster vorn und der Text zum Kopieren bereit.

HyprVoice bietet **Kopieren** an, wenn das Feld geschlossen oder seine
Textauswahl verändert wurde oder ein Passwortfeld den Fokus hat. Der Hinweis
erscheint auf dem Monitor, auf dem du gerade arbeitest.
Ist das Feld nicht mehr erreichbar, senden `openai` und die Groq-Modelle
nichts und das Diktat endet mit einer Fehlermeldung. Bei `openai-live` prüft
HyprVoice das Feld vor jedem Audiopaket und beim Abschluss. Fehlt es, bricht
die Übertragung ab. Bereits gesendetes Audio lässt sich nicht zurückholen.

### So fügt HyprVoice ein

HyprVoice fügt das fertige Diktat automatisch ein. In Electron-Apps fordert
es bei Bedarf über [Electron](https://www.electronjs.org/docs/latest/tutorial/accessibility)
Zugriff auf den Eingabefokus an. Native Textfelder erhalten den Text nach
Möglichkeit direkt. Bei einer ausdrücklichen Ablehnung kann HyprVoice dem
Zielprozess einmal `⌘V` senden.

In **Microsoft Teams** meldet macOS manchmal zunächst nur das Fenster.
In diesem Fall fordert HyprVoice für das Diktat die erweiterten
Bedienungshilfen von Teams an und wartet kurz auf ein Textfeld mit Cursor
im selben Fenster. Sprich, sobald die Aufnahme beginnt. Lässt du die Taste
vorher los, startet keine Aufnahme. Beim Abschluss oder Abbruch stellt
HyprVoice den vorherigen Zustand von Teams und seiner eingebetteten Webansicht
wieder her. Wenn HyprMac die Felderkennung übernimmt, führt er diese Schritte aus.

In Webeditoren wie dem Chat von T3 Code ruft HyprVoice den Einfügebefehl
der App über deren Menü auf. Fehlt der passende Menüeintrag, geht `⌘V` nur
an den Zielprozess. HyprVoice prüft anschließend bis zu etwa einer Sekunde,
ob die Einfügemarke im selben Feld an der erwarteten Stelle steht.
Es stellt die vorherige Zwischenablage wieder her, sofern du inzwischen
nichts Neues kopiert hast.

Kann HyprVoice die Einfügung nicht bestätigen, bleibt der Text im Overlay.
Prüfe zuerst das Feld, damit du nichts doppelt einfügst. Mit **×** schließt
du die Vorschau. Fehlt der Text, kannst du ihn über **Kopieren** übernehmen.
Das ersetzt den Inhalt der Zwischenablage. HyprVoice wiederholt das Einfügen
bei unklarer Antwort nicht.

### Diagnose bei fehlendem Text

HyprVoice hält die letzten **100 Diktatversuche** in
`~/.hyprvoice/diagnostics.json` fest, auch über einen Neustart hinweg.
Pro Versuch entsteht am Ende ein Eintrag, auch wenn schon der Start scheitert
oder du abbrichst. Der neueste steht zuletzt. Diese Befehle zeigen den
letzten Versuch und die letzten fünf Fehler oder Kopierangebote.

```sh
jq '.[-1]' ~/.hyprvoice/diagnostics.json
jq 'map(select(.outcome == "failed" or .outcome == "copyOffered")) | .[-5:]' ~/.hyprvoice/diagnostics.json
```

- `startedAt` gibt den Start in UTC an. `durationMs`, `processingMs` und
  `insertionMs` messen die Gesamtdauer, die Verarbeitung nach dem Loslassen
  und das Einfügen in Millisekunden. `stage` nennt die zuletzt erreichte Phase.
- `access` zeigt, ob HyprVoice (`local`) oder HyprMac (`hyprMac`) das Feld
  geprüft hat. `field.bundle` enthält die Bundle-ID der Ziel-App, soweit
  verfügbar. Im Browser siehst du die App, keine besuchten Seiten.
- `field.focus` unterscheidet etwa ein fehlendes Feld (`missingField`) und
  eine geänderte Auswahl (`selectionChanged`). `field.context` beschreibt
  den optionalen Abruf von Text vor dem Cursor. `notRequested` bedeutet,
  dass kein Abruf stattfand. Das Einfügen kann trotzdem gelingen.
- `field.method` unterscheidet direktes Schreiben (`direct`), den
  Menübefehl (`menu`), das Tastenkürzel (`shortcut`) und die manuelle
  Übergabe (`manual`). `paste` steht für die Vorbereitung der Zwischenablage.
- `outcome` nennt das Ergebnis. Bei `failed` hilft `failure` weiter.
  Bei `copyOffered` zeigt `field.issue` gegebenenfalls den Grund. Steht dort
  `unconfirmed`, hat HyprVoice den Einfügebefehl ausgelöst. `field.checks`
  zählt die Cursorprüfungen, `field.confirmation` enthält das letzte Ergebnis.
  Prüfe das Feld vor dem manuellen Einfügen.

Nur dein Benutzerkonto hat Zugriff auf die Datei (`0600`) im privaten
Ordner (`0700`). Das Protokoll enthält weder Audio noch Diktate, Feldinhalte,
Zwischenablage, Fenstertitel oder URLs. CLI und MCP geben es nicht aus.
Bei älteren HyprMac-Versionen können technische Angaben fehlen.
Du kannst die Datei löschen. HyprVoice legt sie beim nächsten Versuch neu an.

## Steuerung

```sh
hyprmacctl voice status
hyprmacctl voice dictionary
```

Die [Command API](Control.md) meldet nur Zustand, ausstehende Bestätigung
und Kopierbereitschaft. Für Anfragen über CLI oder MCP musst du Start,
Einfügen, Kopieren sowie Änderungen am Wörterbuch oder am Feldkontext
direkt am Mac bestätigen.
`voice dictionary` öffnet die Einstellungen und liefert keine Einträge zurück.
