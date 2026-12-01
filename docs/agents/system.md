# Scripts, themes, settings, niri

## Scripts

- `scripts/modex-ctl` (bash): front end for shell IPC (the commands are listed in the README), plus `shell
  islands|current|toggle|which`, `start`, `restart`, `brightness`, `doctor` (read-only), `fix-ydotool` (run as the user; refuses root; elevates only to write
  `/etc/udev/rules.d/70-uinput-uaccess.rules`; `MODEX_UINPUT`, `MODEX_UDEV_DIR` for tests).
- `scripts/modex-suggest` (Python): `watch` prints one JSON offer per line (clipboard link, screenshot, battery,
  calendar, download); local rules only, seen ids kept hashed in `suggest-seen.json`. `MODEX_SCREENSHOTS`,
  `MODEX_DOWNLOADS`, `MODEX_POWER_SUPPLY` override the folders.
- `scripts/modex-theme` (Python; with `shell: current` it turns niri borders off and sets struts from `current.rest`): `list|current|apply <id>|refresh [--out DIR] [--dry-run]`. Validates a theme
  and writes `theme.json`, `niri.kdl` (checked with `niri validate` first), `alacritty.toml`, `rofi.rasi`,
  `gtk.css` into the state folder, adds a marked `@import` to the user's gtk.css and sets gsettings. A failed step
  leaves the previous state.
- `scripts/modex-migrate`: backs up, moves a setup to the generated theme files, rolls back on failure.

Test overrides: `MODEX_STATE_DIR`, `MODEX_CONFIG_DIR`, `MODEX_THEMES_DIR`, `MODEX_NIRI_DIR`,
`MODEX_BACKUP_ROOT`, `MODEX_NO_GSETTINGS=1`, `MODEX_QS`, `MODEX_CURRENT_DIR`. QML also reads `MODEX_ROOT` and
`MODEX_AI_DIR`.

## Themes

`themes/<id>.json`; colours are `#RRGGBB` or `#AARRGGBB` (Qt order). Schema is in
[../contract.md](../contract.md). Text and status colours must keep a contrast of at least 4.5:1
(`tests/test_theme.py`).

## Ids repeated in several places

| Added thing | Update |
|---|---|
| theme | `themes/`, `modex-theme` `THEME_IDS`, `modex-migrate` `KNOWN`, `modex-ctl` `THEMES`, `Settings.themeIds`, `Cfg.themeIds`, `modex_ai.THEME_IDS`, tests |
| bar layout | `Settings.styles`, `modex-ctl` `BARS`, `modex_ai.BAR_STYLES` |
| preset | `Settings.builtinPresets`, `modex-ctl` `PRESETS`, `modex_ai.PRESET_IDS` |
| IPC command | `ModexIpc.qml`, `quickshell-current/Ipc.qml`, `modex-ctl`, binds if wanted |

## Settings and state

- `~/.config/modex/shell.json`: user settings, shared. `shell` picks the version, `current{}` belongs to
  Current. Both shells keep unknown keys.
- `shell.json` `ai{}` is read by the backend (keys in `ai/PROTOCOL.md`); memory notes live in `~/Documents/Modex`.
- `~/.config/modex/ai.env`: API key. `~/.config/modex/wallpaper`: optional image or link.
- `~/.local/state/modex/`: generated theme files and AI state.

## niri and links

`config/niri/config.kdl` is the user's whole niri config; it includes `theme.kdl` (link to the generated
`niri.kdl`) and `modex/modex-shell.kdl` (startup and binds). Binds must not collide between the two files.
Check with `niri validate -c <file>` before it reaches the live config.

Links on this machine: `~/.config/quickshell/modex`, `~/.config/niri/config.kdl`, `~/.config/niri/modex`,
`~/.config/niri/theme.kdl`, `~/.config/modex/themes`. There is no installer (the README lists the steps).
`~/.local/bin/modex-ctl` is not needed (binds call the script by full path), but `doctor` looks for it and for
`~/.config/niri/modex-shell.kdl`, so it warns about both.
