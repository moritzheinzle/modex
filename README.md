# modex

A Quickshell shell for niri: three floating glass islands (left: workspaces and the hub, centre: the dynamic island, right: status).

## Install and links
Repo lives at `~/modex`. Needed links (the installer sets them; `modex-ctl doctor` checks them):
`~/.config/quickshell/modex -> ~/modex/quickshell`, `~/.config/niri/modex-shell.kdl` (included from your niri config), `modex-ctl` in `~/.local/bin`.
Start with `qs -c modex` (niri does it through `spawn-at-startup`). Restart: `modex-ctl restart`.

## Keys (niri config.kdl)
Mod+Space spotlight and assistant, Mod+D same field, brightness keys call `modex-ctl brightness up|down`, `modex-ctl hub|settings|calendar|media|dismiss`.
Mod+Ctrl+Space asks by voice (press, speak, press again; Esc cancels), Mod+A asks about the selected text, the Screen button (or `modex-ctl ask-screen`) about a screen region.

## Settings
Open with the gear or `modex-ctl settings`; stored in `~/.config/modex/shell.json` (written atomically, `version` key, unknown keys kept).
Presets: `modex-ctl preset <id|cycle>` (default Liquid Islands). Themes: `modex-ctl theme <id|cycle>`.

## Troubleshooting
`modex-ctl doctor` prints what is missing and how to fix it (read only). Invalid JSON in shell.json or theme.json is ignored with defaults.
Wi-Fi needs nmcli, Bluetooth bluetoothctl, copy buttons wl-copy. Logs: `qs -c modex log`.

## Rollback
`git reset --keep <commit>` in the repo, then `modex-ctl restart`. Your files in `~/.config/modex` are untouched.

More detail: docs/contract.md.
