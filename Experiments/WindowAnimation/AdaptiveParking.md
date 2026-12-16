# Adaptive Maske für geparkte Fenster

Im Paketverzeichnis `swift run -c release WindowAnimation --park-adaptive` ausführen.
Dafür sind Bedienungshilfen und Bildschirmaufnahme erforderlich. Jede freie
Ecke bekommt zwei eigene Testfenster nacheinander. Die Reihenfolge von
Dauerbetrieb und adaptivem Betrieb wechselt pro Ecke. Der Versuch speichert
keine Bilder und bewegt keine Fenster anderer Anwendungen.

Beide Varianten starten mit bewegten Streifen. Nach 500 ms ohne relevante
Änderung der 1 × 32 Punkte großen Maske stoppt die adaptive Variante den
SCStream. Nach jeweils 250 ms Pause prüft eine gefilterte Einzelaufnahme
die verdeckten Pixel. Das erste geänderte Bild aktualisiert die Maske und
startet den Stream erneut. Die Bewegung der Teststreifen löst selbst kein
Signal aus. Kurze Änderungen zwischen zwei Aufnahmen können unbemerkt bleiben.

Ein exakter Vergleich führte im ersten Durchlauf auf dem Retina-Display
zu einem zusätzlichen Start im Stillstand. Der Vergleich toleriert deshalb
zwei Stufen je Farbkanal gegenüber dem zuletzt übernommenen Bild. In einem
weiteren Durchlauf waren rechts 9.151 Pixel der ruhenden Referenz verändert,
die Streifen nicht mehr erkennbar. Auch links waren einmal 9.183 Pixel verändert. Beide abgebrochenen Läufe sind ausgenommen.

## Messung

macOS 26.6.2 mit aktivem SIP. Je 25 Stichproben im Abstand von 200 ms
während des Stillstands und zwei Bewegungsstarts pro Ecke und Modus.
Die Zeiten laufen vom Anlegen der Streifen bis zur Übergabe eines geänderten
Bildes an die Maske. Wann das Panel tatsächlich leuchtet, ist damit offen.

| Ecke | Dauerbetrieb, erstes Bild | Adaptiv, erstes Bild | Adaptiv, erstes Streambild | GPU dauerhaft / adaptiv |
| --- | ---: | ---: | ---: | ---: |
| 2 links, 2× | 27 / 11 ms | 210 / 156 ms | 320 / 267 ms | 12,9 / 4,3 % |
| 3 links, 1× | 36 / 34 ms | 86 / 176 ms | 196 / 284 ms | 13,1 / 8,2 % |
| 3 rechts, 1× | 19 / 16 ms | 168 / 161 ms | 278 / 274 ms | 17,4 / 5,9 % |

Alle sechs adaptiven Starts erfolgten aus der Pause. Während der langen
Ruhephase gab es je Ecke 17–18 Proben seit dem Abschalten und keinen
zusätzlichen Streamstart. Eine Kontrollaufnahme pro Start zeigte danach
höchstens einen Punkt Versatz. Alle Testfenster kehrten exakt zurück.

Der Prototyp belegte im Stillstand 0,09–0,10 % eines CPU-Kerns im Dauerbetrieb
und 0,47–0,64 % im adaptiven Betrieb. Die mittlere GPU-Last von IOAccelerator
umfasst alle Prozesse. Die Stichprobe erlaubt keine Aussage zur Akkulaufzeit.
Für einen gewöhnlichen Workspace-Wechsel ist das verzögerte Aufwachen
problematisch. Wir lassen die adaptive Maske vorerst im Experiment.
