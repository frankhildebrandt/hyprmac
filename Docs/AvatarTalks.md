# Vorträge mit HyprAvatar

Dieses Kapitel zeigt, wie die Figur von [HyprAvatar](HyprAvatar.md) etwas vorträgt: von einer
einzelnen Folie über einen ganzen Vortrag mit Stimme bis zum fertigen Film oder PDF. Bühne, Licht und
Kamera steuerst du wie im Kapitel [HyprAvatar](HyprAvatar.md#mit-cli-und-mcp-steuern)
beschrieben. Dort findest du auch [Effekte](HyprAvatar.md#effekte) und
[Hinweise](HyprAvatar.md#hinweise).

## Präsentationsdisplay

Eine Glasplatte neben der Figur zeigt Folien, Diagramme und Screenshots in ihren
eigenen Farben. In einem hochkanten Fenster schwebt sie über der Figur. Zeigt die Kamera dort
mit `full`, `half`, `close` oder `side` nur die Figur, blendet sich die Platte aus. Wähle im
Menü **Vortrag** den Eintrag **Folie zeigen …** oder nenne den absoluten Pfad:

```sh
hyprmacctl avatar display set '{ "projection": "scan", "file": "/Users/me/Slides/sales.png" }'
hyprmacctl avatar display set '{ "zoom": 2, "point": { "x": 0.8, "y": 0.4, "width": 0.2, "height": 0.5 } }'
hyprmacctl avatar display set '{ "zoom": 1, "point": null }'
hyprmacctl avatar display remove
```

Ein flacher Projektor steht mittig unter der Glasplatte. Aus seiner cyanfarbenen
Linse fällt ein Lichtfächer auf die Unterkante. Im Hochformat schwebt der
Projektor knapp unter der Platte, damit der Lichtfächer über der Figur bleibt.
Ein Kamerawechsel ändert seine Position nicht. Die Kamera `auto` plant Platz
für Figur, Folie und Projektor ein.

In engen Räumen nimmt die Bühne den [Bewegungsbereich der Figur](AvatarAddons.md#enge-räume)
als Anhaltspunkt für Hindernisse. Liegt die Mitte der Platte außerhalb dieses
Bereichs, schwebt der Projektor auch dort unter dem Glas. Bei einem Raumwechsel
hebt er sanft ab oder setzt wieder auf.

Die Kamera nutzt höchstens 80° vertikalen Bildwinkel. Bei sehr kurzem
Kameraabstand passen mitunter nur Teile der Folie oder des Projektors ins Bild.
Das passiert zum Beispiel bei `cameraDistance` von einem Meter und einer
`cinema`-Folie im Format 16:9. Wähle dann eine kleinere Anzeige oder einen
Raum mit mehr Platz für die Kamera.

Die Figur wendet sich mit dem ganzen Körper der Anzeige zu, ihr Gesicht bleibt beim
Publikum. Sie schaut kurz zu jeder neuen Folie und weist mit dem Arm darauf, wenn sie nicht gerade eine Geste spielt. Mit `point` zeigt sie auf das Detail,
und eine Umrandung hebt es hervor. Das können auch Figuren aus Add-ons. Bei einer
Geste oder auf dem Weg zu einer anderen Stelle nimmt sie den Arm so lange zurück.

| Feld | Bedeutung |
| --- | --- |
| `file` | Absoluter Pfad eines Bildes, etwa PNG, JPEG oder HEIC, oder eines Videos, etwa MP4 oder MOV. |
| `loop` | `true` spielt ein Video immer wieder ab. |
| `card` | Statt eines Bildes eine [Karte](#karten) aus Text und Werten. |
| `focus` | Eintrag der Karte, auf den die Figur zeigt, ab `1`. `0` beendet das. |
| `shown` | Wie viele Einträge der Karte zu sehen sind. Ohne Angabe alle. |
| `point` | Mitte des Details mit `x` und `y` von links oben, `0` bis `1`. Mit `width` und `height` wird die Umrandung eckig, ohne sie ist sie rund. `null` nimmt sie weg. |
| `zoom` | Vergrößerung von `1` bis `6` um das Detail. |
| `side` | `left` oder `right`. Ohne Angabe öffnet sich die Anzeige dort, wo Requisiten weniger Platz einnehmen, und bleibt dann auf ihrer Seite. |
| `size` | `normal`, `large` oder `cinema`. Mit `large` wird die Anzeige zur Leinwand für [Vorträge](#vorträge). Mit `cinema` füllt sie fast das ganze Fenster, und die Figur steht klein davor. |
| `projection` | Wie sich die Glasplatte öffnet und schließt. Die vier Varianten wechseln automatisch. |
| `transition` | Folienwechsel auf der offenen Platte. `dissolve` blendet Fotos weich über (Standard), `wipe` wischt für einen Vergleich über das Bild, `slide` schiebt die nächste Seite herein und `cut` wechselt sofort, etwa auf ein Stichwort. |

| Projektion | Öffnung und Schluss | Geeignet für |
| --- | --- | --- |
| `unfold` | Ein gewellter Lichtfächer öffnet sich. Beim Schließen zieht sich die Fläche zu einem Strich zusammen. | Begrüßung |
| `scan` | Lichtzeilen steigen von unten auf. Zum Schluss bleibt ein Lichtpunkt. | Messwerte |
| `tiles` | Kachelgruppen wachsen zusammen und lösen sich in versetzten Spalten auf. | Diagramme |
| `line` | Eine feine horizontale Linie weitet sich zur Fläche. Am Ende ziehen sich einzelne Streifen zusammen. | Ruhige Titelfolien |

Die Linse leuchtet zuerst auf und erlischt zuletzt. Das Öffnen dauert 1,6 Sekunden,
das Schließen 1,1 Sekunden. Die Automatik nimmt nach jeder Öffnung den nächsten
Tabelleneintrag, auch nach einer ausdrücklich gewählten Variante. Nach `line` folgt
`unfold`. Ein Seitenwechsel oder ein erneutes Anzeigen nach `remove` öffnet die
Platte neu. Während sie schließt, zählt nur der letzte wartende Auftrag. Eine
neue Folie auf derselben offenen Platte, `point`, `zoom` und `size` behalten die
laufende Projektion. Das gilt auch beim direkten Wechsel in einen Vortrag.

Ein Video läuft los, sobald es erscheint, und zeigt danach sein letztes Bild. Es
hat noch keinen Ton. In einem Vortrag mit `autoplay` wartet die Folie auf sein Ende.
Videos in H.264 sind sofort bereit, andere Formate wandelt HyprAvatar vorher in Full
HD um. Dauert das oder das Lesen vieler Bilder länger, bittet die Antwort um einen neuen
Versuch nach ein paar Sekunden.

Positionen gelten immer für die ganze Folie, auch wenn sie vergrößert ist. Eine
andere Folie beginnt ohne Detail und Vergrößerung. HyprAvatar legt eine auf 4K
verkleinerte Kopie in `~/.hypravatar/slides` ab und behält nur die der gezeigten
Folien. Hast du die Datei geändert, nenne sie noch einmal in `file`.

## Karten

Für eine Karte brauchst du kein Bild. Du schickst Text und Werte, die Bühne
zeichnet sie scharf und bewegt: Zeilen steigen auf, Listen erscheinen Punkt für
Punkt, Zahlen zählen hoch, Balken wachsen und Linien ziehen sich durch das Bild.

```sh
hyprmacctl avatar display set '{ "card": {
  "label": "Quartalsbericht", "title": "Umsatz je Quartal",
  "chart": { "kind": "bars", "unit": "Mio. €", "values": [
    { "label": "Q1", "value": 2.1 }, { "label": "Q2", "value": 2.6 }] },
  "text": "Das zweite Quartal lief besser." } }'
hyprmacctl avatar display set '{ "focus": 2 }'
```

| Feld | Bedeutung |
| --- | --- |
| `label` | Kurze Zeile über dem Titel. |
| `title` | Titel. Allein ergibt er eine Titelfolie. |
| `text` | Allein ein Zitat, mit Titel ein Absatz, unter anderem Inhalt eine Bildunterschrift. Zeilenumbrüche bleiben erhalten, wenn Platz ist. Beginnt bei einem Zitat die letzte Zeile mit `—`, steht dort klein, von wem es ist. |
| `lead` | Ein einleitender Satz zwischen Titel und Inhalt. |
| `items` | Nummerierte Liste mit bis zu 8 Punkten. Mit `"bullets": true` stehen Punkte statt Zahlen davor. |
| `number` | Eine große Zahl mit `value` und `unit`. |
| `chart` | Diagramm mit `kind`, `values` und `unit`. Welche Art wofür passt und wie viele Werte sie zeigt, steht unter [Das passende Diagramm](#das-passende-diagramm). |
| `tiles` | Bis zu 6 Kacheln mit `label` und `value`, dazu `unit`, `trend`, `rating` und `history`. |
| `steps` | Bis zu 8 Arbeitsschritte mit `text`, `state` und `note`. |
| `decisions` | Bis zu 5 offene [Entscheidungen](#entscheidungen) mit Vorschlag und Antwort. |
| `board` | [Tafel](#wer-ist-am-zug) mit bis zu 12 Aufgaben in 2 bis 5 Spalten. |
| `matrix` | [Statusmatrix](#statusmatrix) mit bis zu 16 Zeilen und 8 Spalten aus Zeichen. |
| `changes` | Bis zu 6 [Messungen vorher und nachher](#vorher-und-nachher) mit Faktor. |
| `song` | [Songverlauf](#songverlauf) als Welle mit bis zu 16 Abschnitten. |
| `columns` | Gegenüberstellung aus 2 oder 3 Spalten mit `title`, `items` und `rating`. |
| `table` | Tabelle mit bis zu 8 Zeilen in `rows` und 6 Spalten, dazu Überschriften in `columns`. Zahlen stehen rechtsbündig. |
| `flow` | [Ablauf oder Architektur](#abläufe-und-architektur) aus bis zu 12 Kästen in `nodes` und Pfeilen in `links`. |
| `sequence` | [Ablauf zwischen Systemen](#ablauf-zwischen-systemen): bis zu 16 nummerierte Schritte zwischen 2 bis 6 Beteiligten. |
| `timeline` | [Zeitstrahl oder Projektplan](#zeitstrahl-und-projektplan) aus bis zu 10 `entries` mit Datum. |
| `code` | Quelltext mit bis zu 20 Zeilen, farbig hervorgehoben. |
| `timer` | Countdown über `seconds`, höchstens 24 Stunden. |
| `pictures` | 2 bis 4 Bilder nebeneinander, etwa Vorher und Nachher. Jedes ist ein absoluter Pfad oder ein Objekt aus `file` und `label`. |
| `picture` | Absoluter Pfad eines Bildes, das rechts neben den übrigen Teilen steht. |
| `qr` | Link oder Text bis 500 Zeichen als QR-Code, neben den übrigen Teilen oder allein. |
| `accent` | Farbe, etwa `#46d6ff`. Mit einem [Firmendesign](AvatarAddons.md#ein-firmendesign) gelten dessen Farben. |

Eine Karte enthält höchstens eines von `items`, `number`, `chart`, `tiles`, `steps`,
`decisions`, `board`, `matrix`, `changes`, `song`, `columns`, `table`, `flow`, `sequence`,
`timeline`, `code`, `timer` und `pictures`, dazu entweder `picture` oder `qr`.
Neben `pictures` und `song` ist dafür kein Platz. Mit `focus`
zeigt die Figur auf einen Eintrag, etwa einen Punkt, eine Kachel oder eine Codezeile,
die anderen treten zurück. Mit `"shown": 1`, dann `2` und so weiter deckst du sie beim
Erzählen auf.

```sh
hyprmacctl avatar display set '{ "card": { "title": "Umsatz nach Team", "table": {
  "columns": ["Team", "2025", "2026"],
  "rows": [["Nord", "4,1", "5,6"], ["Süd", "3,0", "2,9"]] } } }'
hyprmacctl avatar display set '{ "card": { "title": "Kaffeepause", "timer": { "seconds": 600 } } }'
hyprmacctl avatar display set '{ "card": { "title": "Die neue Suche", "pictures": [
  { "file": "/Users/me/Slides/before.png", "label": "Vorher" },
  { "file": "/Users/me/Slides/after.png", "label": "Nachher" }] } }'
hyprmacctl avatar display set '{ "card": { "title": "Fragen?", "qr": "https://example.com/fragen" } }'
```

**Live-Werte:** Schickst du dieselbe Karte mit anderen Werten, gleiten Zahlen, Balken
und Kurven an ihre neue Stelle, Arbeitsschritte haken sich ab, und Kästen wechseln ihre Farbe. Auch `text` darf
sich dabei ändern, etwa für die Uhrzeit. Titel und Beschriftungen bleiben gleich,
sonst beginnt eine neue Karte.

```sh
hyprmacctl avatar display set '{ "card": { "title": "So läuft der Shop", "text": "Stand 12:04 Uhr", "tiles": [
  { "label": "Besuche", "value": 12840, "trend": 12.5, "rating": "good", "history": [8, 9, 11, 13] },
  { "label": "Fehlerquote", "value": 2.7, "unit": "%", "trend": 1.9, "rating": "bad" }] } }'
hyprmacctl avatar display set '{ "card": { "title": "Release 2.4", "steps": [
  { "text": "Bauen", "state": "done", "note": "2:14 min" },
  { "text": "Testen", "state": "active" }, { "text": "Veröffentlichen" }] } }'
hyprmacctl avatar display set '{ "card": { "title": "Der neue Ablauf", "columns": [
  { "title": "Vorher", "rating": "bad", "items": ["Folien von Hand bauen"] },
  { "title": "Nachher", "rating": "good", "items": ["Der Agent schreibt den Ablauf", { "text": "Braucht klare Vorgaben", "rating": "warning" }] }] } }'
```

- `state` ist `open`, `active`, `done` oder `failed`, ohne Angabe `open`.
- `rating` färbt mit `good`, `warning` oder `bad`. In Spalten bekommt jeder Punkt das
  passende Zeichen. Ein Punkt aus `text` und `rating` hat seine eigene Bewertung.
- `trend` ist die Veränderung und bekommt einen Pfeil. `history` zeichnet 2 bis 24
  frühere Werte als kleine Kurve, der älteste zuerst.

#### Das passende Diagramm

| Frage | `kind` | Besser etwas anderes, wenn … |
| --- | --- | --- |
| Was ist größer? | `bars` | es ein Verlauf über viele Tage ist: `line` |
| Wie entwickelt es sich? | `line` | es nur wenige einzelne Dinge sind: `bars` |
| Woraus besteht das Ganze? | `ring` | die Werte keine Teile eines Ganzen sind: `bars` |
| Wie wird aus einem Betrag ein anderer? | `waterfall` | es um Anteile geht: `ring` |
| Wo fällt etwas auf? | `heatmap` | wenige Zahlen genau gelesen werden sollen: `table` |
| Wie viele bleiben von Stufe zu Stufe? | `funnel` | es Zu- und Abgänge gibt: `waterfall` |
| Hängen zwei Größen zusammen? | `scatter` | eine davon die Zeit ist: `line` |

`bars` und `waterfall` zeigen bis zu 12 Werte, `line` bis zu 31 und `ring` bis zu 8. Die
Grenzen der übrigen Arten stehen in ihren Abschnitten. Agenten finden dieselbe Hilfe über
MCP in der Beschreibung von `kind`.

- Bei Säulen, Linien und Wasserfällen steht eine kurze Einheit wie `%` oder `km` am Betrag.
  Eine längere steht einmal über dem Diagramm, bei 9 bis 12 Werten auch die kurze.
- Ein Ring nennt die Einheit bei jedem Betrag.
- In der Mitte eines Rings steht die Summe, mit `focus` der Anteil. Bei Prozent bleibt sie leer.
- Eine lange Linie nennt nur den Betrag des letzten oder gewählten Punkts.

#### Mehrere Datenreihen

Balken und Linien vergleichen bis zu 5 Reihen, etwa zwei Jahre oder mehrere Regionen.
`series` nennt ihre Namen, und jeder Eintrag hat statt `value` in `values` eine Zahl je Reihe:

```sh
hyprmacctl avatar display set '{ "card": { "title": "Umsatz je Region", "chart": {
  "kind": "bars", "unit": "Mio. €", "series": ["Nord", "Süd"], "stacked": true, "values": [
    { "label": "Q1", "values": [2.1, 1.4] }, { "label": "Q2", "values": [2.6, 1.2] },
    { "label": "Q3", "values": [2.4, 1.9] }, { "label": "Q4", "values": [4.3, 2.2] }] } } }'
```

Ohne `stacked` stehen die Balken nebeneinander, mit `"stacked": true` übereinander und mit
ihrer Summe. Linien werden damit zu gestapelten Flächen. Über dem Diagramm stehen die Namen
in ihren Farben. Mit `focus` wählst du einen Eintrag, dann nennt jeder Name auch seinen
Betrag. Gestapelte Werte beginnen bei 0, und ein Ring hat nur eine Reihe.

#### Balken im Raum

Mit `"solid": true` treten die Balken als leuchtende Quader aus dem Glas heraus, auch mit
mehreren Reihen oder gestapelt. Am besten wirkt das auf einer großen Anzeige:

```sh
hyprmacctl avatar display set '{ "size": "cinema", "card": { "title": "Umsatz je Quartal",
  "chart": { "kind": "bars", "solid": true, "unit": "Mio. €", "values": [
    { "label": "Q1", "value": 2.1 }, { "label": "Q2", "value": 2.6 },
    { "label": "Q3", "value": 2.4 }, { "label": "Q4", "value": 4.3 }] } } }'
```

Beim Vergrößern mit `zoom` und beim Wechsel der Folie sinken die Quader ins Glas zurück und
kommen danach wieder hervor. Linien und Ringe bleiben flach.

#### Wasserfall

`waterfall` zeigt, wie aus einem Betrag ein anderer wird, etwa aus dem Umsatz der Gewinn:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "Vom Umsatz zum Gewinn",
  "chart": { "kind": "waterfall", "solid": true, "unit": "Mio. €", "values": [
    { "label": "Umsatz", "value": 120 }, { "label": "Material", "value": -48 },
    { "label": "Personal", "value": -31 }, { "label": "Förderung", "value": 9 },
    { "label": "Gewinn", "total": true }] } } }'
```

Jeder `value` ist eine Veränderung. Sein Balken beginnt dort, wo der vorige aufhört: grün nach
oben, rot nach unten. Ein Eintrag mit `"total": true` hat keinen `value`. Er zeigt die Summe bis
dahin und steht wieder auf der Grundlinie. Ändert sich ein Betrag, wandern alle folgenden mit.

#### Heatmap

`heatmap` färbt eine Tabelle ein. So fällt auf, wo etwas Besonderes ist, etwa zu welcher Stunde
viele Anrufe kommen:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "Wann ist viel los?",
  "chart": { "kind": "heatmap", "unit": "Anrufe", "series": ["8 Uhr", "11 Uhr", "14 Uhr", "17 Uhr"], "values": [
    { "label": "Montag", "values": [12, 48, 31, 9] },
    { "label": "Mittwoch", "values": [8, 35, 40, 14] },
    { "label": "Freitag", "values": [15, 52, 18, 3] }] } } }'
```

Jeder Eintrag ist eine Zeile, `series` nennt 2 bis 24 Spalten. Bis zu 12 Zeilen haben Platz. Je
heller eine Zelle, desto höher ihr Wert. Die Skala darüber reicht vom kleinsten bis zum größten.
Bei sehr vielen Zellen entfallen die Zahlen, und nur manche Spalten tragen einen Namen. `focus` und
`shown` zählen die Zeilen.

#### Trichter

`funnel` zeigt, wie viele von Stufe zu Stufe übrig bleiben, etwa vom Besuch bis zum Kauf:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "Vom Besuch zum Kauf",
  "chart": { "kind": "funnel", "values": [
    { "label": "Besuche", "value": 12400 }, { "label": "Warenkorb", "value": 3100 },
    { "label": "Kasse", "value": 1240 }, { "label": "Kauf", "value": 868 }] } } }'
```

Jeder `value` ist die Menge auf dieser Stufe, nicht die Veränderung. Zwischen zwei Stufen steht,
welcher Anteil weitergeht. Ein Trichter hat 2 bis 8 Stufen und nur Werte ab 0.

#### Streudiagramm

`scatter` zeigt, ob zwei Größen zusammenhängen und wer aus der Reihe fällt, etwa Preis und Bewertung:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "Teuer heißt nicht besser",
  "chart": { "kind": "scatter", "series": ["Preis in €", "Bewertung", "Verkäufe"], "values": [
    { "label": "Alpha", "values": [199, 3.1, 420] }, { "label": "Beta", "values": [349, 3.9, 310] },
    { "label": "Gamma", "values": [499, 4.4, 280] }, { "label": "Delta", "values": [1199, 3.2, 60] }] } } }'
```

Jeder Eintrag ist ein Punkt, 2 bis 24 haben Platz. `series` nennt erst die Achse nach rechts, dann die
nach oben. Ein dritter Name ist freiwillig: Seine Zahl ab 0 bestimmt die Fläche des Punkts. Einheiten
gehören in die Namen, `unit` gibt es hier nicht. Wird es eng, fehlen einzelne Beschriftungen. Mit
`focus` erscheint der Name des gewählten Punkts immer, dazu stehen seine Werte an beiden Achsen.

#### Abläufe und Architektur

`flow` zeichnet Kästen mit Pfeilen, etwa für einen Prozess, eine Entscheidung, ein
Organigramm oder die Architektur eines Systems. Du nennst nur, was wohin führt. Die Bühne
ordnet alles so an, dass die Schrift möglichst groß bleibt.

```sh
hyprmacctl avatar display set '{ "card": { "title": "Vom Gedanken zum Release",
  "flow": { "nodes": ["Idee", "Entwurf", "Review", "Release"] } } }'
hyprmacctl avatar display set '{ "card": { "title": "So kommt eine Bestellung an", "flow": {
  "nodes": [
    { "id": "shop", "text": "Webshop", "shape": "round" },
    { "id": "api", "text": "API", "note": "82 ms", "rating": "good" },
    { "id": "paid", "text": "Bezahlt?", "shape": "decision" },
    { "id": "db", "text": "Bestellungen", "shape": "store" },
    { "id": "mail", "text": "Erinnerung" }],
  "links": [
    { "from": "shop", "to": "api", "text": "HTTPS", "active": true },
    { "from": "api", "to": "paid" },
    { "from": "paid", "to": "db", "text": "ja" },
    { "from": "paid", "to": "mail", "text": "nein" }] } } }'
hyprmacctl avatar display set '{ "card": { "title": "Darf es live gehen?",
  "flow": "flowchart LR\n test{Tests grün?} -->|ja| live[(Live)]\n test -->|nein| fix[Nachbessern]" } }'
```

| Feld | Bedeutung |
| --- | --- |
| `nodes` | Bis zu 12 Kästen, am besten nicht mehr als 8. Ein Kasten ist ein Text oder ein Objekt aus `text`, `id`, `note`, `shape` und `rating`. |
| `links` | Bis zu 24 Pfeile mit `from` und `to`, dazu `text` und `active`. Fehlt `links`, führt jeder Kasten zum nächsten. |
| `id` | Kurzer Name für die Pfeile. Ohne `id` gilt der Text des Kastens. |
| `note` | Kleine Zeile unter dem Text, etwa eine Technik oder eine Dauer. |
| `shape` | `box`, `round` für Anfang und Ende, `decision` für eine Frage oder `store` für einen Datenspeicher. |
| `rating` | Färbt den Kasten mit `good`, `warning` oder `bad`. |
| `active` | `true` lässt Licht den Pfeil entlanglaufen. |

Die Kästen erscheinen in der Reihenfolge von `nodes`, ein Pfeil kommt mit seinem zweiten
Kasten. Mit `shown` und `focus` erklärst du sie nacheinander. Schickst du die Karte mit
anderen Werten in `note`, `rating` oder `active`, bleibt alles an seinem Platz. So zeigt
ein Architekturbild auch, wo es gerade klemmt.

Statt des Objekts nimmt `flow` auch ein `flowchart` in der Schreibweise von
[Mermaid](https://mermaid.js.org/syntax/flowchart.html). Richtung, Farben und Gruppen darin
haben keine Wirkung, `note`, `rating` und `active` gibt es nur im Objekt.

#### Zeitstrahl und Projektplan

`timeline` zeigt bis zu 10 Einträge mit Datum. Haben alle nur einen Anfang, stehen sie als
Ereignisse auf einer Linie, etwa für eine Geschichte oder einen Fahrplan. Sobald ein
Eintrag mit `to` ein Ende hat, wird daraus ein Projektplan mit einem Balken je Zeitraum.
Einträge ohne `to` sind darin Meilensteine:

```sh
hyprmacctl avatar display set '{ "card": { "title": "Der Umzug", "timeline": {
  "today": "2026-03-10", "entries": [
    { "text": "Planung", "from": "2026-01-12", "to": "2026-02-13", "state": "done" },
    { "text": "Umzug der Daten", "from": "2026-02", "to": "2026-04", "state": "active" },
    { "text": "Alles läuft", "from": "2026-05-04", "state": "open", "note": "Feiern!" }] } } }'
```

| Feld | Bedeutung |
| --- | --- |
| `text` | Name des Eintrags. |
| `from` | Ein Tag wie `2026-03-14`, ein Monat wie `2026-03` oder ein Jahr wie `2026`. |
| `to` | Letzter Tag, Monat oder letztes Jahr eines Zeitraums, in derselben Schreibweise. |
| `state` | Färbt den Eintrag als `open`, `active`, `done` oder `failed`. |
| `note` | Kurze Bemerkung, etwa ein Ort oder eine Dauer. |
| `today` | Neben `entries`: Eine Marke zeigt dieses Datum als heute. |

Ereignisse stehen in der Reihenfolge ihrer Daten. Liegen sie dicht beieinander, rücken sie
auseinander, bis alle Texte Platz haben. Die Zeilen eines Plans behalten deine Reihenfolge.
Schickst du die Karte mit anderen Daten, Zuständen oder einem neuen `today`, gleiten Balken
und Marke an ihren neuen Platz.

#### Ablauf zwischen Systemen

`sequence` zeigt, wer wen in welcher Reihenfolge aufruft, etwa bei einer Anmeldung:

```sh
hyprmacctl avatar display set '{ "size": "large", "shown": 2, "card": { "title": "How the app signs in", "sequence": {
  "actors": ["App", "Sign-in", "API"], "messages": [
    { "from": "App", "to": "Sign-in", "text": "Fetch a token" },
    { "from": "Sign-in", "to": "App", "text": "Short-lived token", "reply": true },
    { "from": "App", "to": "API", "text": "Read the list with the token" },
    { "from": "API", "to": "API", "text": "Check the rights" }] } } }'
```

Platz haben 2 bis 6 Beteiligte in `actors` und 16 Schritte in `messages`. Die Bühne nummeriert die
Schritte. `reply` zeichnet eine Antwort gestrichelt, gleiche Namen in `from` und `to` einen eigenen
Schritt. `rating` färbt einen Schritt, etwa wenn er fehlschlägt. Mit `shown` erklärst du einen
Schritt nach dem anderen, mit `focus` hebst du einen hervor.

Statt der Felder nimmt `sequence` auch ein `sequenceDiagram` von
[Mermaid](https://mermaid.js.org/syntax/sequenceDiagram.html) als Text. Notizen, Schleifen und
Gruppen darin werden übergangen.

#### Entscheidungen

`decisions` sammelt, was jemand entscheiden muss. Jede Frage hat eine Nummer, sodass „1 ja,
2 nein“ als Antwort genügt. Rechts daneben steht, was du empfiehlst:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "What I need from you", "decisions": [
  { "text": "May the new search go live?", "proposal": "Yes, today", "note": "Then the move can begin" },
  { "text": "How long does the old search keep running?", "proposal": "Two weeks" },
  { "text": "What do we call it?" }] } }'
```

| Feld | Bedeutung |
| --- | --- |
| `text` | Die Frage, höchstens 120 Zeichen. |
| `proposal` | Dein Vorschlag mit höchstens 60 Zeichen. Ohne ihn wartet ein leerer Rahmen auf die Antwort. |
| `note` | Was daraus folgt oder warum. |
| `answer` | Die Antwort. Sie ersetzt den Vorschlag, und die Frage bekommt einen Haken. |

Schicke die Karte nach jeder Entscheidung noch einmal mit `answer`. Alles andere bleibt dabei
an seinem Platz.

#### Wer ist am Zug?

`board` ordnet Aufgaben oder Pull Requests danach, wer als Nächstes etwas tun muss:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "Who is next?", "board": {
  "lanes": ["You", "CI", "Review"], "entries": [
    { "text": "#12 New search", "lane": "CI", "note": "waits for the Mac build", "rating": "warning" },
    { "text": "#14 Moving the data", "lane": "You", "note": "waits for approval" },
    { "text": "#15 Remove the old search", "lane": "You", "note": "only after #12" }] } } }'
```

`lanes` nennt die Spalten von links nach rechts. Jeder Eintrag hat einen `text` und in `lane` den
Namen seiner Spalte, dazu auf Wunsch `note` und `rating`. Neben jeder Spalte steht die Zahl ihrer
Aufgaben. Schickst du die Karte mit einer anderen `lane`, gleitet die Aufgabe hinüber, und die
anderen rücken nach. Mit 2 oder 3 Spalten bleibt alles groß. Stehen sehr viele Aufgaben in einer
Spalte, entfallen die Bemerkungen.

#### Statusmatrix

`matrix` zeigt auf einen Blick, was geprüft ist oder was wo läuft:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "What has been checked?", "matrix": {
  "columns": ["Tests", "Lab", "Production"], "rows": [
    { "text": "Sign-in only with a token", "cells": ["yes", "yes", "open"] },
    { "text": "Blocked networks", "cells": ["yes", "partial", "open"] },
    { "text": "Old interface", "cells": ["yes", "no", "none"] }] } } }'
```

| Zelle | Zeichen und Bedeutung |
| --- | --- |
| `yes` | Haken: geprüft oder unterstützt. |
| `partial` | Halbe Scheibe: nur zum Teil. |
| `no` | Kreuz: durchgefallen oder nicht unterstützt. |
| `open` | Leerer Ring: noch nicht geprüft. |
| `none` | Strich: trifft nicht zu. Fehlende Zellen am Ende einer Zeile zählen ebenso. |

Die Zeichen unterscheiden sich auch ohne Farbe. Bis zu 8 Zeilen bleiben groß. Schickst du die Karte
mit anderen Zellen, wechseln nur deren Zeichen. `focus` und `shown` zählen die Zeilen.

#### Vorher und nachher

`changes` zeigt, was eine Änderung gebracht hat. Jede Messung hat ihre eigene Skala, damit
Sekunden keine Millisekunden verdecken:

```sh
hyprmacctl avatar display set '{ "size": "large", "card": { "title": "The list opens faster", "changes": [
  { "text": "Opening the list", "before": 1520, "after": 200, "unit": "ms", "goal": 250, "better": "lower" },
  { "text": "Cache hits", "before": 62, "after": 94, "unit": "%", "better": "higher" }] } }'
```

Das Ergebnis rechnet die Bühne aus: ab dem Doppelten oder der Hälfte einen Faktor wie `7,6×`,
sonst die Änderung in Prozent. Bei Werten in `%` steht statt der Prozentangabe der Abstand in
Prozentpunkten, ohne Einheit. War `before` 0, bleibt das Ergebnis leer. `better` sagt mit `lower` oder `higher`, was eine Verbesserung ist, und
färbt sie grün, eine Verschlechterung rot. `goal` setzt eine Ziellinie. Schickst du die Karte mit
neuen Messwerten, gleiten Balken und Ergebnis dorthin.

#### Songverlauf

`song` zeigt den Aufbau eines Songs: die Lautstärke als Welle, darüber die Abschnitte. So lässt
sich über eine Stelle sprechen, statt sie nur zu beschreiben:

```sh
hyprmacctl avatar display set '{ "size": "large", "focus": 3, "card": { "title": "The build-up is too long", "song": {
  "file": "/Users/me/Music/song.mp3", "at": 70, "sections": [
    { "text": "Intro", "from": 0 }, { "text": "Verse", "from": 18 },
    { "text": "Build-up", "from": 62, "rating": "warning" }, { "text": "Drop", "from": 78 }] } } }'
```

HyprAvatar liest die Lautstärke selbst aus der Datei, etwa MP3, M4A oder WAV, und spielt nichts ab.
`from` ist der Anfang eines Abschnitts in Sekunden. Er dauert bis zum nächsten, höchstens 16 haben
Platz. `at` markiert eine Sekunde. Schickst du die Karte mit einem anderen `at`, gleitet die Marke
dorthin. `focus` und `shown` zählen die Abschnitte. Daneben ist kein Platz für `picture` oder `qr`.

#### Countdown

Ein Countdown läuft weiter, während du anderes auf der Bühne änderst, auch über
einen Neustart hinweg. Am Ende leuchtet er auf, und eine Welle läuft durch das Raster.
In einem Vortrag mit `autoplay` wartet die Folie, bis er abgelaufen ist.

## Vorträge

Ein Vortrag ist eine Reihe von Folien auf einer großen Anzeige. Am einfachsten
nimmst du ein PDF, etwa aus Keynote oder PowerPoint: Wähle im Menü **Vortrag** den
Eintrag **Vortrag öffnen …** oder nenne den absoluten Pfad. Jede Seite wird eine
Folie. Eine Linie unter der Anzeige zeigt, wie weit du bist.

```sh
hyprmacctl avatar deck open '{ "file": "/Users/me/Slides/talk.pdf" }'
hyprmacctl avatar deck go next
hyprmacctl avatar deck go 7
hyprmacctl avatar deck close
```

`next` und `previous` blättern, `first`, `last` oder eine Zahl springen.

`close` räumt die Bühne auf: Alles, was die Folien an Licht, Kamera, Figur, Requisiten und
Hinweisen verändert haben, ist wieder wie vor dem Vortrag. Was du währenddessen selbst
änderst, bleibt. Auch ein neuer Vortrag beginnt auf der aufgeräumten Bühne.

### Vorträge aus Markdown

Du kannst einen Vortrag auch als Text schreiben und die Datei genauso öffnen:

````markdown
---
projection: line
transition: slide
---

# Unser Jahr

Ein kurzer Rückblick

<!-- Alle begrüßen. -->

# Drei Ziele

* Messen
* Verstehen
* Handeln

# Umsatz

![](bilder/umsatz.png)

<!-- say: Das vierte Quartal war das beste. -->

```slide
{ "effect": "sparkle", "commands": [["avatar.light", "stage"]] }
```
````

```sh
hyprmacctl avatar deck open '{ "file": "/Users/me/Slides/jahr.md" }'
```

| Markdown | Auf der Bühne |
| --- | --- |
| Überschrift oder `---` | Beginnt eine Folie. Die Überschrift ist ihr Titel. |
| Absatz oder Zitat | Text der Karte. Vor einer Liste, einer Tabelle oder Quelltext steht er darüber, danach darunter. |
| Text zwischen zwei Listen | Meldet einen Fehler. Rücke die Punkte unter eigene Punkte ein oder beginne eine neue Folie. |
| Neuer Absatz, `<br>`, zwei Leerzeichen am Zeilenende | Neue Zeile. |
| Liste mit `-` oder Zahlen | Alle Punkte auf einmal, mit Zahlen nur bei einer nummerierten Liste. |
| Liste mit `*` | Die Punkte erscheinen mit `next` nacheinander. |
| Eingerückte Punkte | Haben 2 oder 3 Punkte mit `-` oder `*` alle eigene Unterpunkte, stehen sie als Spalten nebeneinander. Sonst folgen die Unterpunkte in derselben Zeile. |
| `- [x]` und `- [ ]` | Erledigte und offene Schritte. |
| Tabelle, Codeblock | Tabelle und Quelltext auf der Karte. |
| `![](bild.png)` | Allein füllt das Bild oder Video die Anzeige, sonst steht das Bild auf der Karte neben dem Text. Der Pfad gilt ab dem Ordner der Datei. |
| Mehrere Bilder | 2 bis 4 stehen nebeneinander. Der Text in `![Vorher](a.png)` ist die Beschriftung. |
| Codeblock `mermaid` | Ein `flowchart` wird als [Ablauf](#abläufe-und-architektur) gezeichnet, ein `sequenceDiagram` als [Ablauf zwischen Systemen](#ablauf-zwischen-systemen), sofern es auf eine Karte passt. Andere Diagramme erscheinen als Quelltext. |
| `<!-- Text -->` | Notizen für dich. |
| `<!-- say: Text -->` | Diesen Text [spricht](#sprechen) die Figur. |
| Codeblock `slide` | Alle weiteren Felder einer Folie als JSON, etwa Gesten, Effekte und `commands`. |

Zwischen zwei `---` am Anfang der Datei stehen Angaben für den ganzen Vortrag, je
Zeile eine: `design`, `size`, `side`, `projection`, `transition`, `autoplay`, `loop` und `seconds`. `title`,
`author` und `date` dürfen dort auch stehen und haben keine Wirkung. Eine Karte zeigt
nur einen Inhalt, also etwa eine Liste oder eine Tabelle. Auf eine Folie passen bis zu
8 Punkte mit je 160 Zeichen, 8 Schritte mit je 100 Zeichen, 8 Tabellenzeilen mit
6 Spalten, 20 Zeilen Quelltext oder 500 Zeichen Text. Bilder müssen auf diesem Mac
liegen. Passt etwas nicht, nennt die Antwort die betroffenen Folien. Ein
Beispiel zum Abwandeln ist [`Examples/avatar-talk.md`](../Examples/avatar-talk.md).

### Eigene Folien

Für volle Kontrolle übergibst du eine Liste. Jede Folie hat die Felder des
[Präsentationsdisplays](#präsentationsdisplay):

```sh
hyprmacctl avatar deck open '{ "projection": "unfold", "transition": "slide", "slides": [
  { "projection": "line", "card": { "label": "Willkommen", "title": "Unser Jahr" }, "notes": "Alle begrüßen.", "gesture": "wave" },
  { "card": { "title": "Drei Ziele", "items": ["Messen", "Verstehen", "Handeln"] }, "shown": 1 },
  { "file": "/Users/me/Slides/sales.png", "notes": "Erst das ganze Bild zeigen." },
  { "point": { "x": 0.8, "y": 0.4 }, "zoom": 2, "notes": "Dann das vierte Quartal." }] }'
```

| Feld | Bedeutung |
| --- | --- |
| `file` | Absoluter Pfad eines PDF mit bis zu 200 Seiten, einer Markdown-Datei oder einer JSON-Datei mit diesen Feldern. |
| `slides` | Statt einer Datei bis zu 200 Folien. |
| `notes` | Je Folie der Text, den du sagen willst. Die Bühne zeigt ihn nicht, `avatar.deck.go` gibt ihn zurück. |
| `gesture`, `effect` | Je Folie eine Geste und ein [Effekt](HyprAvatar.md#effekte), die beim Erscheinen einmal laufen. |
| `say` | Je Folie der Text, den die Figur beim Erscheinen [spricht](#sprechen). |
| `silent`, `subtitles` | Je Folie mit `say`: `"silent": true` bewegt nur die Lippen, ohne Ton und ohne Kosten für die Stimme. `"subtitles": false` blendet die Worte nicht ein. |
| `blank` | `true` schließt die Anzeige, bis eine Folie wieder `file` oder `card` hat. |
| `cut` | `true` macht aus dem Wechsel zu dieser Folie einen [harten Schnitt](#harter-schnitt). |
| `commands` | Je Folie bis zu 12 Bühnenbefehle, die beim Erscheinen laufen. |
| `autoplay` | `true` blättert von selbst weiter. |
| `take` | ID einer Figur aus einer Aufnahme, die [den Vortrag hält](#vortrag-zu-einer-aufnahme). Je Folie nennt `at` die Stelle. |
| `slide` | Nummer der Folie, mit der es losgeht, etwa um nach einer Korrektur weiterzumachen. Licht, Kamera und Requisiten stehen dann so, wie die Folien davor sie hinterlassen. |
| `loop` | `true` beginnt nach der letzten Folie von vorn, etwa für einen Messestand. |
| `seconds` | Dauer einer Folie beim Ablauf von selbst, 0,5 bis 600. Gilt für alle Folien ohne `say`, Countdown und Video und lässt sich je Folie setzen. Punkte, die nacheinander erscheinen, teilen sich die Zeit. |
| `size` | `normal`, `large` oder `cinema`. Ohne Angabe `large`. Eine Folie kann für sich eine andere Größe haben. |
| `side`, `projection`, `transition` | Wie beim Präsentationsdisplay, für alle Folien ohne eigene Angabe. |
| `design` | ID eines installierten [Firmendesigns](AvatarAddons.md#ein-firmendesign) mit Farben, Logo und Schrift für alle Karten des Vortrags. `hologram` ist das gewohnte Aussehen. |

- Beginnt eine Karte mit `"shown": 1`, deckt `next` erst ihre übrigen Einträge auf.
  Die Figur zeigt dabei auf den neuen Eintrag.
- Eine Folie ohne `file` und `card` setzt die vorige fort, etwa mit einem Detail oder nur
  mit Regie wie `commands`, `gesture` oder `seconds`. Vor der ersten Folie mit Inhalt ist
  keine Anzeige zu sehen.
- Mit `avatar.display.set` schiebst du etwas ein, mit `avatar.display.remove`
  blendest du die Anzeige aus. `next` macht danach im Vortrag weiter.

Mit `commands` führt eine Folie Regie: Licht, Szene, Kamera, Wege, Gesten, Stimmung,
Effekte, Figuren, Räume, Requisiten und [Hinweise](HyprAvatar.md#hinweise). Jeder Befehl ist eine Liste aus Name und Werten:

```sh
hyprmacctl avatar deck open '{ "slides": [
  { "card": { "title": "Guten Abend" }, "commands": [["avatar.light", "stage"], ["avatar.gesture", "bow"]] },
  { "card": { "number": { "value": 1000, "unit": "Gäste" } }, "effect": "fireworks",
    "commands": [["avatar.light", "holodeck"], ["avatar.move", -0.4, 0.6]] }] }'
```

Klappt ein Befehl nicht, etwa weil eine Requisite fehlt, geht der Vortrag trotzdem
weiter. Schon beim Öffnen probiert HyprAvatar alle Befehle auf einer Kopie der Szene
und nennt in `problems`, was nicht klappen wird. Blätterst du zurück oder springst du,
steht die Bühne wieder so da, wie sie zu der Folie gehört. Gesten, Effekte und Hinweise
übersprungener Folien bleiben aus.

Für automatisch umgeblätterte Folien nennt `avatar.status` unter `problems` bis zu zehn
verschiedene aktuelle Meldungen. Beim Beenden oder Ersetzen des Vortrags leert HyprAvatar
die Liste.

#### Harter Schnitt

`"transition": "cut"` wechselt nur das Bild auf der Anzeige. Mit `"cut": true` springt die ganze
Bühne um: Raum, Figur, Requisiten, Kamera und Anzeige stehen im ersten Bild fertig da, auch in
einem [Film](#film) ab dem ersten Bild. Erst dann beginnen `gesture`, `effect` und `say`. Was
`commands` startet, etwa ein Glücksrad, ist im ersten Bild schon zur Ruhe gekommen. Soll man es
sehen, gehört es in die nächste Folie. Nur auf Wegen von mehr als etwa sieben Metern ist die Figur
noch unterwegs.

```sh
hyprmacctl avatar deck open '{ "autoplay": true, "slides": [
  { "cut": true, "seconds": 3, "gesture": "wave", "commands": [["avatar.light", "day"], ["avatar.camera", "half"]] },
  { "cut": true, "seconds": 3, "commands": [["avatar.light", "night"], ["avatar.camera", "wide"]] },
  { "say": "La la la la la.", "silent": true, "subtitles": false }] }'
```

Live bleibt das letzte Bild stehen, bis alles geladen ist, höchstens etwa fünf Sekunden. Ein
Film zeigt davon nichts.

Mit `autoplay` läuft der Vortrag ohne dich. Eine Folie bleibt so lange stehen, wie
die Figur spricht. Ohne `say` und `seconds` richtet sich die Dauer nach der Zahl der
Einträge:

```sh
hyprmacctl avatar deck open '{ "autoplay": true, "seconds": 6, "slides": [
  { "card": { "title": "Unser Jahr" }, "say": "Willkommen! Hier ist unser Jahr in einer Minute.", "gesture": "wave" },
  { "card": { "title": "Drei Ziele", "items": ["Messen", "Verstehen", "Handeln"] }, "shown": 1 },
  { "card": { "title": "Eure Bewertung", "number": { "value": 4.8, "unit": "Sterne" } }, "say": "Und so zufrieden seid ihr.", "effect": "sparkle" }] }'
hyprmacctl avatar deck go pause
hyprmacctl avatar deck go play
```

Eine fertige Show von einer Minute zum Ansehen und Abwandeln liegt in
[`Examples/avatar-show.json`](../Examples/avatar-show.json). Du öffnest sie im
Menü, mit `file` oder so:

```sh
hyprmacctl avatar deck open "$(cat Examples/avatar-show.json)"
```

Ein Lagebericht mit [Tafel](#wer-ist-am-zug), [Statusmatrix](#statusmatrix),
[Messungen](#vorher-und-nachher) und [Entscheidungen](#entscheidungen) liegt in
[`Examples/avatar-status.json`](../Examples/avatar-status.json). Ein Agent kann damit den Stand
seiner Arbeit vorstellen. Er läuft nicht von selbst, du blätterst mit `next`.

`playing` in der Antwort zeigt, dass der Vortrag läuft, `seconds` beim Öffnen nennt seine
Länge. Fünf Sekunden nach der letzten Folie endet er von selbst und räumt die Bühne auf.
Mit `pause` bleibt er stehen, ebenso nach einem Neustart. Mit `"loop": true` beginnt er
stattdessen von vorn und läuft, bis du ihn anhältst. Blätterst du selbst, läuft er von dort
weiter. `play` auf der letzten Folie startet den Vortrag noch einmal.

Die Antwort nennt mit `slide`, `of` und `notes` die Stelle im Vortrag, ebenso
`scene.deck` in `avatar.status`. Deckt eine Folie ihre Einträge nacheinander auf, kommen
`step` und `steps` dazu. `last` steht dabei, wenn nichts mehr folgt. Der Vortrag übersteht einen Neustart. Die
Tasten legst du in der [Konfiguration](HyprAvatar.md#lua-konfiguration) von HyprAvatar fest:

```lua
bind("right", "avatar.deck.go", "next")
bind("pagedown", "avatar.deck.go", "next")
```

Im Bühnenfenster gehen auch Tasten ohne Zusatztaste. `pagedown` und `pageup`
senden die meisten Presenter-Klicker.

### Vortrag zu einer Aufnahme

Eine [Aufnahme von dir](HyprAvatar.md#aufnahme-als-figur) kann den Vortrag selbst halten. Du sprichst im Video,
und die Folien erscheinen zu deinen Worten:

```sh
hyprmacctl avatar deck open '{ "take": "speaker", "slides": [
  { "card": { "title": "Unser Jahr" } },
  { "card": { "title": "Zwei Ziele", "items": ["Schneller", "Einfacher"] }, "shown": 1,
    "at": ["Zuerst werden wir schneller", "danach einfacher"] },
  { "card": { "title": "Danke" }, "at": 24.5 }] }'
```

`take` ist die ID der Figur. Sie kommt auf die Bühne und spricht mit ihrem eigenen Ton und mit Untertiteln.
`at` legt fest, wann eine Folie erscheint:

- Ein Text sind die ersten Worte, zu denen sie gehört, genau wie in `avatar.take.transcript`. Satzzeichen
  sowie Groß- und Kleinschreibung sind egal. HyprAvatar sucht sie hinter der Stelle der vorigen Folie.
- Eine Zahl nennt die Sekunde der Aufnahme.
- Eine Liste nennt bei `"shown": 1` die Stelle für jeden Eintrag, der nacheinander erscheint.

Die erste Folie beginnt mit der Aufnahme und braucht kein `at`, die letzte bleibt bis zu deren Ende. Zwischen zwei
Stellen liegt mindestens eine halbe Sekunde. Der Vortrag blättert immer von selbst um, `say` und `seconds` gibt
es darin nicht. Findet HyprAvatar die Worte nicht, nennt der Fehler die Folie.

Blätterst du selbst, springt die Aufnahme mit. `pause` hält beide an, `play` beginnt wieder bei der aktuellen
Folie. Stelle die Figur live am besten vorher mit `avatar.use` auf die Bühne, sonst beginnt ihr Ton schon, während
sie noch erscheint. Ein Film zeigt sie von Anfang an. Ohne Untertitel läuft der Vortrag mit
`"commands": [["avatar.addon.call", "speaker", "subtitles", { "shown": false }]]` in der ersten Folie. Als
[Film](#film) exportierst du ihn wie jeden anderen Vortrag.

Einen Agent bittest du zum Beispiel: „Lies das Transkript von speaker und baue passende Folien dazu.“

## Film

`avatar.film.export` macht aus einem Vortrag ein MP4 mit Bild und Ton (H.264 und AAC):

```sh
hyprmacctl avatar film export '{ "file": "/Users/me/Movies/jahr.mp4" }'
hyprmacctl avatar film export '{ "file": "/Users/me/Movies/hochformat.mp4", "width": 1080, "height": 1920, "fps": 60,
  "deck": { "file": "/Users/me/Slides/jahr.md" } }'
hyprmacctl avatar status
hyprmacctl avatar film cancel
```

| Feld | Bedeutung |
| --- | --- |
| `file` | Absoluter Pfad der neuen Datei mit der Endung `.mp4`, für [Folien](#folien-als-pdf) `.pdf`. Der Ordner muss schon da sein. |
| `deck` | Ein Vortrag mit den Feldern von `avatar.deck.open`. Ohne Angabe wird der offene Vortrag von der ersten Folie an gefilmt. |
| `width`, `height` | Größe in Bildpunkten, gerade Zahlen von 240 bis 3840. Ohne Angabe 1920 × 1080. |
| `fps` | Bilder je Sekunde, 12 bis 60. Ohne Angabe 30. |
| `replace` | `true` ersetzt eine vorhandene Datei. Sonst lehnt HyprAvatar den Auftrag ab. |
| `check` | `true` prüft nur: Die Antwort nennt Länge und `problems`, eine Datei entsteht nicht. |

Der Film entsteht auf einer eigenen Bühne im Hintergrund, die kein Fenster hat. Die sichtbare
Bühne kannst du währenddessen weiter benutzen. Der Befehl antwortet sofort und nennt mit
`seconds` die Länge und in `problems`, welche Befehle der Folien nicht klappen werden.
`film` in `avatar.status` zeigt danach `state` (`running`, `done`, `failed` oder `cancelled`),
`progress` von 0 bis 1, `file` und bei einem Fehler `error`. Am Ende erscheint ein Hinweis auf
der Bühne. Erst dann liegt die Datei an ihrem Platz.

- Der Vortrag läuft im Film immer von selbst, auch ohne `autoplay`, und nur einmal, auch
  mit `loop`. Wie lange eine Folie steht, richtet sich nach denselben Regeln wie live.
- Der Film des offenen Vortrags startet bei Folie 1. Hast du dort auch live
  begonnen, übernimmt der Film die tatsächlich sichtbare Projektion dieser Folie.
  Das gilt auch, wenn die Platte beim Vortragsbeginn schon offen war. Bist du
  live später eingestiegen, beginnt der Film mit der Vorgabe für Folie 1 oder
  automatisch mit `unfold`.
  Zeigt Folie 1 nichts auf der Anzeige, gilt im Film die Vorgabe der ersten Folie mit
  Inhalt oder automatisch `unfold`.
- Ein separat angegebener Vortrag beginnt mit einer eigenen Folge ab `unfold`
  oder der vorgegebenen Projektion und kann mit `slide` später einsetzen.
  Überspringst du live Folien oder schließt die Anzeige zwischendurch, kann
  sich die Folge der Öffnungen vom Film unterscheiden.
- Der Film beginnt mit dem Raum, dem Licht und den Requisiten, die vor dem Vortrag auf der
  Bühne standen. Offene Hinweise kommen nicht hinein. Er endet mit der letzten Folie.
- Mit einer [Stimme](#stimme) wartet der Export, bis alle Sätze da sind. Fehlt einer, bricht
  er mit dem Grund ab. Ohne Stimme bekommt der Film eine stumme Tonspur. Wählst du inzwischen
  auf der Bühne eine andere Stimme, behält der Film die vom Beginn des Exports. Fragt macOS
  noch, ob HyprAvatar den Schlüssel lesen darf, wartet der Film auf deine Antwort.
- Videos auf dem Display laufen mit, aber wie auf der Bühne ohne Ton.
- Es entsteht immer nur ein Film oder PDF. Beendest du die App, geht der halbe verloren.

Auf einem Apple-Silicon-Mac dauert der Export in 1920 × 1080 mit 30 Bildern je Sekunde etwa
halb so lange wie der Vortrag. Im Menü findest du ihn unter **Vortrag → Als Film exportieren …**.

## Folien als PDF

Endet `file` auf `.pdf`, schreibt derselbe Befehl die Folien des Vortrags in ein PDF:

```sh
hyprmacctl avatar film export '{ "file": "/Users/me/Documents/jahr.pdf" }'
hyprmacctl avatar film export '{ "file": "/Users/me/Documents/jahr.pdf", "replace": true,
  "deck": { "file": "/Users/me/Slides/jahr.md" } }'
```

Jede Folie bekommt eine Seite im Format 16:9, ohne Figur und Raum. `deck` und `replace`
gelten wie beim Film, `width`, `height` und `fps` gibt es nur dort. Statt `seconds` nennt die
Antwort mit `pages` die Zahl der Seiten. Auch `avatar.status`, der Hinweis am Ende und
`avatar.film.cancel` arbeiten wie beim Film.

Auch beim PDF-Export prüft HyprAvatar die Folienbefehle nach dem Zeitplan des Films.
Versuchst du etwa, das Glücksrad während der Drehung mit `fill` neu zu befüllen, steht
der Fehler in `problems`, selbst wenn die PDF-Seite nur die Karte zeigt.

- Eine Karte zeigt alle ihre Einträge auf einmal und in voller Helligkeit, auch wenn der
  Vortrag sie mit `shown` nacheinander aufdeckt oder mit `focus` einen hervorhebt.
- Folien ohne Anzeige haben keine Seite.
- Folien, die nur ein weiteres Detail derselben Folie zeigen, teilen sich eine Seite. Ändern
  sich die Werte einer Karte oder das Design, bekommt der neue Stand seine eigene.
- Ein Bild erscheint ganz, auch wenn der Vortrag hineinzoomt. Von einem Video bleibt das erste
  Bild, ein Timer zeigt seine volle Zeit.
- Der Text der Karten lässt sich im PDF suchen und kopieren.
- `say`, `notes` und `commands` stehen nicht im PDF. Der Export wartet deshalb auch nicht auf
  die Stimme.

Im Menü findest du ihn unter **Vortrag → Folien als PDF exportieren …**.

## Sprechen

Die Figur spricht mit Lippenbewegung und kleinen Gesten. Der Text erscheint Satz für
Satz als Untertitel, das aktuelle Wort leuchtet auf. Mit einer [Stimme](#stimme) spricht
sie laut, Lippen und Untertitel folgen dann dem Ton.

```sh
hyprmacctl avatar say 'Hallo zusammen! Heute zeige ich euch drei Dinge.'
hyprmacctl avatar silence
```

`avatar.say` nimmt bis zu 4.000 Zeichen und nennt mit `seconds` die Dauer. Ein neuer
Text löst den alten ab. Mit [Regieanweisungen](#regieanweisungen) wie `[flüsternd]` änderst du
die Sprechweise. Währenddessen kannst du Gesten, Folien und Effekte abspielen.

### Selbst durch die Figur sprechen

Die Figur kann die Lippen auch zu deiner eigenen Stimme bewegen, etwa in einer
Videokonferenz oder Aufnahme. Wähle im Menü **Figur → Lippen folgen dem Mikrofon**
oder rufe den Befehl auf:

```sh
hyprmacctl avatar microphone on
hyprmacctl avatar microphone off
```

`toggle` wechselt zwischen beidem und passt gut zu einem [Tastenkürzel](Lua.md#hypravatar).
Beim ersten Mal fragt macOS, ob HyprAvatar das Mikrofon benutzen darf. HyprAvatar nimmt das
Mikrofon, das in den Systemeinstellungen als Eingabe gewählt ist. Wechselst du es, schalte
den Modus einmal aus und wieder an.

Die Mundformen entstehen auf deinem Mac allein aus Klang und Lautstärke, unabhängig von der
Sprache. **Der Ton wird weder aufgezeichnet noch verschickt**, und Untertitel erscheinen
nicht. Laute wie A, E, I, O, U und S sehen verschieden aus. Ein M oder N erkennt die Figur nur
daran, dass es leiser ist. An gleichmäßiges Rauschen gewöhnt sie sich, bei Musik oder anderen
Stimmen im Raum bewegt sie die Lippen mit.

Spricht die Figur selbst mit `avatar.say`, hört sie solange nicht zu, damit sie sich nicht
über den Lautsprecher nachspricht. Der Modus endet mit `avatar.scene.reset` und beim Beenden
der App. Fehlt das Mikrofon oder die Erlaubnis, endet er ebenfalls, und ein Hinweis nennt den
Grund. Ein [Film](#film) bewegt die Lippen nur zu den Worten seiner Folien.

Mit [Mach mich nach](HyprAvatar.md#mach-mich-nach) übernimmt die Figur dazu deinen Kopf, dein Blinzeln und dein
Lächeln.

## Stimme

Die Figur spricht mit einem Sprachmodell von Google, mit einer Stimme aus deinem Konto bei
[ElevenLabs](#elevenlabs) oder mit einer [eigenen Stimme](#eigene-stimmen) von OpenAI. Modell, Stimme und Sprache wählst du im Menü **Stimme**, per Befehl oder in der Lua-Datei:

| Modell | Eigenschaften | Schlüssel |
| --- | --- | --- |
| `Chirp3-HD` | Natürlich und gleichmäßig. Ohne Angabe spricht „Kore“ in der Sprache der App. | Google Cloud |
| `gemini-3.8-flash-tts` | Folgt [Regieanweisungen](#regieanweisungen) und spielt am ausdrucksvollsten. | Gemini API |
| `gemini-3.8-flash-lite-tts` | Folgt ebenfalls Regieanweisungen, ist schneller und günstiger. | Gemini API |
| `openai-sound` | Spricht mit [Stimmen, die du selbst beschreibst](#eigene-stimmen), und folgt Regieanweisungen. | Keiner, nutzt dein ChatGPT-Abo |
| `eleven_v4` | Das ausdrucksvollste Modell von [ElevenLabs](#elevenlabs), folgt Regieanweisungen. | ElevenLabs |
| `eleven_flash_v2_5` | Schneller und günstiger, spricht aber immer gleich. | ElevenLabs |

```sh
hyprmacctl avatar voice list
hyprmacctl avatar voice set '{ "model": "gemini-3.8-flash-tts", "voice": "Puck" }'
hyprmacctl avatar voice set '{ "language": "en-GB", "style": "ruhig und freundlich" }'
```

| Feld | Bedeutung |
| --- | --- |
| `figure` | Die Figur, die diese Stimme bekommt, etwa `axo`. Ohne Angabe die auf der Bühne. |
| `model` | Eines der sechs Modelle. |
| `voice` | Eine von 30 Stimmen, die alle Google-Modelle kennen, oder die ID einer eigenen oder einer von ElevenLabs. Eine ID wählt ihr Modell gleich mit. `avatar.voice.list` nennt alle mit ihrem Charakter. |
| `language` | Sprache mit Region, etwa `de-DE`. Der Text wird nicht übersetzt. |
| `style` | Die gewohnte Sprechweise in wenigen Worten, für Gemini, Eleven v4 und eigene Stimmen. Ein leerer Text entfernt sie. |

Was du weglässt, bleibt. Die Wahl übersteht einen Neustart und gilt bis `avatar.scene.reset`
oder bis du die Stimme in der Lua-Datei änderst. Wählst du im Menü, spricht die Figur gleich
eine Probe.

Dauerhaft steht die Stimme in der [Konfiguration](HyprAvatar.md#lua-konfiguration).
`option("voice", "off")` schaltet den Ton aus:

```lua
voice({ model = "gemini-3.8-flash-tts", voice = "Puck", language = "de-DE", style = "ruhig" })
```

Andere [Stimmen von Google Cloud](https://docs.cloud.google.com/text-to-speech/docs/list-voices-and-types)
nennst du dort mit vollem Namen, etwa `option("voice", "de-DE-Neural2-B")`.

### Eine Stimme je Figur

Jede Figur hat ihre eigene Stimme. Das Menü und `avatar.voice.set` ändern nur die Figur, die
gerade auf der Bühne steht, mit `figure` auch jede andere:

```sh
hyprmacctl avatar voice set '{ "figure": "axo", "voice": "Puck" }'
```

In der Lua-Datei gilt `voice({ … })` ohne `figure` für alle. Ein Eintrag mit `figure` ändert
davon nur, was er nennt:

```lua
voice({ model = "gemini-3.8-flash-tts", voice = "Puck", language = "de-DE" })
voice({ figure = "tin-robot", voice = "Fenrir", style = "blechern und knapp" })
```

Wechselt eine Folie mit `["avatar.use", "tin-robot"]` die Figur, spricht ab dort deren Stimme,
live und im [Film](#film). So führen zwei Figuren ein Gespräch. HyprAvatar holt alle Sätze
schon vor dem Vortrag in der richtigen Stimme. Brauchen die Stimmen verschiedene
[Schlüssel](#schlüssel), muss für einen Film jeder davon da sein. `avatar.voice.list` nennt
unter `figures`, wer wie spricht.

### Eigene Stimmen

Mit OpenAI Sound beschreibst du eine Stimme in Worten und gibst einer Figur damit ihren
eigenen Klang. Das läuft über dein ChatGPT-Abo statt über einen API-Schlüssel. Du brauchst:

- einen bezahlten ChatGPT-Tarif
- [Codex](https://learn.chatgpt.com/docs) auf diesem Mac, etwa mit `brew install codex`, und
  eine Anmeldung mit `codex login`

```sh
hyprmacctl avatar voice create '{ "description": "Alter Kapitän mit tiefer, knarzender Stimme. Spricht langsam und trocken, norddeutsches Hochdeutsch.", "sample": "Klar zum Ablegen, ihr Landratten! Der Wind steht günstig, und wer jetzt noch an Land ist, der schwimmt uns eben hinterher." }'
hyprmacctl avatar voice list
hyprmacctl avatar voice set '{ "voice": "voice_abc123", "language": "de-DE" }'
```

`description` beschreibt Alter, Klang, Tempo und Temperament einer erfundenen Person und
nennt die Sprache. `sample` ist ein Satz, den sie sagen würde, in ihrer Sprache und mit etwa
25 bis 30 Wörtern. Das Anlegen dauert bis zu einer Minute. Danach meldet sich ein Hinweis auf
der Bühne, und die Figur, die beim Befehl auf der Bühne stand,
spricht mit der neuen Stimme.

- **Gespeichert wird die Stimme in deinem ChatGPT-Konto.** HyprAvatar kann sie dort nicht
  löschen.
- Vorhandene Stimmen stehen im Menü unter **Stimme → Eigene**. **Eigene Stimmen neu laden**
  holt die Liste frisch von ChatGPT, `avatar.voice.list` ebenfalls.
- Aus Aufnahmen entsteht hier keine Stimme. Echte Personen nachzuahmen verbietet OpenAI.
- Zahlen und Daten wie `24.12.2026` spricht die Stimme als Wörter. Die Untertitel zeigen
  weiter die Ziffern.

HyprAvatar ruft das Werkzeug „Sound“ über den App-Server von Codex auf, ohne dass ein Modell
mitliest. OpenAI bezeichnet diese Schnittstelle als experimentell, ein Update von Codex kann
sie also ändern. Deine übrigen Plugins und MCP-Server startet HyprAvatar dabei nicht.

### ElevenLabs

Bei [ElevenLabs](https://elevenlabs.io) sprechen die Stimmen, die du dort in deinem Konto
gesammelt, entworfen oder geklont hast. HyprAvatar bringt selbst keine davon mit.

```sh
hyprmacctl avatar voice connect elevenlabs
hyprmacctl avatar voice list
hyprmacctl avatar voice set '{ "voice": "21m00Tcm4TlvDq8ikWAM", "language": "de-DE" }'
hyprmacctl avatar voice set '{ "model": "eleven_flash_v2_5", "voice": "21m00Tcm4TlvDq8ikWAM" }'
```

Der erste Befehl fragt am Mac nach dem [Schlüssel](#schlüssel), im Menü ist das **Stimme →
Schlüssel für ElevenLabs …**. Danach stehen deine Stimmen im Menü unter **Stimme →
ElevenLabs** und in `avatar.voice.list` unter `elevenLabsVoices`. Fügst du bei ElevenLabs eine
Stimme hinzu, holt **Eigene Stimmen neu laden** oder `avatar.voice.list` sie herüber.
Klappt das Laden aus dem Menü nicht, nennt ein Hinweis auf der Bühne den Grund, zum Beispiel ein fehlendes
Recht des Schlüssels.

- Eine Stimme von ElevenLabs spricht mit `eleven_v4`, bis du ihr das andere Modell gibst. Nenne
  dafür Modell und Stimme zusammen.
- Mit einem kostenlosen Konto sind die Stimmen aus der Voice Library über die API gesperrt.
  Die alten Standardstimmen schaltet ElevenLabs am 31. Dezember 2026 ab.
- HyprAvatar holt höchstens zwei Sätze zugleich, weil der kleinste Tarif nicht mehr erlaubt.
  Ein langer Vortrag braucht deshalb beim ersten Öffnen etwas länger.

### Regieanweisungen

Mit einem Gemini-Modell, Eleven v4 oder einer eigenen Stimme bestimmst du im Text selbst, wie die Figur spricht. Das geht überall,
wo sie spricht: in `avatar.say`, im Feld `say` einer Folie und in Markdown mit
`<!-- say: … -->`.

```sh
hyprmacctl avatar say '[flüsternd, geheimnisvoll] Ich verrate euch etwas. [begeistert] Es ist fertig! <laugh> [] Und jetzt der Reihe nach.'
```

- **Sprechweise in eckigen Klammern**, etwa `[langsam und ernst]`. Sie gilt für alle Sätze bis
  zur nächsten Anweisung. `[]` kehrt zur gewohnten Sprechweise zurück.
- **Laute und Pausen in spitzen Klammern**, genau an ihrer Stelle: `<laugh>`, `<chuckle>`,
  `<sigh>`, `<gasp>`, `<breath>`, `<cough>`, `<short pause>` und `<long pause>`. Google
  versteht sie in jeder Sprache am besten auf Englisch. Ein Laut braucht einen Satz, zu dem
  er gehört.

Die Untertitel zeigen beides nicht. Chirp und Eleven Flash lassen die Anweisungen weg und sprechen nur den Text,
die Antwort weist dann mit `note` darauf hin. Klammern ohne Buchstaben wie `[1]`, direkt nach
einem Wort oder vor einem Link bleiben Teil des Textes.

### Schlüssel

ElevenLabs und jeder der beiden Dienste von Google brauchen einen eigenen API-Schlüssel. Eigene Stimmen
brauchen keinen, dort ist Codex angemeldet.

- **Google Cloud** für Chirp: ein Projekt, in dem die Text-to-Speech API aktiv ist. Beschränke
  den Schlüssel in der Google-Konsole auf diese eine API.
- **Gemini API** für die Gemini-Modelle: ein Schlüssel aus
  [Google AI Studio](https://aistudio.google.com/apikey). Ohne Abrechnungskonto darf Google die
  Texte zur Verbesserung seiner Produkte verwenden.
- **ElevenLabs** für die Eleven-Modelle: ein Schlüssel aus den
  [Einstellungen deines Kontos](https://elevenlabs.io/app/settings/api-keys). Beschränkst du ihn,
  braucht er Text to Speech und das Lesen der Stimmen. Dort kannst du auch ein Limit setzen.

1. Wähle das Modell und dann im Menü **Stimme → Schlüssel für die Stimme …** oder rufe
   `hyprmacctl avatar voice key` auf. Gefragt wird nach dem Schlüssel des gewählten Modells.
   `hyprmacctl avatar voice connect` fragt stattdessen nach dem von `cloud`, `gemini` oder
   `elevenlabs`.
2. Füge den Schlüssel ein. Er bleibt im Schlüsselbund dieses Macs, falls du ihn nicht
   selbst in die Lua-Datei schreibst. Einen Befehl, der ihn entgegennimmt, gibt es
   absichtlich nicht.
3. Die Figur stellt sich mit ihrer Stimme vor. Klappt das nicht, nennt ein Hinweis den Grund.

Bei eigenen Builds fragt macOS nach jedem Neustart, ob HyprAvatar den Schlüssel lesen
darf. Lehnst du ab oder lässt sich der Eintrag nicht lesen, nennt `avatar.status` unter
`voice` den Grund in `error`. Die Frage entfällt, wenn der Schlüssel in der Lua-Datei steht.
Er gilt dann statt des Schlüssels aus dem Schlüsselbund und aus dem Menü:

```lua
option("voice_key", "AIza...") -- Google Cloud
option("gemini_key", "AQ....") -- Gemini API
option("elevenlabs_key", "sk_...") -- ElevenLabs
```

Dort liegt er als lesbarer Text. Schütze die Datei mit
`chmod 600 ~/.config/hypravatar/config.lua` und halte sie aus Git und geteilten Ordnern
heraus. Im Status und in Fehlermeldungen erscheint der Schlüssel nicht.

### Kosten und Zeiten

**Alles, was die Figur sagt, geht an Google, ElevenLabs oder OpenAI und kann Geld kosten.** Eigene Stimmen
verbrauchen das Kontingent deines ChatGPT-Tarifs, und OpenAI behält fertige Sätze in deinem
privaten Verlauf. ElevenLabs berechnet die Zeichen und behält die Sätze ebenfalls im Verlauf.
Ein Satz braucht bei OpenAI etwa zehn Sekunden, bei Google meist nur eine. Jeder Satz wird nur
einmal geholt, solange HyprAvatar läuft und die Stimme dieselbe bleibt. Ein Vortrag holt beim
Öffnen die Sätze aller Folien, damit später nichts stockt. Dauert das länger als vier Sekunden,
bittet die Antwort darum, denselben Befehl gleich noch einmal zu senden. Fällt die Stimme aus,
spricht die Figur stumm mit Untertiteln weiter, und `avatar.status` nennt unter `voice` den
Fehler. Das passiert auch, wenn ein langer Vortrag die Anfragen pro Minute deines
Gemini-Kontos überschreitet. Sende den Befehl dann etwas später noch einmal, fertige Sätze
bleiben erhalten.

HyprAvatar bekommt von den Diensten nur den Ton, nicht die Zeit jedes Wortes. Deshalb hört macOS jeden Satz einmal auf
deinem Mac ab, bevor die Figur ihn spricht. Untertitel und Lippen folgen dann den echten
Wörtern und Pausen. Der Ton wartet darauf höchstens eine halbe Sekunde. Auf einem
langsameren Mac oder ohne passendes Apple-Sprachmodell schätzt HyprAvatar die Zeit der
Wörter aus ihrer Länge. Das Sprachmodell lädst du zum Beispiel mit
[HyprVoice](HyprVoice.md) herunter.
