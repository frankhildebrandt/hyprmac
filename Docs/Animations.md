# Animationen unter macOS

[Übersicht](../README.md) · [Fenstersynchronisation](Synchronization.md) · [IPC](Control.md)

SIP bleibt vollständig aktiviert. Ziel sind unterbrechbare Bewegungen und
Größenänderungen mit konfigurierbaren Bézier-Kurven. Die Qualität auf echter
Hardware ist noch offen. Native macOS-Fensterrahmen genügen für die erste
Version. Eigene Gradient-Borders haben geringere Priorität.

## Zwei Wege zum selben Layoutziel

**HyprTerm und HyprBrowser** besitzen ihre Fenster. HyprMac übermittelt Ziel,
Dauer, Kurve, Revision und einen gemeinsamen monotonen Startzeitpunkt per IPC.
Die Apps berechnen ihre Zwischenbilder lokal. Ein neuer Auftrag setzt die
Bewegung an der aktuellen Position fort. Ob dabei der Inhalt flüssig mitwächst,
müssen wir für Terminal und Webseiten separat messen.

Eigene Apps können Fenster inaktiver Workspaces mit
[`NSWindow.orderOut`](https://developer.apple.com/documentation/appkit/nswindow/orderout%28_%3A%29)
ausblenden und offen halten. Die Apps müssen die Fenster auch nach einem
[Verbindungsabbruch](Persistence.md) wieder zugänglich machen können.

**Fremde Fenster** erhalten Positions- und Größenänderungen per Accessibility.
Als ersten Versuch planen wir einen Display-Link je aktiv animiertem Monitor.
HyprMac berechnet die aktuelle Geometrie aus der verstrichenen Zeit. Hinkt
eine App hinterher, zählt das neueste Zwischenziel. Alte Frames dürfen keine
Warteschlange bilden. [OmniWM](https://omniwm.app/developers/architecture/)
beschreibt einen vergleichbaren Ansatz.

Für inaktive fremde Fenster prüfen wir das Parken am Bildschirmrand.
[AeroSpace](https://nikitabobko.github.io/AeroSpace/guide#emulation-of-virtual-workspaces)
dokumentiert sichtbare Restkanten und Einschränkungen bei bestimmten
Monitoranordnungen. Gerade bei benachbarten Displays darf ein Übergang keine
fremden Fenster unbeabsichtigt auf dem zweiten Display zeigen.

## Grenzen und Alternativen

- Private APIs kommen gezielt für Fensteridentifikation und Ereignisse infrage.
  Ein [Vergleichstest zu SkyLight](https://github.com/OmniNull/OmniWM/issues/870)
  meldet unter macOS 27.2 erfolgreiche Aufrufe ohne sichtbare Wirkung auf
  fremde Fenster. Das Ergebnis ist für andere Systemversionen zu überprüfen.
- Animierte Abbilder über [ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit)
  sind eine mögliche Alternative. Berechtigungen, Eingaben und die Übergabe
  zwischen Abbild und echtem Fenster sind ungeklärt.
- Für eigene Terminals wollen wir Ghosttys [Metal-Renderer](https://ghostty.org/docs/features)
  nutzen. Die dafür betrachtete [Einbettungsschnittstelle](https://github.com/ghostty-org/ghostty/blob/main/include/ghostty.h)
  ist intern. Eine festgelegte Ghostty-Version und ein schmaler Adapter sollen
  Änderungen abfangen. Der Integrationsaufwand ist zu prüfen.

## Erste Versuche

| Versuch | Worauf wir achten |
| --- | --- |
| Ein Fenster verschieben, dann skalieren | Positions- und Größenänderungen getrennt messen |
| Zwei Fenster tauschen, vier neu anordnen | Langsame Apps, Abstände und zeitlicher Versatz |
| Während der Bewegung umkehren oder per Maus eingreifen | Kein Sprung zum alten Ziel, keine nachgeholten Frames |
| Workspace mit eigenen und fremden Fenstern wechseln | Fokus, sichtbare Restkanten und benachbarte Displays |
| HyprMac bei ausgeblendeten Fenstern beenden | Fenster erreichbar, Terminalprozess läuft weiter |

Für jeden Versuch Systemversion, Displayfrequenz und beteiligte Apps festhalten.
Die Dauer der Accessibility-Aufrufe, tatsächlich sichtbare Bildwechsel,
Eingabeverzögerung und CPU-Last getrennt erfassen. Ein schneller API-Aufruf
allein belegt keine flüssige Darstellung.
