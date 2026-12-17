# Fenstersynchronisation

[Übersicht](../README.md) · [Layoutzustand](Workspaces.md) · [Animationen](Animations.md)

HyprMac gleicht Soll und Ist ereignisgesteuert ab. Ein Fenster, das gerade
animiert oder mit der Maus verschoben wird, darf vom Layoutziel abweichen.

| Information | Bedeutung | Quelle |
| --- | --- | --- |
| Soll | Gewünschte Geometrie, Sichtbarkeit und Fokus | Layout, Regeln oder expliziter Befehl |
| Ist | Zuletzt beobachtete Geometrie, Sichtbarkeit und Fokus | macOS oder die besitzende App |
| Übergang | Aktueller Auftrag mit Ziel und Revision oder manueller Eingriff | HyprMac |

Die Existenz eines Fensters entscheidet die laufende Anwendung. Ein
gespeicherter Layoutbaum darf ein geschlossenes Fenster nicht wiederbeleben.
Bei einem Lesefehler ist der Zustand unbekannt. Das ist kein Schließereignis.

Bei einer [SCStream-Vorschau](Animations.md#scstream-für-ausgewählte-apps)
kann das echte Fenster sein Ziel vor dem sichtbaren Bild erreichen. Nur der
Rahmen des echten Fensters zählt für `atTarget` und Mindestgrößen. Für die
Fortsetzung eines unterbrochenen Übergangs zählt die aktuelle Position der
Vorschau. Die Vorschau gehört ausschließlich zum laufenden Übergang.

## Entscheidungsfolge pro Fenster

1. Bei bestätigter Schließung den laufenden Auftrag beenden und das Fenster
   aus dem aktiven Layout entfernen.
2. Bei manueller Manipulation automatische Korrekturen aussetzen. Die Maus
   steuert das Fenster unmittelbar, ohne zusätzliche Animation.
3. Bei erreichtem Ziel den Auftrag abschließen. Für Geometrien eine kleine
   Rundungstoleranz berücksichtigen.
4. Bei unverändertem Ziel und laufendem Auftrag keine zweite Änderung senden.
5. Bei neuem Ziel die Revision erhöhen, überholte Zwischenziele verwerfen und
   die Bewegung an der aktuellen Position fortsetzen.
6. Nach Timeout oder widersprüchlicher Rückmeldung den Istzustand neu lesen.
   Wiederholungen begrenzen und eine verbleibende Abweichung melden.

Der Vergleich lässt sich mit reinen Daten testen. Erst die Ausführung der
resultierenden Aktionen braucht IPC oder macOS. Rückmeldungen derselben App
werden geordnet verarbeitet. Eine blockierte App darf andere Apps nicht
aufhalten.

## Wenn zwei Änderungen kollidieren

HyprMac sendet Revision 41 für eine Bewegung nach rechts. Noch während der
Animation zieht der Benutzer das Fenster nach links. HyprMac verwirft den
Auftrag und überlässt die Bewegung dem Benutzer. Eine verspätete IPC-Bestätigung
für 41 kann die neue Position nicht überschreiben.

Bei fremden Fenstern liefert der übliche [Accessibility-Callback](https://developer.apple.com/documentation/applicationservices/axobservercallback)
keine Auftragsrevision von HyprMac. Ein Ereignis ist ein Anlass, den aktuellen
Zustand abzufragen. Es belegt für sich allein weder eine Benutzerabsicht noch
die erfolgreiche Ausführung eines bestimmten Auftrags.

HyprMac merkt sich beim Greifen das Fenster und seinen Rahmen. Bleibt ein
Klick aus, kann die erste Ziehbewegung die Zuordnung nachholen. Fehlen beide
Mausereignisse, kann eine AX-Bewegungsmeldung die Vorschau starten. Dazu muss
die linke Maustaste gedrückt sein und sich das gemeldete Fenster unter dem
Zeiger tatsächlich verschoben haben. Eine laufende Animation bleibt beim
bloßen Gedrückthalten unberührt. Erst das Ziehen unterbricht ihren Auftrag.

Für die Vorschau liest HyprMac die [Fenstergeometrie des WindowServers](https://developer.apple.com/documentation/coregraphics/cgwindowlistcopywindowinfo(_:_:))
gezielt für das gegriffene Fenster. Wenn sie fehlt, verwendet HyprMac AX.
Dafür werden keine Bilddaten aufgenommen. Ein Abgleich,
der vor dem Loslassen begonnen hat, darf die neue Position nicht überschreiben.
Erst wenn sich der Rahmen tatsächlich bewegt hat, bestimmt der Mauszeiger
den [Drop](Workspaces.md#direkte-manipulation). Ohne Mausereignis dient die
neue Fenstermitte als Ziel, sofern der vorige Rahmen das letzte Ziel erreicht
hatte und kein Auftrag lief. Eine reine Größenänderung an einer Kante löst
keinen Tausch aus. Danach berechnet HyprMac die betroffenen Nachbarfenster
neu und [sichert die Anordnung](Persistence.md).

Lehnt die App beim Start die Anmeldung für einzelne AX-Ereignisse vorübergehend
mit `cannotComplete` ab, versucht HyprMac diese bis zu drei weitere Male
im Abstand von 300 ms anzumelden.

## Abweichungen und vollständiger Abgleich

Antwortet eine App beim ersten Lesen des Fensterrahmens vor einem Umzug
vorübergehend nicht, versucht HyprMac es bis zu zweimal im Abstand von
80 ms erneut. Bei einem abgebrochenen Auftrag endet die Abfrage. Für
einen sofort verfügbaren Rahmen gibt es keine Wartezeit.

Weicht ein Fenster nach einer Animation vom Ziel ab, liest HyprMac den Rahmen
nach einer kurzen Pause erneut. Bei einer bleibenden Abweichung folgen
höchstens zwei weitere Versuche mit mehr Zeit für die Antwort. Erst wenn die
App zwei aufeinanderfolgende Größenänderungen per AX bestätigt und
zweimal dieselbe größere Größe zurückmeldet, berücksichtigt das
[Layout](Workspaces.md#mindestgrößen) die betroffenen Maße. Ein Timeout oder
wechselnde Zwischenwerte reichen dafür nicht. Die Rundungstoleranz beträgt
einen Punkt.

Pro Fenster und Achse wird höchstens eine Grenze übernommen. Sie gilt nur
bis zum Schließen des Fensters, Pausieren oder `hyprmacctl desktop refresh`.
Bei einer unlösbaren Anordnung meldet `desktop status` die verbleibende
Abweichung über `atTarget` und `error`. Das Fenster bleibt im Layout.

Beim Start, nach dem Aufwachen, bei Monitorwechseln und nach einer
IPC-Unterbrechung wird der Bestand neu erfasst. Nach fehlgeschlagenen
Operationen zuerst das betroffene Fenster prüfen, bei unklarem Bestand den
Abgleich erweitern. Regelmäßiges Polling ist zunächst nicht vorgesehen.
