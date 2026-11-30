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
- ~/.local/state/modex/niri.kdl    layout/window-rule and, for blur themes only, ONE layer-rule for ^modex-(bar|island|panel)
  containing only `background-effect { xray false; }` (never `blur true`: the shell asks for blur per visible shape via
  BackgroundEffect.blurRegion, xray false lets that blur windows behind too), validated with `niri validate` BEFORE it replaces the old file
- ~/.local/state/modex/alacritty.toml (already imported by the user's alacritty.toml), rofi.rasi (colours only),
  gtk.css (colour @defines only; user's own gtk.css must be kept, only an @import added once, between markers)
- gsettings color-scheme, and gtk-theme adw-gtk3 / adw-gtk3-dark only if installed
wallpaper theme: run matugen if installed on ~/.config/modex/wallpaper (file or symlink), else use fallback palette.
An unknown id or any failed step leaves the previous state intact and exits non-zero.

## Settings: ~/.config/modex/shell.json
{ "theme", "barStyle": islands (default)|tabs|frame|strip|hairline,
  "topGap": 0..24 (px, default 10), "islandWidth": 100..260, "islandScale": 0.8..1.3, "spring": 0.5..2, "notifSeconds": 2..20,
  "osd": bool (master), "events": {volume,brightness,mic,power,network,bluetooth,workspace,theme,focus,notifications: bool}, "accent": ""|"#RRGGBB", "scale": 0.85..1.3,
  "radius": -1(theme)|0..28, "animation": 0(off)..2, "clock24": bool, "showSeconds": bool,
  "left":[ids], "right":[ids], "hub":[ids], "barOpacity": 0.3..1, "wallpaper": path|"" , "ai": {"perMinute":10,"perDay":200} }
Missing/invalid keys fall back to defaults; unknown keys are preserved on save. Old or missing barStyle values (capsules etc.) map to islands.

## AI: ai/modex_ai.py <prompt>, newline-delimited JSON on stdout
route{model,tier} tool{icon,label} confirm{command,reason} response{text} error{text} quota{minuteLeft,dayLeft,resetSec}
`--quota` prints one quota event without spending anything. Models ONLY gemini-3.5-flash-lite and gemini-4-hydrogen.
Every API call (tool hops included) counts; state in ~/.local/state/modex/ai-quota.json under flock; refuse BEFORE the call.

## IPC (qs -c modex ipc call modex ...)
setTheme(id) cycleTheme setBarStyle(id) cycleBarStyle toggleCalendar toggleLauncher toggleAssistant(prompt)
toggleHub toggleMedia toggleSettings dismiss showCustom(title,subtitle,icon,ms) showOsd(kind,value 0..1) islandState()
-> "state|output|kbd" (state of the focused output's island, kbd 1 while any surface holds exclusive keyboard).
Toggles really toggle. Every one returns a string.
Keep aliases setLayout, cycleLayout, openAssistant, toggleSpotlight, toggleFocus.

## Bar and island (shell)
Namespaces: modex-bar (bar groups, frame edges), modex-island (centre island), modex-panel (hover and settings panels),
modex-catcher, modex-wallpaper. One surface (modex-bar) reserves space: islands = 8 px top margin + 34 + topGap, tabs/strip/
hairline = bar height + topGap, frame = bar height; windows start below it. The island window never reserves space and an
expanded island overlays windows. All islands and panels use components/GlassSurface (GPU shader shaders/glass.frag,
compiled with qsb, both .frag and .qsb committed): translucent tint, gradient rim, inner highlight, soft shadow inside the
window margin, pointer specular by binding, blur region and input mask limited to the visible shape; solid themes use the
same component with the effects turned down.
core/Island.qml decides the island state per output. Priority: launcher/ai/settings (user) > confirm > drop >
notification/answer > osd > media (hover) > hub (hover) > activity > idle. Events only show on the focused output (or the
output the user opened something on); a notification during ai/launcher shows as a one-line badge. Hover pauses transient
timers. Hub opens instantly on hover, closes 250 ms after leaving. Dropping files: Hold (shelf), Copy path, Ask AI (name and
path only are put into the prompt, never contents).

## Keyboard rule
No surface may hold exclusive keyboard focus unless the island is the assistant or launcher, or the user clicked a Field.
The grab is bound to the surface and island state it was taken in (Ui.grab/Island.ownerKey): when that changes it is gone,
so it never follows the pointer. Esc, outside click, the shortcut again and `modex-ctl dismiss` all release it. Bare Escape is never bound in niri.

## Liquid glass (material liquid)
shaders/glass.frag samples a backdrop texture (components/Backdrop.qml): lens refraction in the outer ~14 px along the SDF normal with
chromatic dispersion, fresnel rim, pointer-following rim specular, gel response (brightness and a 1.4 px swell, shader only, so the input
mask stays exact), content-lit coloured shadow and a per-pixel tint floor that keeps text at >= 4.5:1 against the sampled backdrop (the
tint is raised only as needed; the text colour itself never flips per surface). shell.json: refraction off|wallpaper|windows (default
wallpaper), refractStrength, dispersion, glassTint, blurLook (0..1). `windows` takes ONE ScreencopyView capture when an island expands,
keeps it in memory while expanded, drops it afterwards and falls back to the wallpaper texture if the capture fails. Compositor blur stays.

## Spotlight
Mod+Space and Mod+D (toggleLauncher, toggleSpotlight, toggleAssistant, openAssistant) open one field (userState "launcher"). Enter opens a clear
match (prefix or exact, at most three words) or the calculator, otherwise asks; Tab or Ctrl+Enter always ask; a leading ? always asks.
After asking the same island shows the answer view (follow-up field, session history in memory, new chat = --new, cancel).
shell.json spotlightMerge=false keeps launcher and assistant separate.

## AI widgets (type "widget", see ai/PROTOCOL.md)
services/AiService validates every field (types, clamped lengths and counts, unknown kinds ignored, text always PlainText, no URL is loaded).
components/widgets/: weather (animated sky shader), timer (ring, live countdown from the end date, shown in the resting island too), math,
system (rings), card (+ generic). hubWidget in shell.json stores only the pinned kind. Weather is never requested automatically.

## Status styles and modules
statusStyle icons|rings|bars|minimal (presets Rings Minimal, Bars Minimal; also in the dock). Modules cpu, ram, disk, temp were added to the
default right island.

## Control center
Expand handle (two columns on outputs >= 1100 px, ccExpanded), edit mode (drag, resize small/wide, add, remove, reset; ccTiles, null = defaults),
Bluetooth discovery only while its page is open (Quickshell.Bluetooth), Wi-Fi forget and details, Display refresh-rate picker and draggable
monitor miniature with a 10 s keep/revert for scale, mode and position, Focus modes off|dnd|work|sleep (work: allowed apps, sleep: dark theme
and mute only if enabled, optional auto end). Always Fused is hidden (not good enough): layout "fused" is still read from old configs.

## Test-only IPC (MODEX_TEST=1; the assistant is faked, nothing is spawned)
testWidget(kind) testEvent(json) testClearWidgets spotFill(text) spotEnter spotMode backdropState ccEdit ccTiles ccAction focusState.
