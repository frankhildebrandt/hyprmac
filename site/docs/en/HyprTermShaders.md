# HyprTerm shader reference

An animated background combines an effect and its controls. To try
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
