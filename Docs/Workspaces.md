# Workspaces und Layouts

[Übersicht](../README.md) · [Synchronisation](Synchronization.md) · [Persistenz](Persistence.md)

Die [Basisversion](GettingStarted.md) minimiert Fenster inaktiver Workspaces.
Sie behält auch leere Workspaces. Die folgenden Abschnitte beschreiben das
Zielbild einschließlich dynamischer und spezieller Workspaces.

HyprMac verwaltet virtuelle Workspaces unabhängig von den nativen macOS Spaces.
Ein Workspace hat eine globale ID, optional einen Namen und eine Zuordnung zu
einem Monitor. Jeder Monitor zeigt genau einen regulären Workspace.

## Wechsel und Fokus

- Ein Wechsel betrifft nur den zugehörigen Monitor. Ist der Ziel-Workspace auf
  einem anderen Monitor sichtbar, wandert der Fokus dorthin. Verschieben und
  Tauschen von Workspaces sind eigene Aktionen.
- Jeder Workspace merkt sich das zuletzt fokussierte Fenster. Existiert es
  noch, erhält es beim Zurückkehren bevorzugt den Fokus.
- Leere dynamische Workspaces verschwinden beim Verlassen. Als dauerhaft
  markierte Workspaces bleiben auch leer bestehen.
- Ein benannter Special Workspace liegt vorübergehend über dem regulären
  Workspace. Nach dem Ausblenden kehrt der Fokus zum vorherigen Fenster zurück,
  sofern es noch verfügbar ist.
- Ein Agent kann einen Workspace im Hintergrund anlegen und eigene Terminals
  oder Browser darin ansprechen, ohne den aktiven Workspace zu wechseln.

## Ein Fensterbestand, mehrere Layoutzustände

Der Workspace besitzt die Fensterzuordnung und das aktive Layout. Ein Layout
merkt sich die Anordnung der teilnehmenden Fenster. Floating Windows behalten
ihre eigene Geometrie außerhalb des Tilings. Window Rules können Zuordnung
und Floating-Verhalten vorgeben.

| Layout | Gespeicherter Zustand |
| --- | --- |
| Dwindle | Binärer Split-Baum mit Fenster-IDs, Achsen und Teilungsverhältnissen |
| Master | Fensterreihenfolge, Position, Anzahl und Flächenanteil der Master-Fenster |

Ein Layoutzustand entsteht erst bei der ersten Verwendung **pro Workspace und
Layout**. Beim Wechsel gleicht HyprMac den Zielzustand mit dem aktuellen
Fensterbestand ab. Inaktive Layouts brauchen keine laufenden Aktualisierungen.

### Beispiel für einen Layoutwechsel

1. In Dwindle belegt A links 65 % der Breite. B und C teilen sich rechts den Rest.
2. Der Benutzer wechselt zu Master, schließt B und öffnet D.
3. Zurück in Dwindle entfernt HyprMac B und löst den überflüssigen Split auf.
   A und C behalten ihren gemeinsamen 65/35-Split. D wird nach der Einfügeregel
   des Layouts genau einmal integriert.

Sind die Fenster unverändert, kehrt die vorherige Anordnung vollständig zurück.
Bei einer anderen Monitorgröße berechnet das Layout die Rechtecke aus der
aktuellen Arbeitsfläche, den Verhältnissen und den inneren und äußeren Gaps.

### Mindestgrößen

HyprMac berücksichtigt [bestätigte Mindestgrößen](Synchronization.md#abweichungen-und-vollständiger-abgleich)
bei der Berechnung der sichtbaren Rechtecke. Gespeicherte Teilungsverhältnisse
und Reihenfolgen bleiben dabei erhalten. Minimierte und frei platzierte Fenster
reservieren keinen Platz im Layout.

- **Dwindle** berücksichtigt die Mindestgrößen beider Teilbäume. Entlang der
  Teilungsachse addieren sich die Maße samt Abstand. Quer dazu gilt das
  größere Maß.
- **Master** passt zuerst die Spaltenbreiten an. Nur wenn das Hauptfenster
  und das breiteste Fenster des Stapels mit Abstand nicht nebeneinander passen,
  liegt das Hauptfenster oben und der Stapel darunter. Der Stapel reserviert
  die Mindesthöhen großer Fenster und verteilt den Rest gleichmäßig.
  Sobald die Breite reicht, stehen beide Bereiche wieder nebeneinander.

Bei 1.440 Punkten Monitorbreite und acht Punkten Abstand bleiben für zwei
Spalten 1.416 Punkte. Braucht der Stapel 800, kann das Hauptfenster 616
belegen. Braucht es selbst mindestens 700, wird von oben nach unten geteilt.

## Direkte Manipulation

Dwindle teilt beim Öffnen den Bereich des fokussierten Fensters. Die automatische
Achse richtet sich nach dem Seitenverhältnis und lässt sich manuell ändern.
Die Anordnung im jeweils anderen Layout bleibt bei einem Tausch oder
beim Umordnen im selben Workspace erhalten.

Beim Loslassen entscheidet der Mauszeiger über das Ziel. Liegt er in einer
Lücke, zählt die nächste sichtbare Kachel. Das äußere Viertel je Seite ist
die Randzone. In Ecken entscheidet die relativ nähere Kante.

- In der Mitte tauschen zwei Fenster im aktiven Layout ihre Plätze.
- Am Rand teilt Dwindle die Zielkachel links, rechts, oben oder unten.
  Master fügt das Fenster links oder oben vor dem Ziel, rechts oder unten
  dahinter in die Reihenfolge ein.
- Auf einem anderen Monitor schließt sich die Lücke im Quell-Workspace.
  Im Ziel kommt das Fenster hinzu. In der Mitte teilt Dwindle die
  getroffene Kachel entlang ihrer längeren Seite, Master erweitert den Stapel.
- Frei platzierte Fenster behalten ihre Größe und werden auf die verfügbare
  Arbeitsfläche begrenzt. Sie nehmen keinen Platz im Kachelraster ein.

Eine Größenänderung am Fensterrand löst keinen Tausch aus. Das Anpassen
der Trennlinien während des Ziehens ist noch offen.

## Vorlagen

Eine Lua-Vorlage kann Arbeitsverzeichnis, Startlayout und zu öffnende
Anwendungen festlegen. Existiert der Workspace bereits, wird er mit seiner
aktuellen Anordnung aktiviert. Nur die ausdrückliche Erstellung aus einer
Vorlage führt deren Startbefehle aus. Weder ein Config Reload noch die
Wiederherstellung wiederholen diese Befehle.
