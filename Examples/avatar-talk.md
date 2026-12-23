---
transition: slide
---

# Ein Vortrag aus Text

Diese Datei ist der ganze Vortrag. Jede Überschrift beginnt eine Folie.

<!-- Alle begrüßen und kurz warten. -->

```slide
{ "gesture": "welcome", "card": { "label": "HyprAvatar" }, "commands": [["avatar.light", "holodeck"]] }
```

# Drei gute Gründe

* Schnell geschrieben
* Leicht zu ändern
* Neben dem Code versioniert

<!-- Mit next kommt ein Punkt nach dem anderen. -->

# Der Stand der Dinge

- [x] Gliederung
- [x] Folien
- [ ] Applaus

# In Zahlen

| Format | Folien aus | Notizen |
| --- | --- | --- |
| Markdown | Überschriften | Kommentare |
| PDF | Seiten | keine |
| JSON | `slides` | `notes` |

# Auch Abläufe

```mermaid
flowchart LR
  text([Text]) --> agent[Agent]
  agent --> check{Passt alles?}
  check -->|ja| stage[Bühne]
  check -->|nein| text
```

# Auch Quelltext

```swift
struct Talk {
  let slides: [Slide]

  func begin() { slides.forEach(show) }
}
```

# Zwei Wege zum Vortrag

Eingerückte Punkte werden zu Spalten.

- Text
  - Schnell geändert
  - Läuft überall
- Folien als JSON
  - Jedes Detail in der Hand
  - Werte und Diagramme

---

> Eine Trennlinie beginnt eine Folie ohne Titel.
>
> — Axo, Bühnenfigur

# Danke!

<!-- say: Das war es schon. Vielen Dank fürs Zuschauen! -->

```slide
{ "effect": "confetti", "gesture": "bow" }
```
