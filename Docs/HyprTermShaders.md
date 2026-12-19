# HyprTerm – Shader-Katalog

Ein animierter Hintergrund besteht aus einem Motiv und seinen Reglern.
Für langsame, fein gezeichnete Polarlichter kannst du diese Zeilen in
`~/.config/hyprterm/config.lua` oder in die
[Projektdatei](HyprTerm.md#projektordner) übernehmen.

```lua
option("background_shader", "aurora")
shader("aurora", { speed = 0.4, scale = 1.2, curtain_height = 0.55, rays = 0.8 })
```

`option` wählt das Motiv aus. Mit `shader` kannst du auch schon andere
Motive einstellen. Gib jedes Motiv nur einmal pro Datei an. Teilangaben
reichen. Die Werte der Projektdatei ergänzen die persönlichen Werte
je Regler. In beiden Dateien gelten dieselben Bereiche.

- `speed` bestimmt das Tempo von `0` bis `4`. Der Standard ist `1`. Bei
  `0` oder „Bewegung reduzieren“ in macOS bleibt das Bild stehen.
- `scale` reicht von `0.25` bis `4`. Der Standard ist `1`. Höhere Werte
  vergrößern die Details.
- Die beiden weiteren Regler hängen vom Motiv ab. Die Tabellen nennen
  jeweils den Standardwert und in Klammern den zulässigen Bereich.
  Schreibe Dezimalzahlen in Lua mit Punkt.

[Deckkraft und Effektstärke](HyprTerm.md#hintergrund-und-deckkraft) kannst
du unabhängig davon einstellen. Für eine einfarbige Fläche verwende
`option("background_shader", "none")`.

## Zufallsauswahl

Für ein zufälliges Motiv ersetze die bisherige Auswahl durch diese Zeile.

```lua
option("background_shader", "random")
```

HyprTerm merkt sich die Auswahl pro Fenster und Projekt. Mit `cd` zurück
in ein besuchtes Projekt siehst du wieder dasselbe Motiv. Ein neues
Fenster würfelt neu. HyprTerm verwendet als Projektgrenze zuerst die
nächste gültige `.hyprterm.lua`, dann die passendste persönliche
`project(...)`-Regel, sonst den nächsten Git-Ordner oder Worktree.
Übrige Ordner teilen sich die Auswahl des Fensters. Ein Fenster schöpft
den Vorrat einmal aus, bevor ein Motiv erneut zur Wahl steht.

Stelle die einzelnen Motive mit `shader(...)` ein. Die Einstellungen
greifen auch, wenn der Zufall das Motiv auswählt. `random` und `none`
selbst haben keine Regler.

## Wolken und Polarlichter

| Motiv | Regler 1 | Regler 2 |
| --- | --- | --- |
| `hot-pink-clouds` · Hot Pink | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `turquoise-clouds` · Türkis | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `violet-clouds` · Violett | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `blue-clouds` · Blau | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `green-clouds` · Grün | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `amber-clouds` · Bernstein | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `red-clouds` · Rot | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `rainbow-clouds` · Wolken in Spektralfarben | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `sunset-clouds` · Abendrot | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `aurora` · Grün und Violett | `curtain_height` · `0.48` (0.1–0.9) | `rays` · `0.6` (0–1) |
| `aurora-ice` · Eisblau | `curtain_height` · `0.48` (0.1–0.9) | `rays` · `0.6` (0–1) |
| `aurora-rose` · Rosarot | `curtain_height` · `0.48` (0.1–0.9) | `rays` · `0.6` (0–1) |
| `aurora-amber` · Gold und Rot | `curtain_height` · `0.48` (0.1–0.9) | `rays` · `0.6` (0–1) |

## Wasser, Himmel und Muster

| Motiv | Regler 1 | Regler 2 |
| --- | --- | --- |
| `water` · Lichtbrechung im Wasser | `wave_height` · `0.55` (0–1) | `caustics` · `0.65` (0–1) |
| `starfield` · Sternenfeld mit Tiefenwirkung | `density` · `0.65` (0.05–1) | `twinkle` · `0.55` (0–1) |
| `rainbow` · Regenbogen im Nebel | `arc_width` · `0.18` (0.04–0.5) | `saturation` · `0.88` (0–1) |
| `psychedelic` · Kaleidoskop | `symmetry` · `7` (3–14) | `warp` · `0.6` (0–1) |
| `fireflies` · Glühwürmchen | `density` · `0.58` (0.05–1) | `glow` · `0.7` (0–1.5) |
| `contours` · Höhenlinien | `interval` · `0.075` (0.025–0.2) | `line_width` · `0.05` (0.02–0.2) |
| `silk` · Seidenfalten | `folds` · `6` (2–12) | `sheen` · `0.7` (0–1.5) |
