# HyprKeepr

[Übersicht](../README.md) · [Systemaufbau](Architecture.md) · [HyprTerm](HyprTerm.md)

HyprKeepr zeigt, in welchen lokalen Git-Repositories Arbeit liegen geblieben
ist. Das Terminalprogramm ist in Rust geschrieben und läuft unabhängig
von HyprMac, HyprTerm und HyprBrowser.

## Bauen und starten

Du brauchst Rust und Git. Für den Status von Pull Requests verwendet
HyprKeepr die [GitHub CLI](https://cli.github.com) (`gh`) mit deiner Anmeldung.

```sh
cargo install --locked --path Keepr
~/.cargo/bin/hyprkeepr scan --json
```

Der Scan sucht unter `~/Repositories`. Andere Ordner gibst du als Argumente
oder in der [Konfiguration](#konfiguration) an.

```sh
~/.cargo/bin/hyprkeepr scan --json ~/Code ~/Work
```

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
| `color_mode` · `auto` | Farbumfang, `truecolor`, `256`, `16` oder `none`. |
| `accent_color`, `good_color`, `warning_color`, `alert_color` | Farben als `#RRGGBB`. |

Pfade beginnen mit `/` oder `~/`. Setzt du eine Option mehrfach, zählt die
letzte Angabe. **Bei einem Fehler gilt keine einzige Zeile der Datei.**
Der Scan nennt die Ursache und startet nicht.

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

Befehle und Tasten gelten erst für die Oberfläche, die als nächster Schritt folgt.

## Was der Scan liest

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
