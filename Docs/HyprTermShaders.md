# HyprTerm – Shader-Katalog

Unter **Darstellung → Hintergrund …** kannst du die Motive und ihre
Regler [im aktuellen Fenster ausprobieren](HyprTerm.md#darstellung-pro-fenster).
Die Wertebereiche in der Menüleiste, in Lua und in der Command API sind gleich.
Der Hilfetext am Regler zeigt den Namen für Lua.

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

## Zeichen und Anzeigen

Für langsam fallende grüne Fantasiezeichen mit hellen Köpfen und langen
Spuren eignet sich diese Projektdatei. `trail_length` legt die Länge einer
Spur in Zeichen fest. Ein kleineres `depth_falloff` lässt die weiter
hinten liegenden Zeichen stärker verblassen.

```lua
option("background_shader", "glyph-rain")
shader("glyph-rain", {
  speed = 0.65,
  scale = 1.15,
  trail_length = 18,
  depth_falloff = 0.45,
})
```

| Motiv | Regler 1 | Regler 2 |
| --- | --- | --- |
| `glyph-rain` · Grüner Zeichenregen | `trail_length` · `14` (4–32) | `depth_falloff` · `0.55` (0.2–0.9) |
| `split-flap-wall` · Fallblattanzeige | `flip_rate` · `0.08` (0.01–0.4) | `panel_gap` · `0.06` (0.02–0.15) |
| `punched-tape` · Lochstreifen im Gegenlicht | `hole_density` · `0.45` (0.1–0.8) | `tape_angle` · `0.35` (-1.2–1.2) |
| `circuit-pulse` · Leuchtende Leiterbahnen | `pulse_density` · `0.2` (0.05–0.6) | `trace_width` · `0.08` (0.03–0.18) |
| `mainframe-lamps` · Glühlampen am Großrechner | `lamp_activity` · `0.25` (0–0.8) | `filament_lag` · `0.7` (0.4–2) |

## Film und Optik

| Motiv | Regler 1 | Regler 2 |
| --- | --- | --- |
| `projector-dust` · Staub im Projektorlicht | `beam_width` · `0.32` (0.1–0.8) | `dust_amount` · `0.5` (0–1) |
| `cathode-roll` · Bildröhre mit wanderndem Balken | `curvature` · `0.12` (0–0.35) | `roll_strength` · `0.25` (0–0.6) |
| `tape-tracking` · Spurstörungen auf Videoband | `tracking_error` · `0.3` (0–1) | `chroma_shift` · `0.006` (0–0.02) |
| `anamorphic-drift` · Linsenreflexe und ovale Lichter | `streak_length` · `0.45` (0.1–1) | `bokeh_stretch` · `1.7` (1–2.5) |
| `celluloid-burn` · Glühende Filmränder | `edge_glow` · `0.4` (0.1–0.8) | `burn_extent` · `0.35` (0.1–0.7) |

## Stadt bei Nacht

| Motiv | Regler 1 | Regler 2 |
| --- | --- | --- |
| `blinds-noir` · Jalousielicht im Rauch | `slat_angle` · `0.18` (-0.6–0.6) | `smoke_amount` · `0.35` (0–1) |
| `rain-on-glass` · Regentropfen im Straßenlicht | `drop_density` · `0.4` (0.1–0.9) | `refraction` · `0.25` (0–0.6) |
| `wet-neon` · Neon auf nassem Asphalt | `wetness` · `0.6` (0.1–1) | `neon_hue_shift` · `0` (-0.5–0.5) |
| `night-windows` · Beleuchtete Hochhäuser | `lit_ratio` · `0.18` (0.02–0.6) | `haze` · `0.3` (0–0.8) |
| `long-exposure` · Lichtspuren im Straßenbogen | `lane_spread` · `0.4` (0.1–0.9) | `curve_bend` · `0.35` (-1–1) |

## Futuristische Räume

| Motiv | Regler 1 | Regler 2 |
| --- | --- | --- |
| `synth-horizon` · Gitter unter einer Streifensonne | `horizon_height` · `0.55` (0.3–0.8) | `sun_size` · `0.18` (0.05–0.35) |
| `light-corridor` · Lichtfugen im Korridor | `frame_spacing` · `1.6` (0.6–4) | `corridor_roll` · `0` (-0.5–0.5) |
| `monolith-dawn` · Säule im Morgennebel | `slab_height` · `0.5` (0.2–0.8) | `shaft_strength` · `0.35` (0–0.8) |
| `hologram-solids` · Projizierte Drahtkörper | `wire_width` · `0.004` (0.002–0.012) | `scan_strength` · `0.2` (0–0.6) |
| `reactor-shaft` · Rotierende Reaktorringe | `ring_count` · `9` (4–18) | `core_glow` · `0.35` (0.1–0.7) |

## Weltraum

| Motiv | Regler 1 | Regler 2 |
| --- | --- | --- |
| `event-horizon` · Glutscheibe am schwarzen Loch | `disk_tilt` · `0.22` (0.05–0.6) | `doppler_bias` · `0.5` (0–1) |
| `ringed-giant` · Gasriese mit Ringen | `ring_tilt` · `0.28` (0.05–0.8) | `band_turbulence` · `0.3` (0–1) |
| `total-eclipse` · Sonnenfinsternis | `corona_reach` · `0.45` (0.15–1) | `filament_detail` · `5` (2–10) |
| `brass-orrery` · Planetarium aus Messing | `orbit_tilt` · `0.45` (0.1–1) | `brass_sheen` · `0.3` (0–0.7) |
| `orbital-night` · Stadtlichter aus dem Orbit | `city_density` · `0.3` (0.05–0.8) | `limb_glow` · `0.35` (0.1–0.7) |

## Natur und Bewegung

| Motiv | Regler 1 | Regler 2 |
| --- | --- | --- |
| `lamplight-snow` · Schnee im Laternenlicht | `flake_density` · `0.45` (0.1–0.9) | `wind_drift` · `0.2` (-1–1) |
| `pine-parallax` · Tannenwald mit Tiefenwirkung | `tree_density` · `0.6` (0.2–1) | `mist_height` · `0.35` (0–0.8) |
| `lava-crust` · Glühende Basaltspalten | `crack_width` · `0.07` (0.02–0.2) | `heat` · `0.4` (0.1–0.8) |
| `deep-jellies` · Leuchtende Quallen | `pulse_depth` · `0.25` (0.05–0.5) | `tentacle_length` · `0.4` (0.1–0.8) |
| `starling-swarm` · Starenschwarm in der Dämmerung | `flock_density` · `0.6` (0.2–1) | `fold_strength` · `0.45` (0.1–0.9) |

## Kunst und Materialien

| Motiv | Regler 1 | Regler 2 |
| --- | --- | --- |
| `halftone-tide` · Zweifarbiges Druckraster | `dot_contrast` · `0.5` (0.1–1) | `misregister` · `0.12` (0–0.4) |
| `paper-canyon` · Schlucht aus Papierschichten | `layer_count` · `7` (3–10) | `shadow_depth` · `0.4` (0–0.8) |
| `deco-fans` · Goldene Fächer auf Lack | `fan_rings` · `5` (2–10) | `sheen_width` · `0.35` (0.1–0.8) |
| `kintsugi-veins` · Goldfugen in Keramik | `vein_width` · `0.025` (0.01–0.07) | `shard_tint` · `0.15` (0–0.5) |
| `stained-glass` · Leuchtende Glasrosette | `lead_width` · `0.06` (0.02–0.14) | `glass_saturation` · `0.6` (0–1) |

## Mechanik und Schwingung

| Motiv | Regler 1 | Regler 2 |
| --- | --- | --- |
| `magnetic-filings` · Eisenspäne im Magnetfeld | `filing_length` · `0.7` (0.3–1.2) | `pole_distance` · `0.5` (0.2–1) |
| `zen-rake` · Geharkter Sand im Mondlicht | `groove_spacing` · `0.035` (0.015–0.08) | `stone_influence` · `0.3` (0.1–0.7) |
| `clockwork-depth` · Zahnräder und Unruh | `tooth_depth` · `0.08` (0.03–0.16) | `balance_swing` · `0.6` (0.1–1.2) |
| `vinyl-groove` · Licht auf Schallplattenrillen | `groove_contrast` · `0.3` (0.05–0.7) | `highlight_width` · `0.16` (0.05–0.4) |
| `harmonograph` · Spur eines Doppelpendels | `frequency_ratio` · `1.5` (1–3) | `trace_decay` · `0.5` (0.1–1) |
