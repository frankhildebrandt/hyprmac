# HyprTerm shader reference

Choose **View → Background…** to [try effects and their controls in
this window](HyprTerm.md#appearance-per-window). The menu, Lua and the
Command API use the same ranges. Each control’s tooltip shows its Lua name.

To try
slow-moving, finely layered northern lights, put these lines in
`~/.config/hyprterm/config.lua` or in your
[project file](HyprTerm.md#project-directories).

```lua
option("background_shader", "aurora")
shader("aurora", { speed = 0.4, scale = 1.2, curtain_height = 0.55, rays = 0.8 })
```

`option` selects the effect. Use `shader` to configure any effect in
advance. List each effect at most once per file. You can set just the
controls you want. The project file overrides individual controls from
your personal file. The same ranges apply to both files.

- `speed` ranges from `0` to `4` and defaults to `1`. Set it to `0` or
  turn on Reduce Motion in macOS for a still image.
- `scale` ranges from `0.25` to `4` and defaults to `1`. Higher values
  make details larger.
- Each effect has two more controls. The tables show the default value
  followed by the allowed range in parentheses. Use a decimal point in Lua.

Set [background opacity and effect strength](HyprTerm.md#background-and-opacity)
separately. For a solid background use `option("background_shader", "none")`.

## Random selection

For a random effect, replace the current selection with this line.

```lua
option("background_shader", "random")
```

HyprTerm remembers its choice per window and project. Return to a project
with `cd` to see the same effect again. Each new window chooses independently.
The project boundary is the closest valid `.hyprterm.lua`, then the most
specific personal `project(...)` rule, then the nearest Git repository or
worktree. All other directories in a window share one choice. The window
uses every available effect once before any can be chosen again.

Use `shader(...)` to tune individual effects. Those settings also apply when
the effect is picked at random. Neither `random` nor `none` has controls.

## Clouds and northern lights

| Effect | Control 1 | Control 2 |
| --- | --- | --- |
| `hot-pink-clouds` · Hot pink | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `turquoise-clouds` · Turquoise | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `violet-clouds` · Violet | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `blue-clouds` · Blue | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `green-clouds` · Green | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `amber-clouds` · Amber | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `red-clouds` · Red | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `rainbow-clouds` · Spectrum clouds | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `sunset-clouds` · Sunset clouds | `coverage` · `0.5` (0–1) | `glow` · `1` (0–2) |
| `aurora` · Green and violet | `curtain_height` · `0.48` (0.1–0.9) | `rays` · `0.6` (0–1) |
| `aurora-ice` · Ice blue | `curtain_height` · `0.48` (0.1–0.9) | `rays` · `0.6` (0–1) |
| `aurora-rose` · Rose pink | `curtain_height` · `0.48` (0.1–0.9) | `rays` · `0.6` (0–1) |
| `aurora-amber` · Gold and red | `curtain_height` · `0.48` (0.1–0.9) | `rays` · `0.6` (0–1) |

## Water, skies and patterns

| Effect | Control 1 | Control 2 |
| --- | --- | --- |
| `water` · Underwater light | `wave_height` · `0.55` (0–1) | `caustics` · `0.65` (0–1) |
| `starfield` · Layered star field | `density` · `0.65` (0.05–1) | `twinkle` · `0.55` (0–1) |
| `rainbow` · Rainbow in mist | `arc_width` · `0.18` (0.04–0.5) | `saturation` · `0.88` (0–1) |
| `psychedelic` · Kaleidoscope | `symmetry` · `7` (3–14) | `warp` · `0.6` (0–1) |
| `fireflies` · Fireflies | `density` · `0.58` (0.05–1) | `glow` · `0.7` (0–1.5) |
| `contours` · Contour lines | `interval` · `0.075` (0.025–0.2) | `line_width` · `0.05` (0.02–0.2) |
| `silk` · Silk folds | `folds` · `6` (2–12) | `sheen` · `0.7` (0–1.5) |

## Glyphs and displays

Try this project file for slow streams of green symbols with bright tips
and long trails. `trail_length` sets the length in characters. Lower
`depth_falloff` values make the layers farther away look dimmer.

```lua
option("background_shader", "glyph-rain")
shader("glyph-rain", {
  speed = 0.65,
  scale = 1.15,
  trail_length = 18,
  depth_falloff = 0.45,
})
```

| Effect | Control 1 | Control 2 |
| --- | --- | --- |
| `glyph-rain` · Green symbol rain | `trail_length` · `14` (4–32) | `depth_falloff` · `0.55` (0.2–0.9) |
| `split-flap-wall` · Split-flap display | `flip_rate` · `0.08` (0.01–0.4) | `panel_gap` · `0.06` (0.02–0.15) |
| `punched-tape` · Backlit paper tape | `hole_density` · `0.45` (0.1–0.8) | `tape_angle` · `0.35` (-1.2–1.2) |
| `circuit-pulse` · Glowing circuit traces | `pulse_density` · `0.2` (0.05–0.6) | `trace_width` · `0.08` (0.03–0.18) |
| `mainframe-lamps` · Mainframe indicator lamps | `lamp_activity` · `0.25` (0–0.8) | `filament_lag` · `0.7` (0.4–2) |

## Film and optics

| Effect | Control 1 | Control 2 |
| --- | --- | --- |
| `projector-dust` · Dust in a projector beam | `beam_width` · `0.32` (0.1–0.8) | `dust_amount` · `0.5` (0–1) |
| `cathode-roll` · CRT with a rolling band | `curvature` · `0.12` (0–0.35) | `roll_strength` · `0.25` (0–0.6) |
| `tape-tracking` · Video tracking noise | `tracking_error` · `0.3` (0–1) | `chroma_shift` · `0.006` (0–0.02) |
| `anamorphic-drift` · Lens streaks and oval lights | `streak_length` · `0.45` (0.1–1) | `bokeh_stretch` · `1.7` (1–2.5) |
| `celluloid-burn` · Burning film edges | `edge_glow` · `0.4` (0.1–0.8) | `burn_extent` · `0.35` (0.1–0.7) |

## City at night

| Effect | Control 1 | Control 2 |
| --- | --- | --- |
| `blinds-noir` · Light through blinds and smoke | `slat_angle` · `0.18` (-0.6–0.6) | `smoke_amount` · `0.35` (0–1) |
| `rain-on-glass` · Streetlights through raindrops | `drop_density` · `0.4` (0.1–0.9) | `refraction` · `0.25` (0–0.6) |
| `wet-neon` · Neon on wet asphalt | `wetness` · `0.6` (0.1–1) | `neon_hue_shift` · `0` (-0.5–0.5) |
| `night-windows` · Lighted towers | `lit_ratio` · `0.18` (0.02–0.6) | `haze` · `0.3` (0–0.8) |
| `long-exposure` · Traffic trails on a bend | `lane_spread` · `0.4` (0.1–0.9) | `curve_bend` · `0.35` (-1–1) |

## Futuristic spaces

| Effect | Control 1 | Control 2 |
| --- | --- | --- |
| `synth-horizon` · Grid under a striped sun | `horizon_height` · `0.55` (0.3–0.8) | `sun_size` · `0.18` (0.05–0.35) |
| `light-corridor` · Light strips in a passage | `frame_spacing` · `1.6` (0.6–4) | `corridor_roll` · `0` (-0.5–0.5) |
| `monolith-dawn` · Tower in the morning mist | `slab_height` · `0.5` (0.2–0.8) | `shaft_strength` · `0.35` (0–0.8) |
| `hologram-solids` · Projected wireframes | `wire_width` · `0.004` (0.002–0.012) | `scan_strength` · `0.2` (0–0.6) |
| `reactor-shaft` · Rotating reactor rings | `ring_count` · `9` (4–18) | `core_glow` · `0.35` (0.1–0.7) |

## Space

| Effect | Control 1 | Control 2 |
| --- | --- | --- |
| `event-horizon` · Glowing accretion disk | `disk_tilt` · `0.22` (0.05–0.6) | `doppler_bias` · `0.5` (0–1) |
| `ringed-giant` · Gas giant and rings | `ring_tilt` · `0.28` (0.05–0.8) | `band_turbulence` · `0.3` (0–1) |
| `total-eclipse` · Solar eclipse | `corona_reach` · `0.45` (0.15–1) | `filament_detail` · `5` (2–10) |
| `brass-orrery` · Brass planetarium | `orbit_tilt` · `0.45` (0.1–1) | `brass_sheen` · `0.3` (0–0.7) |
| `orbital-night` · City lights from orbit | `city_density` · `0.3` (0.05–0.8) | `limb_glow` · `0.35` (0.1–0.7) |

## Nature in motion

| Effect | Control 1 | Control 2 |
| --- | --- | --- |
| `lamplight-snow` · Snow under a street lamp | `flake_density` · `0.45` (0.1–0.9) | `wind_drift` · `0.2` (-1–1) |
| `pine-parallax` · Layered pine forest | `tree_density` · `0.6` (0.2–1) | `mist_height` · `0.35` (0–0.8) |
| `lava-crust` · Glowing cracks in basalt | `crack_width` · `0.07` (0.02–0.2) | `heat` · `0.4` (0.1–0.8) |
| `deep-jellies` · Luminous jellyfish | `pulse_depth` · `0.25` (0.05–0.5) | `tentacle_length` · `0.4` (0.1–0.8) |
| `starling-swarm` · Starling flock at dusk | `flock_density` · `0.6` (0.2–1) | `fold_strength` · `0.45` (0.1–0.9) |

## Art and materials

| Effect | Control 1 | Control 2 |
| --- | --- | --- |
| `halftone-tide` · Two-color print screen | `dot_contrast` · `0.5` (0.1–1) | `misregister` · `0.12` (0–0.4) |
| `paper-canyon` · Cut-paper canyon | `layer_count` · `7` (3–10) | `shadow_depth` · `0.4` (0–0.8) |
| `deco-fans` · Gold fans on lacquer | `fan_rings` · `5` (2–10) | `sheen_width` · `0.35` (0.1–0.8) |
| `kintsugi-veins` · Gold seams in ceramic | `vein_width` · `0.025` (0.01–0.07) | `shard_tint` · `0.15` (0–0.5) |
| `stained-glass` · Stained glass rose window | `lead_width` · `0.06` (0.02–0.14) | `glass_saturation` · `0.6` (0–1) |

## Mechanics and oscillation

| Effect | Control 1 | Control 2 |
| --- | --- | --- |
| `magnetic-filings` · Iron filings in a magnetic field | `filing_length` · `0.7` (0.3–1.2) | `pole_distance` · `0.5` (0.2–1) |
| `zen-rake` · Raked sand in moonlight | `groove_spacing` · `0.035` (0.015–0.08) | `stone_influence` · `0.3` (0.1–0.7) |
| `clockwork-depth` · Gears and a balance wheel | `tooth_depth` · `0.08` (0.03–0.16) | `balance_swing` · `0.6` (0.1–1.2) |
| `vinyl-groove` · Light on vinyl grooves | `groove_contrast` · `0.3` (0.05–0.7) | `highlight_width` · `0.16` (0.05–0.4) |
| `harmonograph` · A double pendulum’s trace | `frequency_ratio` · `1.5` (1–3) | `trace_decay` · `0.5` (0.1–1) |
