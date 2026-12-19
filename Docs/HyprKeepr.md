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

Der Scan sucht unter `~/Repositories`. Für andere Ordner gibst du sie als
Argumente an.

```sh
~/.cargo/bin/hyprkeepr scan --json ~/Code ~/Work
```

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
