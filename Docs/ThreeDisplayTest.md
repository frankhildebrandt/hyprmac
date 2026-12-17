# Live-Test mit drei Monitoren

[Animationen](Animations.md) · [Layoutgrenzen](Workspaces.md#mindestgrößen) · [App-Test](GettingStarted.md#prüfen)

Am 16. Dezember 2026 lief die lokal signierte Release-App auf Apple Silicon
mit macOS 26.6.2 und aktiviertem
[Systemintegritätsschutz (SIP)](GettingStarted.md#systemschutz-und-berechtigungen).
Neun Fenster von acht Anwendungen
verteilten sich auf zwei Querformatmonitore und einen Hochkantmonitor.
Die Testinstanz nutzte eine eigene Konfiguration und ein leeres
Zustandsverzeichnis. Es wurden ausschließlich Fensterdaten gemessen.

## Zielgeometrie

CLI und MCP wechselten die Layouts je Workspace. Zusätzlich zu
`desktop status` prüfte ein separater Prozess die AX-Fensterrahmen,
Monitorgrenzen und den Abstand zwischen allen Fensterpaaren.

| Wechsel | Erster Lauf | Nach den Korrekturen | Kleinster Abstand im Endzustand |
| --- | ---: | ---: | ---: |
| Start in Dwindle | 7 von 9 | 9 von 9 | 8 pt |
| Dwindle → Master | 7 von 9 | 9 von 9 | 8 pt |
| Master → Dwindle | 7 von 9 | 9 von 9 | 8 pt |

Im ersten Lauf ragte ein Browser beim gleichzeitigen Ändern von Position
und Größe über den Monitorrand. Getrennte Systemanimationen lösten das
Problem. Auf dem Hochkantmonitor blieben zwei Fenster auch bei wiederholten
Versuchen mindestens 700 und 800 Punkte breit. Mit drei Abständen von je
acht Punkten fehlten 84 Punkte für eine Aufteilung in zwei Spalten.

In Dwindle verwendeten die unteren Spalten schließlich 800 und 616 Punkte.
Master platzierte das Hauptfenster oben. Darunter passten die drei weiteren
Fenster mit 500, 520 und 360 Punkten Höhe. Alle vier waren 1.424 Punkte breit.

## Zeit bis zum stabilen Layout

Der Messprozess fragte den WindowServer im abschließenden Lauf rund 71 Mal
pro Sekunde nach den Rahmen ab. Die Zeiten beginnen unmittelbar vor dem
CLI-Aufruf auf dem Hochkantmonitor und enden bei der ersten Beobachtung,
ab der alle vier Rahmen bis zur nächsten Kontrolle am Ziel blieben.

| Wechsel auf dem Hochkantmonitor | Zeit |
| --- | ---: |
| Erster Wechsel zu Master mit Ermittlung der Mindestgrößen | 1.749 ms |
| Zurück zu Dwindle | 562 ms |
| Erneut zu Master mit bekannten Grenzen | 586 ms |
| Erneut zurück zu Dwindle | 525 ms |

Im vorherigen Lauf startete jede neu erkannte Grenze eine weitere Animation.
Dadurch dauerte der erste Wechsel zu Master 2.857 ms. Die Korrekturen erfolgen
jetzt direkt. Die reguläre Layoutdauer blieb in beiden Läufen bei 300 ms.

Das sind Einzelmessungen einschließlich CLI, IPC und Reaktionszeit der Apps.
Bei einem der vier Fenster waren beim zweiten Master-Wechsel nur vier
Geometrieänderungen sichtbar. Aus den Rahmen lässt sich weder die Bildrate
noch die flüssige Darstellung des Fensterinhalts ableiten.

## Eingabe und Rückkehr

- Simulierte Mausbewegungen ohne Klick wechselten auf jedem Monitor sowohl
  das fokussierte macOS-Fenster als auch den aktiven HyprMac-Workspace.
  Die Abfrage per Accessibility erkannte auch das Fenster unter einer
  bildschirmgroßen Dock-Ebene.
- Zwei temporäre Tastenkürzel schalteten zwischen Master und Dwindle um.
- Ein extern über Accessibility verschobenes Floating-Fenster behielt seine
  Position beim Layoutwechsel und ließ sich wieder einordnen. Ein manueller
  Drag mit gedrückter Maustaste war kein Teil der Messung.
- Beim Wechsel auf einen leeren Workspace verschwanden nur die beiden
  Fenster des linken Monitors. Bei der Rückkehr waren alle neun Fenster
  am Ziel und das zuvor aktive Fenster links hatte den Fokus.
- Das externe Prüfwerkzeug stellte die vor dem jeweiligen Durchlauf
  gesicherten Rahmen, den Fokus und die Stapelreihenfolge abschließend
  wieder her. Beim normalen Beenden behält HyprMac die zuletzt gesetzten
  Fensterrahmen bei.

## SCStream mit separaten Testfenstern

Der Lauf für die [Vorschau](Animations.md#scstream-für-ausgewählte-apps)
verwendete dieselben drei Monitore und eine eigene AppKit-Testanwendung.
Der Test beschränkte die Fensterverwaltung auf deren Prozess-ID. Die neun
oben beschriebenen Anwendungsfenster waren an diesem Lauf nicht beteiligt.

Nach `bash scripts/build.sh` startet `python3 scripts/test-app.py --stream-displays`
zwei Fenster pro Monitor. Mit Freigabe zur Bildschirmaufnahme standen
sechs Fensterbilder und drei leere Panels bereit. Die Abstände wechselten von
8 auf 77 Punkte und zurück. Beide Wechsel endeten mit sechs bestätigten
Übergaben, ohne verbleibende Vorschau oder Zeitüberschreitung. Nach dem
Abschalten der Auswahl war kein Panel mehr vorbereitet.

Ein zusätzlicher Messprozess beobachtete ausschließlich das Vorschau-Panel
der Testinstanz. Während eines linearen Übergangs von 1.700 ms erfasste er
65 verschiedene Positionen der Kachelkante. Sie erreichte die Zielposition
bei 2.298 Punkten. Außerhalb der Kacheln blieb das Panel am Messpunkt
transparent. Die Beobachtung begann erst nach dem Einblenden. Sie belegt die
Bewegung des Bildes im Panel und erlaubt keine Aussage zur tatsächlichen
Bildrate auf dem Monitor.
