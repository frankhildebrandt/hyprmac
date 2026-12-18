# HyprMac-Website

Die deutsche Übersicht liegt unter `/hyprmac/`, die englische unter
`/hyprmac/en/`. Der Sprachlink wechselt direkt zur gleichen Seite. Beim
Wechsel beginnt das Kapitel oben, da die Abschnittsüberschriften und ihre
Anker je nach Sprache verschieden sind.

## Kapitel pflegen

Lege jedes Kapitel in [Docs](../Docs) auf Deutsch und in [docs/en](docs/en)
unter demselben Dateinamen auf Englisch an. Die erste Überschrift liefert
den Titel für die Navigation. `GettingStarted.md` belegt in beiden Sprachen
den Einstieg unter `docs/`. Für die übrigen Kapitel bestimmt der Dateiname
den Pfad.

Verlinke andere Kapitel mit ihrem Dateinamen und dem Anker aus der jeweiligen
Sprache, etwa `GettingStarted.md#bauen-und-starten` oder
`GettingStarted.md#build-and-launch`. Verweise auf `../README.md` führen zur
jeweiligen Übersicht. Pfade wie `../Examples/config.lua` gehen in beiden
Sprachen vom deutschen Dokumentationsordner aus und führen zur Datei auf GitHub.

Die Oberflächentexte stehen in [ui.ts](src/ui.ts) und [agentText.ts](src/agentText.ts).
[agents.json](src/agents.json) liefert die gemeinsamen Befehle und Beispiele.
Ergänze für neue Beispiele die englischen Titel in [examples.ts](src/examples.ts).
Die veröffentlichten Dateien `agents.json`, `llms.txt` und `licenses.txt` gelten
für beide Sprachen.

## Ohne Browser prüfen

Führe die folgenden Befehle im Verzeichnis `site` mit Node.js 24 aus.

```sh
npm ci
npm run format:check
npm run check
npm run build
npm run test:static
```

Die statischen Tests lesen die erzeugten Dateien in `dist`. Sie prüfen
Sprachwechsel, Metadaten, Kapitel, Textschlüssel, Beispiele und interne
Verweise einschließlich der Abschnittsanker. Der Pages-Workflow führt
anschließend auch die Playwright-Tests aus.
