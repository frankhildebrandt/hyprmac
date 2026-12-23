# Workspaces und Layouts

[Übersicht](../README.md) · [Synchronisation](Synchronization.md) · [Persistenz](Persistence.md)

Die [Basisversion](GettingStarted.md) minimiert Fenster inaktiver Workspaces.
Sie behält auch leere Workspaces. Die folgenden Abschnitte beschreiben das
Zielbild einschließlich dynamischer und spezieller Workspaces.

## Schreibtische in Mission Control

Pro Monitor und macOS-Schreibtisch merkt sich HyprMac den ausgewählten
Workspace. Daneben kann es auf demselben Schreibtisch weitere HyprMac-Workspaces
geben. Ihre Namen bleiben global eindeutig. Der Wechsel in Mission Control
ändert nur die betroffenen Monitore. Beim Zurückkehren gelten wieder Layout,
Aufteilung, Fokus und Floating-Zustand des gewählten Workspaces.

Die Monitor-UUID und die Schreibtisch-UUID bilden die Zuordnung. Sortierst du
die Schreibtische um, bleiben die Workspaces an denselben Schreibtischen.
Bei gemeinsamen macOS-Spaces haben die Monitore dieselbe Schreibtisch-UUID,
aber getrennte Layouts. Vollbild-Spaces nehmen am Tiling nicht teil.

- Mission Control steuert den nativen Wechsel. HyprMac löst ihn selbst
  nicht aus. Auf einem anderen nativen Schreibtisch bleiben Fenster
  unbewegt. Sie werden beim Wechsel weder minimiert noch zurückgeholt.
- Beim Wechsel zwischen HyprMac-Workspaces auf dem **gleichen** Schreibtisch
  nutzt HyprMac die Minimierung. Menü, Befehle und Regeln können einen
  inaktiven nativen Schreibtisch nicht auf den aktuellen Monitor holen.
  Für ein neues Fenster mit einem dort gebundenen Regelziel gilt der
  aktuelle Workspace. Die Floating-Regel bleibt wirksam.
- Verschiebst du ein Fenster mit Mission Control, übernimmt HyprMac die neue
  Zuordnung beim nächsten Abgleich. Bei mehreren oder unbekannten
  Space-Zuordnungen setzt die App das Tiling für dieses Fenster aus.
  Ein bereits erfasstes Fenster behält seine Position im Layout für die
  Rückkehr. Ist ein gelöschter Schreibtisch leer, können seine bisherigen
  Workspace-Namen auf anderen Schreibtischen verwendet werden.

## Monitorregeln

Eine [Lua-Regel](Lua.md#workspaces-und-monitore) verbindet einen
global eindeutigen Workspace-Namen mit einem Monitor. Das gilt auch beim
Fokussieren, beim Verschieben eines Fensters und für App-Regeln. Dwindle
berechnet neue Teilungen anhand der Zielfläche. Bestehende Teilungen,
manuelle Layoutwahl, Fokus und Floating-Status wandern mit.

HyprMac wertet die Regeln beim Start, nach einem erfolgreichen Reload und
bei einer stabilen Änderung der Monitor- oder Schreibtischbelegung aus.
Eine Regel für einen vorhandenen Workspace auf dem richtigen Monitor lässt
seine Bindung an den macOS-Schreibtisch bestehen. Ein neuer Workspace gehört
zum momentan aktiven regulären Schreibtisch des Zielmonitors.

- Ein sichtbarer Workspace bleibt nach dem Umzug sichtbar. Der bisherige
  Workspace am Ziel ist über **Zuletzt** erreichbar. An der Quelle kehrt der
  letzte lokale Workspace zurück. Fehlt er, erhält sie eine freie Nummer.
- Ein Hintergrund-Workspace wechselt die Zuordnung im Hintergrund. Ein
  Verweis aus dem bisherigen lokalen Verlauf entfällt.
- Alle Regeln eines Reloads beziehen sich auf dieselbe Ausgangsbelegung.
  Zwei Workspaces können daher gleichzeitig die Monitore tauschen. Treffen
  mehrere sichtbare Workspaces auf einem Ziel ein, hat der bisher fokussierte
  Vorrang. Sonst entscheidet die Reihenfolge der Workspace-Namen im Menü.
- Ist ein Monitor angeschlossen und zeigt Vollbild, wartet der Umzug.
  Ebenso bleibt ein Workspace auf einem inaktiven Schreibtisch, bis dieser
  wieder aktiv ist. HyprMac schaltet Mission Control nicht um.
- Bei einem getrennten Monitor kommen die Workspaces seines zuletzt sichtbaren
  Schreibtischs für den Wechsel auf den Hauptmonitor infrage. Das gilt auch,
  wenn `portrait` keinen eindeutigen Treffer hat. Sobald das Ziel wieder
  verfügbar ist, gelten erneut dieselben Regeln für Sichtbarkeit und Verlauf.

## Feste App-Plätze

Mit [`apps` in Lua](Lua.md#feste-app-plätze) gibst du einem Workspace
eine feste Reihenfolge. Das erste passende Fenster pro Bundle-ID erhält
einen freien Platz. Dafür müssen Quell- und Zielschreibtisch aktiv sein.
Ist der Platz belegt oder unerreichbar, gelten die normalen Fensterregeln
einschließlich Floating. Bereits bekannte Fenster bleiben beim Neuladen
auf ihrem bisherigen Workspace.

Erhält eine App erstmals einen festen Platz, berücksichtigt HyprMac auch
bei bekannten Fenstern die davor stehenden Ausnahmen. Ein früherer Treffer
bleibt gültig. Offene Fälle prüft HyprMac beim nächsten Fensterabgleich
vor den neuen Fenstern. Spätere Titeländerungen ändern die Entscheidung
nicht. So kann ein Hilfsfenster auf demselben Workspace bleiben, ohne
dem Hauptfenster den Platz zu nehmen.

- **Dwindle** ordnet die belegten Reihen von oben nach unten und die Fenster
  darin von links nach rechts an. Die Reihen teilen sich die Höhe nach Abzug
  der Abstände gemäß `weights`. Innerhalb einer Reihe sind die Spalten
  anfangs gleich breit. Ist eine feste Teilung bereits schmaler als zehn
  Prozent, kannst du sie weiter verkleinern. Die [Mindestgrößen](#mindestgrößen) gelten weiterhin.
- **Weitere Fenster** auf diesem Workspace teilen sich den Bereich unter
  den festen Reihen. Dieser Bereich erhält das Durchschnittsgewicht der
  belegten Reihen. Dort kannst du Kacheln wie gewohnt tauschen und teilen.
  Sind alle festen Plätze leer, steht dafür die ganze Fläche zur Verfügung.
- **Fokus und Größe** ändern die Zuordnung nicht. Trennlinien lassen sich
  verschieben. Bei gleicher Belegung und Gewichtung bleiben die Größen
  auch nach einem Reload erhalten. Tauschen und Ablegen innerhalb des
  Workspaces können eine feste Kachel weder ersetzen noch teilen.
- **Verschieben und Floating** geben den Platz frei. Auch beim Schließen
  kann ein weiteres passendes Fenster auf diesem Workspace nachrücken.
  Ein ausgeblendetes, selbst minimiertes oder vorübergehend vom Tiling
  ausgenommenes Fenster gibt nur die Fläche bis zur Rückkehr frei.
  Ziehen, `window.resize_step` und `layout.ratio` ändern die sichtbaren
  Teilungen. Kehrt das Fenster zurück, erhält es seinen bisherigen Anteil.
  Die übrigen Reihen und Spalten behalten ihr neues Verhältnis zueinander.
- **Master** behält seine eigene Reihenfolge. Wechselst du zurück zu Dwindle,
  gelten wieder die festen Plätze.

Für einen Neustart innerhalb derselben macOS-Sitzung merkt sich HyprMac
bei Fenstern der gelisteten Apps auf diesem Workspace die Bundle-ID und
ob eine frühere Fensterregel gegriffen hat. Die Liste der Plätze stammt
weiterhin aus der Konfiguration. Nach einem Neustart von macOS füllen neu
erkannte Fenster die Plätze erneut.

## Navigation auf dem aktuellen Schreibtisch

**Weiter** und **Zurück** durchlaufen nur die belegten HyprMac-Workspaces
des aktiven Monitors auf seinem aktuellen macOS-Schreibtisch. Das gilt auch
bei einer gemeinsamen Schreibtisch-UUID auf mehreren Monitoren. Die Reihenfolge
entspricht der Namensliste im Menü. Zahlen werden nach ihrem Wert sortiert,
etwa `1`, `3`, `10`, `dev2`, `dev10`. Am Ende geht es am anderen Ende weiter.
Ein leerer Startpunkt behält dabei seine Position in der Reihenfolge.

Ein Workspace zählt, sobald mindestens ein gekacheltes oder frei platziertes
Fenster beim Wechsel sichtbar werden kann. Dazu gehören die von HyprMac
minimierten Fenster. Selbst minimierte Fenster, ausgeblendete Apps und
Fenster mit unsicherer Schreibtischzuordnung zählen nicht. Ist das zuletzt
fokussierte Fenster nicht verfügbar, erhält ein anderes verfügbares Fenster
des Ziels den Fokus.

**Zuletzt** wechselt zwischen den beiden letzten Workspaces derselben
Monitor-Schreibtisch-Kombination. Hier zählen auch leere Workspaces. Der
[Verlauf](Persistence.md#zuordnung-zu-mission-control) ändert sich erst,
wenn sich der ausgewählte Workspace ändert. Ein Fokuswechsel auf einen
bereits sichtbaren Workspace eines anderen Monitors lässt beide Verläufe
unberührt. Ohne passendes Ziel bleibt die Auswahl unverändert.

Angenommen, `1` und `10` sind belegt und `3` ist leer.
Von `3` aus bringt dich **Weiter** zu `10`, **Zuletzt** zurück zu `3` und
**Zurück** zu `1`. Ein weiteres **Zurück** führt zu `10`.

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

Ohne [feste App-Plätze](#feste-app-plätze) teilt Dwindle beim Öffnen den
Bereich des fokussierten Fensters. Die automatische Achse richtet sich
nach dem Seitenverhältnis und lässt sich manuell ändern.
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

Während der Geste berechnet HyprMac den [Vorschauzustand](GettingStarted.md#tiling-vorschau)
auf einer Kopie des Layouts. Die Vorschau nutzt dieselbe Entscheidung
über Ziel und Trennlinien wie das Ablegen. Nur der beim Loslassen
bestätigte Zustand wird gespeichert.

Beim Ziehen einer Fensterkante verschiebt Dwindle gemeinsame Trennlinien,
Master passt den Anteil des Hauptfensters oder die Gewichte benachbarter
Stapelzeilen an. Äußere Kanten bleiben an der Arbeitsfläche. Die
[Allowlist](GettingStarted.md#direktes-resize-ohne-bildschirmaufnahme)
bestimmt, welche Nachbarn bereits während des Ziehens mitwachsen.

## Vorlagen

Die [Lua-Konfiguration](Lua.md) legt Monitor, Startlayout und auf Wunsch
feste App-Plätze fest.
Vorlagen mit Arbeitsverzeichnis und automatisch geöffneten Anwendungen sind
ein Entwurf für später. Nur die ausdrückliche Erstellung eines Workspaces
aus einer Vorlage soll Startbefehle ausführen. Beim erneuten Laden, Wechseln
oder Wiederherstellen soll die vorhandene Anordnung erhalten bleiben.
