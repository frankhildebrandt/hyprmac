# HyprMac-Website

Die deutsche Übersicht liegt unter `/hyprmac/`, die englische unter
`/hyprmac/en/`. Der Sprachlink wechselt direkt zur gleichen Seite. Beim
Wechsel beginnt das Kapitel oben, da die Abschnittsüberschriften und ihre
Anker je nach Sprache verschieden sind.

## Download, Apps und Icons

Auf beiden Startseiten lädt der Hauptbutton die gemeinsame DMG direkt von
GitHub. Die Versionsnummer führt zu den Versionshinweisen und zur Prüfsumme.
Ändere `version` in [Poster.astro](src/components/Poster.astro) erst, wenn die
neue DMG öffentlich verfügbar ist. Prüfe den Download ohne Anmeldung und
vergleiche die SHA-256-Prüfsumme mit der veröffentlichten Datei `.sha256`.

Die Übersicht verlinkt für jede App die eigene Bauanleitung. [apps.ts](src/apps.ts)
enthält beide Sprachfassungen der Kurztexte und die Anker für die Builds.
[assets](../assets) enthält die Original-Icons von HyprMac, HyprBrowser,
HyprTerm, HyprVoice und HyprAvatar als `icon.png`, `browser.png`, `terminal.png`,
`voice.png` und `avatar.png`. Verwende nach einer Icon-Änderung jeweils `icon_128x128@2x.png`
aus dem mit `iconutil -c iconset` entpackten ICNS des zugehörigen Release-Builds.

Der Abschnitt zu HyprAvatar steht in [show.ts](src/show.ts). Er zeigt
`avatar-stage.jpg` auf Deutsch und `avatar-stage-en.jpg` auf Englisch, dieselben Bilder wie das
Kapitel [HyprAvatar](../Docs/HyprAvatar.md). Tausche nach sichtbaren Änderungen an der Bühne beide aus.
Zur gemeinsamen DMG gehört HyprAvatar noch nicht. Passe `note`, den Titel des Download-Buttons
und die Texte in [ui.ts](src/ui.ts) an, sobald sich das ändert. Dasselbe steht in `avatar` in
[agentText.ts](src/agentText.ts), in `instructions` in [agents.json](src/agents.json) und im Kapitel
HyprAvatar in beiden Sprachen.

## Kapitel pflegen

Lege jedes Kapitel in [Docs](../Docs) auf Deutsch und in [docs/en](docs/en)
unter demselben Dateinamen auf Englisch an. Trage es mit einem kurzen Namen in
[outline.ts](src/outline.ts) ein. Dort stehen Gruppen und Reihenfolge der linken
Gliederung, ohne Eintrag bricht der Build ab. Die rechte Gliederung entsteht
aus den Überschriften der zweiten und dritten Ebene. `GettingStarted.md` belegt in beiden Sprachen
den Einstieg unter `docs/`. Für die übrigen Kapitel bestimmt der Dateiname
den Pfad.

Verlinke andere Kapitel mit ihrem Dateinamen und dem Anker aus der jeweiligen
Sprache, etwa `GettingStarted.md#bauen-und-starten` oder
`GettingStarted.md#build-and-launch`. Verlinke Dateien im Repository relativ
zum jeweiligen Kapitel. Die Beispielkonfiguration erreichst du aus `Docs/`
über `../Examples/config.lua` und aus `site/docs/en/` über
`../../../Examples/config.lua`. So funktionieren die Links auch auf GitHub.
Links zur `README.md` im Projektstamm führen auf der Website zur Übersicht
in der Sprache des Kapitels.

Lass die Codeblöcke eines Kapitels in beiden Sprachfassungen identisch.
So können Leser die gleichen Lua-Beispiele und Befehle übernehmen.
Der statische Test vergleicht jedes Kapitelpaar nach dem Build.

Die Oberflächentexte stehen in [ui.ts](src/ui.ts) und [agentText.ts](src/agentText.ts).
[agents.json](src/agents.json) liefert die gemeinsamen Befehle und Beispiele.
Swift-Tests prüfen sie ohne laufende App. Die Vorschau liest ihre Tastenkürzel
aus [Examples/config.lua](../Examples/config.lua).
Ergänze für neue Beispiele die englischen Titel in [examples.ts](src/examples.ts).
Die veröffentlichten Dateien `agents.json`, `llms.txt` und `licenses.txt` gelten
für beide Sprachen.

## Lokale Vorschau

Führe alle Befehle im Verzeichnis `site` mit Node.js 24 aus.

```sh
npm ci
npm run dev
```

Die Vorschau liegt unter [localhost:4321/hyprmac/](http://localhost:4321/hyprmac/).

## Prüfen

```sh
npm run format:check
npm run check
npm run build
npm run test:static
```

Die statischen Tests lesen die erzeugten Dateien in `dist`. Sie prüfen
Sprachwechsel, Metadaten, Kapitel, Textschlüssel, Beispiele und interne
Verweise einschließlich der Abschnittsanker und eingebundener Dateien.

Für die Playwright-Tests installierst du einmal die Chromium Headless Shell.
Der Pages-Workflow führt sie ebenfalls aus.

```sh
npx playwright install --only-shell chromium
npm test
```
