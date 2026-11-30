# modex contract

Work only in ~/modex-next (branch `rework`). ~/modex is LIVE: never edit it. Never write to ~/.config, ~/.local
or run gsettings/niri actions while developing; use a scratch HOME or `--dry-run`/`--out DIR`.
Do not commit, install packages, or add Python deps. Runtime paths assume the final location /home/mo/modex.
All user-visible paths come from $HOME; never put user input into a shell string (pass argv lists).

## Themes
`themes/<id>.json`, ids: glass, glass-light, obsidian, midnight, paper, sand, wallpaper (wallpaper = fallback palette).
{ "id","name","light":bool,
  "surface","surfaceAlt","text","muted","chip","chipHover","rim","accent","good","warn","bad",   // "#RRGGBB" or "#AARRGGBB" (Qt order)
  "radius":int,"gap":int,"blur":bool,"shadow":bool,"windowOpacity":float,
  "wall":[c1,c2,c3],                                  // gradient used when no wallpaper file is set
  "terminal":{"bg","fg","cursor","ansi":[16 colours]} }
`scripts/modex-theme list|current|apply <id>|refresh` writes ATOMICALLY (temp + rename):
- ~/.local/state/modex/theme.json  resolved theme; the shell only reads this
- ~/.local/state/modex/niri.kdl    layout/window-rule/layer-rule (blur + geometry-corner-radius for namespaces
  ^modex-(bar|notch|panel|launcher)), validated with `niri validate` BEFORE it replaces the old file
- ~/.local/state/modex/alacritty.toml (already imported by the user's alacritty.toml), rofi.rasi (colours only),
  gtk.css (colour @defines only; user's own gtk.css must be kept, only an @import added once, between markers)
- gsettings color-scheme, and gtk-theme adw-gtk3 / adw-gtk3-dark only if installed
wallpaper theme: run matugen if installed on ~/.config/modex/wallpaper (file or symlink), else use fallback palette.
An unknown id or any failed step leaves the previous state intact and exits non-zero.

## Settings: ~/.config/modex/shell.json
{ "theme", "barStyle": tabs|frame|islands|strip|hairline, "accent": ""|"#RRGGBB", "scale": 0.85..1.3,
  "radius": -1(theme)|0..28, "animation": 0(off)..2, "clock24": bool, "showSeconds": bool,
  "left":[ids], "right":[ids], "hub":[ids], "barOpacity": 0.3..1, "wallpaper": path|"" , "ai": {"perMinute":10,"perDay":200} }
Missing/invalid keys fall back to defaults; unknown keys are preserved on save. Old keys (barStyle capsules etc.) map to tabs.

## AI: ai/modex_ai.py <prompt>, newline-delimited JSON on stdout
route{model,tier} tool{icon,label} confirm{command,reason} response{text} error{text} quota{minuteLeft,dayLeft,resetSec}
`--quota` prints one quota event without spending anything. Models ONLY gemini-3.5-flash-lite and gemini-4-hydrogen.
Every API call (tool hops included) counts; state in ~/.local/state/modex/ai-quota.json under flock; refuse BEFORE the call.

## IPC (qs -c modex ipc call modex ...)
setTheme(id) cycleTheme setBarStyle(id) cycleBarStyle toggleCalendar toggleLauncher toggleAssistant(prompt)
toggleMedia toggleSettings dismiss showCustom(title,subtitle,icon,ms) quit-free. Every one returns a string.
Keep aliases setLayout, cycleLayout, openAssistant, toggleSpotlight, toggleFocus.

## Keyboard rule
No surface may hold exclusive keyboard focus unless the user opened a text entry (click or shortcut), and Esc, outside
click, the shortcut again and `modex-ctl dismiss` must all release it. Bare Escape is never bound in niri.
