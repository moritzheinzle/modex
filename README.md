# modex

A desktop shell for the niri compositor on Quickshell, with a built-in assistant. Two versions that share settings and
services: **islands** (default: workspaces and hub left, dynamic island centre, status right) and **Current** (liquid drops
that hang from the screen edges). `Mod+Shift+S` switches.

## Install

There is no installer. The paths below assume the repo is at `~/modex`; the niri files contain `/home/mo/modex`, adjust
them for another user.

1. Packages (Arch): `quickshell niri uv python`. Optional, per feature: `networkmanager bluez-utils wl-clipboard
   pipewire playerctl brightnessctl wtype ydotool matugen poppler librsvg ollama` (`ollama-vulkan` for the iGPU).
2. Assistant: `uv sync --project ~/modex/ai`. Put `GEMINI_API_KEY=...` in `~/.config/modex/ai.env` (chmod 600) for the
   online models.
3. Links: `~/.config/quickshell/modex -> ~/modex/quickshell`, `~/.config/modex/themes -> ~/modex/themes`,
   `~/.config/niri/modex -> ~/modex/config/niri`, `~/.config/niri/theme.kdl -> ~/.local/state/modex/niri.kdl`
   (create it with `~/modex/scripts/modex-theme apply glass`).
4. niri: `config.kdl` includes `theme.kdl` and `modex/modex-shell.kdl` (startup and keys). `config/niri/config.kdl` is
   the author's complete config and also binds the volume, media and brightness keys.
5. Local model (answers simple questions offline):

       systemctl --user link ~/modex/config/systemd/modex-ollama.service
       systemctl --user enable --now modex-ollama
       OLLAMA_HOST=127.0.0.1:11435 ollama pull gemma4:e4b

6. Pointer and keyboard control by the assistant needs ydotool: `systemctl --user enable --now ydotool`. If it cannot
   open `/dev/uinput`, run `~/modex/scripts/modex-ctl fix-ydotool` as your normal user (not with
   sudo). It asks for the password once, to install a narrow udev rule that stays after reboots.
7. Check with `~/modex/scripts/modex-ctl doctor` (read only). It also looks for `~/.config/niri/modex-shell.kdl` and
   `~/.local/bin/modex-ctl`; the layout above does not need them, so those two warnings are harmless.

## Keys (`config/niri/modex-shell.kdl`)

| Key | Action |
|---|---|
| Mod+Space | assistant (one field for search and questions) |
| Mod+D | launcher |
| Mod+Ctrl+Space | ask by voice: press, speak, press again (Esc cancels) |
| Mod+A | ask about the selected text |
| Mod+S, Mod+Alt+Comma | settings |
| Mod+Shift+C | calendar (islands: also opens by resting on the clock in the centre island) |
| Mod+Alt+M | media |
| Mod+Shift+T | next theme |
| Mod+Shift+S | switch between islands and Current |
| Mod+Backspace | close any overlay |
| Mod+Alt+V, Mod+Ctrl+N, Mod+Alt+P, Mod+Alt+T | clipboard, notes, power, themes (**Current only**) |

A screen region is asked about with the Screen button in the assistant or `modex-ctl ask-screen`.

## modex-ctl (`scripts/modex-ctl`)

    shell <islands|current|toggle|which>   start   restart   state   doctor   fix-ydotool
    theme <id|cycle>   preset <id|cycle>   bar|layout <style|cycle>        (preset and bar: islands)
    mode <clean|liquid>   rest <hidden|minimal|line>                      (Current)
    assistant [prompt]   spotlight   launcher   voice   ask-selection   ask-screen
    settings   calendar   media   hub   focus   dismiss
    clipboard   notes   power   themes                                    (Current)
    brightness <up|down|0-100>   osd <kind> [0..1]   custom <title> [subtitle] [icon] [ms]

## What it does

- Hovering the centre island (islands) or the resting time (Current) shows what is going on as separate drops. Resting on
  the islands clock (or its drop) opens the calendar; a click keeps it.
- Thin lights along the screen edges for volume, brightness, battery, timers and the assistant.
- Quiet offers for a copied link, a new screenshot, low battery, an event soon or a finished download. Local rules only.
- Assistant: local model first, then Gemini; memory as Markdown notes, file search, routines. It shows its steps, can be
  stopped, and asks before risky actions.

Each of these can be switched off in the settings.

## Settings, logs, rollback

`modex-ctl settings` or the gear. Stored in `~/.config/modex/shell.json` (unknown keys are kept). Invalid `shell.json` or
`theme.json` is ignored. Logs: `qs -c modex log` (Current: `qs -p ~/modex/quickshell-current log`). Rollback:
`git reset --keep <commit>`, then `modex-ctl restart`; your files in `~/.config/modex` are untouched.

For development see [AGENTS.md](AGENTS.md) and [docs/contract.md](docs/contract.md).
