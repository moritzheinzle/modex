# Islands shell (`quickshell/`)

Entry `shell.qml`: per screen a `Wallpaper`, `BarWindow`, `FrameEdges`, `IslandWindow`, `DockWindow` and a
click-catcher. Nothing is built until `Settings.loaded`. Start: `qs -c modex`. Logs: `qs -c modex log`.

## Layout

| Folder | Content |
|---|---|
| `core/` | singletons: `Settings`, `Theme`, `Ui`, `Island` |
| `services/` | singletons for niri, media, notifications, system, connectivity, AI, shelf, focus, clock, clipboard |
| `island/` | the island window and one `*Content.qml` per state; `views/` are the right-side status views |
| `panels/` | hub cards and settings pieces |
| `bar/`, `dock/` | space-reserving bar, frame edges, dock |
| `components/` | shared controls, `GlassSurface`, `kit/` (settings UI), `widgets/` (AI widgets), `icons/` |
| `light/` | shared animated rim light |
| `shaders/` | `.frag` sources and committed `.qsb` |

A new singleton or type needs a line in the folder's `qmldir` where one exists.

## Who decides what

- **`core/Island.qml`** is the state machine: `stateFor(screen)` picks each centre island's content. Priority:
  launcher/AI/settings > confirm > drop > finished timer > calendar > notification > answer > OSD > split > media > offer > activity > idle.
  `layoutFor()` is pure geometry: the centre is always exactly centred and side islands never move it.
- **`core/Ui.qml`** holds transient UI: which side panel is open, hover intent (60 ms from rest, 120 ms while
  moving down, 250 ms close), pins, drags and the keyboard grab (tied to the surface it was taken in).
- **`core/Settings.qml`** is the only reader and writer of `shell.json`. Every key is validated in `normalize()`,
  unknown keys are kept. Shared themes, layouts, presets, materials, shapes, densities, gauge/split/suggest ids and
  labels come from `shared/ids.js` (generated from `shared/ids.json`); module lists are in `Settings.qml`.
- **`core/Theme.qml`** reads the resolved `theme.json` and applies material, scale and accent overrides. Sizes go
  through `Theme.sp()`.
- **`shared/AiService.qml`** is the only owner of the AI process; `sanitize()` validates every widget.
- **`shared/AiInput.qml`** owns voice, selection and screen-region input and the
  `capture.py` processes. It emits `show`/`gone`; the shell calls `closed()` when the assistant is left, which discards
  everything. These always use the `ai` island state, also with `spotlightMerge` on. `components/AskCard.qml` draws the
  wave, the chips and the thumbnail; a recording without a visible card is cancelled. Size surfaces from `AskCard.tall`,
  never from a positioner's `implicitHeight` (it is 0 while hidden and froze the Current shell in a polish loop).
- **`ModexIpc.qml`** is the IPC surface, including `test*` calls that work only with `MODEX_TEST=1`.

## Shared services

`shared/` holds `AiService`, `AiInput`, `Clock`, `Suggest` and `AiSettings` for both shells. Each shell links it as `<shell>/shared`
(a symlink, loaded fine through `qs -c modex`), lists the singletons in `services/qmldir` as `../shared/X.qml`, and
answers what they need in `host/Host.qml`. Shared files import only `../host`; a new `Host.` member must be added to
both shells (`tests/test_shared.py`).

## Clock, stats, resting island

- Defaults: left `workspaces`, `stats`, `ai`; centre `clock` ("16:48 · Tue 1 Dec"). `title` is opt-in.
- Centre state `calendar` (`views/ClockView.qml`: calendar, events, to-dos, timers, known weather; `Island.openCalendar`).
  One rule, resting on the clock opens it: the resting island (only its clock while there are activities and no split),
  or the split's clock drop after 450 ms. A click on the resting island or the drop pins it, as do IPC `toggleCalendar`
  and `Host.openCalendar`. It closes 250 ms after leaving; after Esc it waits until the pointer has left.
- A clock the user places left still opens its panel there (`IslandWindow.leftHot`); stats open `views/StatsView.qml`,
  anything else the hub.
- `Sys` reads CPU, memory and temperature slowly for the bar; `scripts/modex-stats` (reads /proc only) runs just while
  the stats panel is open.
- Resting centre: activities, else `core/Glance.qml` beside the clock, both centred as one group (event within the hour,
  weather under 90 min old, to-do with `due` today, notifications, a timed-out screenshot/download offer; `centerRest`:
  `glance` or `line`, shown as "Clock only").
- `Settings.migrate` moves old layouts once per `shell.json` version (2: clock and stats left; 3: clock back to the
  centre, title off the left island); unknown keys are kept.

## One visual per change

Volume, brightness, mic and workspace show in the centre OSD (not while a right panel already shows the slider).
`Island.dropKinds` (network, bluetooth, power, theme, focus) flow out of the right island (`island/NoticeDrop.qml`);
without side islands they use the centre. Edge lights are off by default and only show what the island does not.

## Shared visuals

`shared/ui/` (both shells, no shell imports): `Bar.qml` is the only bar/slider/meter style, `RoundImage.qml` for
rounded pictures (`clip` cannot), `AiGlow.qml` + `aiglow.frag` around the assistant (leave `margin` room in the window).

## Hover split, edge lights, offers

- Hovering the centre (60 ms, back 250 ms after leaving, click pins) splits it into drops, one per activity:
  `Island.splitOrder`/`splitLayout` (clock drop exactly centred, at most 5 drops, overflow in further rows),
  `IslandWindow` (spring `sep`, mask, blur), `SplitContent`, `SplitShape` with
  `shaders/group.frag`. There is no split without an activity. Keep the shader blend
  tiny while drops overlap (a large one swells past the blur region and shows as a plate); freeze a frame with IPC
  `testSep 0.5` (-1 releases). While `splitOn` is true the hover-on-art media peek is off. Test: IPC `splitTest kinds open`.
- `island/EdgeGauges.qml`: optional edge lights, fed by `Island.gauged`, empty input mask, namespace `modex-gauge`.
- `shared/Suggest.qml` runs `scripts/modex-suggest watch` (local rules, no model) and shows one offer while
  `Host.suggestFree`. Test: IPC `testSuggest <json>`.
- Shared top-level `shell.json` keys for both shells: `splitOn`, `splitKinds`, `gauges`, `suggest` (lists of enabled
  kinds). `ai` is written only through `shared/AiSettings.qml` and `Host.setAi`, keeping unknown keys. Test: `testAiSet`.

## Windows

Namespaces: `modex-bar` (reserves the space), `modex-island` (all three islands in one overlay window),
`modex-dock`, `modex-catcher`, `modex-wallpaper`. The island window never reserves space. Its buffer grows before
a morph and shrinks after it; the input mask and blur region cover only the visible shapes. niri layer rules
generated by `modex-theme` match these names.

## Rules
- Test input without microphone or capture (`MODEX_TEST=1`): IPC `toggleVoice`, `askSelection`, `askScreen`
  (`MODEX_TEST_IMAGE=<png>` for the thumbnail), `testInput`, `testChip <id>`, `testAsk <question>`.

- New transient UI is an island state, not a new window.
- Keep the gap between the screen top and the windows (`Island.topReserve`).
- Panels use `GlassSurface`; solid themes use it with effects turned down.
- `refraction: "windows"` is disabled because live capture crashed the shell; do not re-enable it casually.
- The `fused` layout is read from old configs but hidden.

## Adding a state, module or setting

- State: `Island.stateFor` (and `exclusive` if it takes the keyboard), a `Slot` and `slotFor` entry in
  `IslandWindow.qml`, the content file, and a way to test it through IPC.
- Setting: `defaults` and `normalize()` in `Settings.qml`, then the control in `SettingsContent.qml`.
- Module or hub card: `allModules`/`allHub` and their names in `Settings.qml`, then `ModuleItem.qml` or
  `HubContent.qml`.
- Shared theme, preset, layout, material, shape, density, gauge, split and suggest ids live in `shared/ids.json` and
  `shared/ids.js`: see [system.md](system.md).

Icons: edit `components/icons/gen_icons.py`, run it (needs `rsvg-convert`) to regenerate `IconData.js`, never
edit the generated data by hand. `tests/test_icons.py` checks coverage and centring.
