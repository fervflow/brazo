# slate themes

Six Omarchy-compatible palettes used by `slate-theme`:

| Theme | Source |
|---|---|
| `catppuccin` | Omarchy `themes/catppuccin` (MIT) |
| `catppuccin-latte` | Omarchy `themes/catppuccin-latte` (MIT) |
| `everforest` | Omarchy `themes/everforest` (MIT) |
| `tokyo-night` | Omarchy `themes/tokyo-night` (MIT) |
| `daybreak` | personal theme by fer |
| `nightfall` | personal theme by fer |

The standard themes are palettes only; their wallpapers are not vendored. Drop a
`backgrounds/` directory into a theme (or place the theme under
`~/.config/slate/themes/<name>/`) and `slate-theme` will use the first image as the
wallpaper. Daybreak and Nightfall also support a `backgrounds/` directory.

To add a theme, copy an Omarchy theme directory and keep `colors.toml`. Standard Omarchy
themes use `color0..color15`; Daybreak/Nightfall use named ANSI roles. The generator
supports both.
