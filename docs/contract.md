# modex contract

The interfaces both shells, the scripts and the backend rely on. How each part works is in [agents/](agents/).

## Themes

`themes/<id>.json`, ids: glass, glass-light, obsidian, midnight, paper, sand, wallpaper (fallback palette), slate,
retro-blue, retro-platinum. Keys: `id name light`, colours `surface surfaceAlt text muted chip chipHover rim accent good
warn bad` (`#RRGGBB` or `#AARRGGBB`, Qt order), `radius gap blur shadow windowOpacity`, `wall[3]` (gradient without a
wallpaper file), `terminal{bg,fg,cursor,ansi[16]}`. Text and status colours keep 4.5:1 contrast.

`scripts/modex-theme list|current|apply <id>|refresh` writes atomically into `~/.local/state/modex/`: `theme.json` (all
the shells read), `niri.kdl` (checked with `niri validate`; blur layer rule with `xray false` for blur themes; the shells
request blur per shape), `alacritty.toml`, `rofi.rasi`, `gtk.css`. A failed step leaves the previous state.

## Settings: `~/.config/modex/shell.json`

Written atomically; invalid values fall back to defaults; unknown keys are kept.

- Shared: `theme material shape density accent scale wallpaper shell` ("islands"|"current"), `splitOn` (bool),
  `splitKinds` (music timer focus ai charging files), `gauges` (volume brightness battery timer ai), `suggest` (link
  screenshot battery calendar download). A list holds the enabled kinds (islands default `gauges` to none).
  `version` 3: `clock` defaults to `center`, `stats` to `left`.
- Islands: `layout` (islands, island-only, connected, notch, frame, strip, hairline, dock; old `barStyle` is read), `topGap
  islandWidth islandScale spring radius borderWidth animation clock24 showSeconds left center right hub barOpacity osd
  events spotlightMerge mediaHover statusStyle clockDate centerRest ...`; the full list with ranges is `core/Settings.qml`.
- Current: `current{}`, see `quickshell-current/core/Cfg.qml`.
- `ai{}` (read by the backend): `city perMinute perDay vault history index autonomy webSearch routinesPerDay
  local{enabled,model,url,voice}`, see `ai/PROTOCOL.md`.

## AI

`ai/modex_ai.py` speaks newline-delimited JSON on stdout: [../ai/PROTOCOL.md](../ai/PROTOCOL.md). Online models only
`gemini-3.5-flash-lite` and `gemini-4-hydrogen`, every call counted before it is sent. `shared/AiService.qml` validates
every field; text is plain, nothing is loaded from a URL, links and files open only on a click.

## IPC (`qs -c modex ipc call modex ...`)

Both shells expose the same 34 production functions on `IpcHandler { target: "modex" }`; every call returns a string
(`islandState` is `"state|output|kbd"`):

- Both shells: `setTheme cycleTheme setMaterial toggleCalendar toggleHub toggleMedia toggleClipboard togglePower
  toggleThemes toggleControlCenter toggleSettings toggleLauncher toggleSpotlight toggleAssistant openAssistant
  toggleVoice askSelection askScreen dismiss showCustom showOsd islandState layoutState layoutCheck`.
- Islands only (Current answers `"barStyle=current"` or `"not in Current"`): `setBarStyle cycleBarStyle setLayout
  cycleLayout setPreset cyclePreset toggleFocus`.
- Current only (Islands answers `"not in Islands"`): `setMode setRest toggleNotes`.

Test calls (`MODEX_TEST=1`) are in `ModexIpc.qml` and `Ipc.qml`.

## Windows

Namespaces. Islands: `modex-bar` (reserves space), `modex-island`, `modex-gauge` (no input), `modex-dock`,
`modex-catcher`, `modex-wallpaper`. Current: `modex-line`, `modex-panel`, `modex-status`, `modex-reserve`,
`modex-catcher`, `modex-wallpaper`.

## Keyboard

Exclusive focus only for the assistant, the launcher or a clicked text field; it is bound to the surface it was taken in.
Esc, an outside click, the shortcut again and `modex-ctl dismiss` release it. Bare Escape is never bound in niri.
