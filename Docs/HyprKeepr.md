# HyprKeepr

[Übersicht](../README.md) · [Systemaufbau](Architecture.md) · [HyprTerm](HyprTerm.md)

HyprKeepr zeigt, in welchen lokalen Git-Repositories Arbeit liegen geblieben
ist, und entfernt fertig gemergte Worktrees nach deiner Bestätigung. Eine
zweite Seite zeigt, welche Dateien viel Platz belegen. Das
Terminalprogramm ist in Rust geschrieben und läuft unabhängig von HyprMac,
HyprTerm und HyprBrowser.

## Bauen und starten

Du brauchst Rust und Git. Für den Status von Pull Requests verwendet
HyprKeepr die [GitHub CLI](https://cli.github.com) (`gh`) mit deiner Anmeldung.

```sh
cargo install --locked --path Keepr
~/.cargo/bin/hyprkeepr
```

Der Scan sucht unter `~/Repositories`. Andere Ordner gibst du als Argumente
oder in der [Konfiguration](#konfiguration) an.

```sh
~/.cargo/bin/hyprkeepr scan --json ~/Code ~/Work
```

## Oberfläche und Tasten

`hyprkeepr` ohne weiteren Befehl öffnet die Oberfläche. Ordner kannst du
auch hier als Argumente angeben. Ergebnisse erscheinen schon während des
Scans.

- **Oben** zeigen Balken, wie viele Repositories Änderungen, ungepushte
  Commits oder Stashes haben und wie viele Worktrees erledigt sind.
- **Links** stehen die Repositories. `Δ` zählt geänderte und neue Dateien im
  Haupt-Checkout, `↑` ungepushte Commits, `≡` Stashes und `✓` erledigte
  Worktrees. `local` heißt, dass ein Remote fehlt, `!` steht für einen Fehler.
- **Rechts** siehst du Dateien, Commits und Stashes zur Auswahl.
- **Unten** stehen die verknüpften Worktrees, erledigte zuerst.

In kleinen Fenstern zeigt HyprKeepr nur den aktiven Bereich. Unter 36×10
Zeichen erscheint ein Hinweis. Beim Vergrößern und Verkleinern fasst
HyprKeepr das Löschen und Neuzeichnen der Listen zusammen. Terminals mit
synchronisierter Ausgabe können so das bisherige Bild stehen lassen,
bis das neue fertig ist.

| Taste | Wirkung |
| --- | --- |
| `j`, `k`, Pfeile | Auswahl bewegen. `g` und `⇧G` springen an Anfang und Ende. |
| `Tab`, `h`, `l` | Zwischen Repositories und Worktrees wechseln. |
| `1`, `2` | Repositories oder [Speicher](#was-viel-platz-belegt) zeigen. |
| `/` | Nach Name oder Branch filtern. `Return` behält den Filter, `Esc` löscht ihn. |
| `?` | Hilfe mit deiner aktuellen Belegung. |
| `q`, `Ctrl+C` | Beenden. |
| `s` | Sortierung wechseln. Nur mit `bind`. |
| `r` | Neu einlesen. Nur mit `bind`. |
| `Ctrl+R` | Konfiguration neu laden. Nur mit `bind`. |
| `d` | Ausgewählten Worktree entfernen. Nur mit `bind`. |

**Die letzten vier Tasten gelten erst mit der [Vorlage](../Examples/keepr.lua)
oder eigenen `bind`-Zeilen.**

In den Listen für Repositories, Worktrees und Speicher wählst du eine Zeile
per Linksklick aus. Das Mausrad bewegt die Auswahl in der Liste unter dem
Zeiger. Dialoge bedienst du mit der Tastatur. In [HyprTerm](HyprTerm.md#mausklicks)
kannst du mit **⇧** und Ziehen weiterhin Text markieren.

In [HyprTerm](HyprTerm.md#werkzeuge-starten) kannst du HyprKeepr als Werkzeug
eintragen.

```lua
tool("keepr", { program = "~/.cargo/bin/hyprkeepr" })
```

## Einen erledigten Worktree entfernen

Wechsle mit `Tab` in die untere Liste, wähle einen Eintrag mit `✓` und
drücke `d`. Der Dialog nennt Pfad, Branch, Pull Request und alle ignorierten
Dateien. **Vorausgewählt ist Abbrechen.** Mit `Tab` wechselst du zu
Entfernen und bestätigst mit `Return`. Diese Tasten sind fest eingestellt.

Entfernt wird nur, wenn alle Bedingungen erfüllt sind. HyprKeepr prüft sie
nach deiner Bestätigung noch einmal.

- Der Branch-Commit ist der letzte Commit eines gemergten Pull Requests.
- Es gibt keine geänderten oder neuen Dateien.
- Der Worktree ist nicht gesperrt und nicht der Haupt-Checkout.
- Seit der Anzeige des Dialogs hat sich nichts geändert, auch nicht an den
  ignorierten Dateien.

HyprKeepr verwendet `git worktree remove` und `git branch -d`, niemals mit
Zwang. **Der Ordner landet nicht im Papierkorb.** Das gilt auch für ignorierte
Dateien wie `.env`. Remote-Branches bleiben unberührt.

Nach einem Squash-Merge kann Git den lokalen Branch behalten, wenn der
Remote-Branch schon gelöscht und per `git fetch --prune` ausgetragen ist.
HyprKeepr zeigt dann die Meldung von Git und versucht nichts weiter.

## CLI und MCP

Einen Worktree kannst du auch ohne Oberfläche entfernen, immer in zwei
Schritten. Es gelten dieselben Bedingungen.

```sh
hyprkeepr worktree check ~/Code/app-login
hyprkeepr worktree remove ~/Code/app-login <confirmation>
```

`check` ändert nichts. Es gibt als JSON aus, was gelöscht würde, samt
`ignored` für die ignorierten Dateien und `confirmation` für den zweiten
Schritt. `remove` prüft alles erneut und **löscht ohne weitere Rückfrage**.
Hat sich der Plan seit `check` geändert, gilt der Wert nicht mehr. Bei einer
Ablehnung steht der Grund auf der Fehlerausgabe.

Als MCP-Server startet HyprKeepr mit `mcp` über stdio. Trage den absoluten
Pfad zum Programm in deinen Client ein.

```json
{
  "mcpServers": {
    "hyprkeepr": {
      "command": "/Users/you/.cargo/bin/hyprkeepr",
      "args": ["mcp"]
    }
  }
}
```

| Werkzeug | Argumente |
| --- | --- |
| `scan` | Optional `roots` mit absoluten Pfaden. Anders als die CLI misst es große Dateien nur mit `storage: true`. |
| `worktree_check` | `path`, der absolute Pfad des Worktrees |
| `worktree_remove` | `path` und `confirmation` |

Die Beschreibung von `worktree_remove` verlangt, dass der Agent dir den
Plan zeigt und auf deine Zustimmung wartet. **HyprKeepr selbst kann deine
Zustimmung nicht prüfen.** Lass dieses Werkzeug im Client deshalb nicht
automatisch zu.

## Was viel Platz belegt

Mit `2` öffnest du die Speicherseite, mit `1` kehrst du zu den Repositories
zurück. Der erste Besuch startet die Suche, sobald alle Repositories
gelesen sind. **Die Seite zeigt nur an. HyprKeepr entfernt hier nichts.**

| Bereich | Was erscheint |
| --- | --- |
| Temporär | Deine Einträge in `/private/tmp` und im temporären Ordner deines Benutzers. Bei Claude Code zählt jede Sitzung einzeln. |
| Builds | Debug-Builds von Cargo, Swift Package Manager und Xcode in den Suchordnern, in allen bekannten Worktrees und in `DerivedData`. Ordner namens `build`, `dist` oder `out` siehst du nur zur Information. |
| App-Daten | Ordner in `~/Library/Application Support`, auch die von installierten Apps. |

Die Liste beginnt mit dem größten Eintrag. Einträge unter 1 MB werden nur
gezählt. Ein `✓` kennzeichnet Kandidaten zum Aufräumen, `!` Daten ohne
bekannte App und `·` geschützte Einträge. Rechts stehen der Grund und die
Einschätzung.

**Ein `!` beweist nicht, dass die Daten überflüssig sind.** HyprKeepr vergleicht
Namen mit installierten Apps, Werkzeugen, Hintergrunddiensten und deinen
Projekten. Ein Programm mit völlig anderem Ordnernamen erkennt es nicht.

### Schutzregeln

Ein Eintrag ist geschützt, sobald eine dieser Regeln zutrifft. Keine Option
schaltet sie ab.

- Ein Prozess hat darin eine Datei geöffnet oder arbeitet dort. Bei
  Debug-Builds zählt auch der Projektordner.
- Die letzte Änderung irgendeiner Datei darin ist zu neu.
- Er enthält einen Worktree, ein Repository mit offener Arbeit oder ein
  Repository mit ungewöhnlichen Git-Einstellungen.
- Die Sitzung von Claude Code läuft oder ihr Ende ist nicht belegt.
- Die App ist installiert, oder der Name passt zu einem Werkzeug oder Projekt.
- Ein Teil ist nicht lesbar oder liegt auf einem anderen Volume.

Schlägt eine Prüfung fehl, gilt der Eintrag als geschützt. Prozesse anderer
Benutzer kann HyprKeepr nicht sehen. Symbolischen Links folgt es nicht.

### Altersgrenzen und Ausnahmen

```lua
option("tmp_min_age_days", 7)
option("build_min_age_days", 2)
option("app_min_age_days", 30)
option("storage_exclude", { "~/Library/Application Support/Example" })
```

Die Werte sind ganze Tage von 1 bis 3650, die gezeigten Zahlen sind die
Vorgaben. `storage_exclude` blendet Ordner auf der Speicherseite aus. Die
Ordner aus `exclude` fehlen dort ebenfalls.

## Konfiguration

Die persönliche Datei ist `~/.config/hyprkeepr/config.lua`. Ohne sie gelten
die Vorgaben aus der Tabelle. Für den Einstieg kopierst du im Projektstamm
die [Vorlage](../Examples/keepr.lua).

```sh
mkdir -p ~/.config/hyprkeepr
cp -n Examples/keepr.lua ~/.config/hyprkeepr/config.lua
```

Schreibweise und [Lua-Umfang](Lua.md) entsprechen den anderen Apps. LuaJIT
ist im Programm enthalten. Das Homebrew-Paket brauchst du hier nicht.

```lua
option("roots", { "~/Repositories", "~/Code" })
option("exclude", { "~/Repositories/archive" })
```

| Option und Vorgabe | Wirkung |
| --- | --- |
| `roots` · `{ "~/Repositories" }` | Ordner für die Suche. Argumente auf der Kommandozeile ersetzen sie. |
| `exclude` · `{}` | Ordner, die die Suche auslässt. Sie gelten auch für Ordner aus Argumenten. |
| `language` · macOS | Sprache der Oberfläche, `de`, `en`, `fr`, `es` oder `it`. |
| `color_mode` · `auto` | Farbumfang, `truecolor`, `256`, `16` oder `none`. `auto` richtet sich nach dem Terminal und nach `NO_COLOR`. |
| `accent_color`, `good_color`, `warning_color`, `alert_color` | Farben als `#RRGGBB`. |

Pfade beginnen mit `/` oder `~/`. Setzt du eine Option mehrfach, zählt die
letzte Angabe. **Bei einem Fehler gilt keine einzige Zeile der Datei.**
Die Meldung nennt die Ursache. Beim Start beginnt dann kein Scan, im
laufenden Betrieb bleibt die letzte gültige Konfiguration aktiv. Die
Oberfläche liest die Datei nach jedem Speichern neu ein.

### Tasten

`bind("taste", "befehl")` belegt eine Taste innerhalb des Terminalfensters.
Die Vorlage enthält die vollständige Belegung. Anders als bei den globalen
Kürzeln von HyprMac darf die Zusatztaste fehlen, und es zählt das **getippte
Zeichen** statt der Position auf der US-Tastatur.

Möglich sind Buchstaben, Ziffern, Satzzeichen wie `/`, Pfeile, `return`, `tab`,
`space`, `escape`, `home`, `end`, `pageup` und `pagedown`. Ein Terminal
überträgt nicht jede Kombination. HyprKeepr lehnt daher unter anderem
`cmd`, `ctrl+i` (gleich `tab`) und `ctrl+shift` mit Buchstaben ab. `ctrl+c`
beendet das Programm immer und lässt sich nicht belegen. Für `alt` muss dein
Terminal die Wahltaste als Meta-Taste senden.

## Was der Scan liest

Für Skripte schreibt `scan --json` dieselben Daten ohne Oberfläche. Mit
`--no-storage` entfällt die Suche nach großen Dateien.

Die Suche folgt keinen symbolischen Links und endet an jedem Repository.
Ein Repository innerhalb eines anderen, etwa unter `vendor`, erscheint
deshalb nicht als eigener Eintrag. Verknüpfte Worktrees nennt Git selbst,
auch wenn sie außerhalb der durchsuchten Ordner liegen.

| Feld | Bedeutung |
| --- | --- |
| `remotes` | Namen der Remotes. Eine leere Liste heißt, dass das Repository nur lokal existiert. |
| `stashes` | Beschreibungen aller Stashes, der neueste zuerst. |
| `unpushed` | Anzahl der Commits, die auf keinem bekannten Remote-Branch liegen, und die letzten 50 davon. Beim Repository zählen alle lokalen Branches, beim Worktree nur sein Stand. |
| `worktrees` | Der Haupt-Checkout (`main`) und danach die verknüpften Worktrees mit Branch und Sperre. |
| `changed`, `untracked` | Anzahl der geänderten und der neuen Dateien. `files` nennt die ersten 200. |
| `pull_request` | `merged`, `not_merged` oder `unknown` mit einer Begründung. |
| `storage` | Platz auf dem Volume (`volume`), die Funde (`findings`) und die Summe der kleinen Einträge (`small`). |
| `allocated`, `modified` | Belegter Platz eines Funds in Byte und seine letzte Änderung in Unix-Sekunden. |
| `protections` | Alle Gründe gegen das Entfernen. Eine leere Liste kennzeichnet einen Kandidaten. |
| `error` | Die Meldung von Git, falls sich ein Repository oder Worktree nicht lesen lässt. Die übrigen Ergebnisse bleiben erhalten. |

**Der Scan ändert nichts** und ruft kein `git fetch` auf. Die Angaben zu
Remote-Branches entsprechen deinem letzten Abruf. Das JSON geht auf die
Standardausgabe, Hinweise gehen auf die Fehlerausgabe.

## Wann ein Branch als gemergt gilt

Nach einem Squash-Merge erkennt `git branch --merged` den Branch nicht.
HyprKeepr fragt deshalb GitHub. Der Status `merged` setzt einen gemergten
Pull Request voraus, dessen letzter Commit **genau dem lokalen Branch-Commit**
entspricht. Arbeitest du nach dem Merge weiter, gilt der Branch wieder als
offen.

Fehlt `gh`, bist du nicht angemeldet oder liegt das Remote nicht auf GitHub,
lautet der Status `unknown`. Hat ein Repository mehrere Remotes, wählt `gh`
das abgefragte Projekt. Mit `gh repo set-default` legst du es fest.
