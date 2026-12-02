# Current shell (`quickshell-current/`)

The second version: liquid drops that hang from the screen edges, instead of islands. Only one of the two shells runs
at a time; `Mod+Shift+S` or `modex-ctl shell toggle` switches, falling back to islands if it does not start in 5 s.
Start: `qs -p ~/modex/quickshell-current`.

## Layout

| Folder | Content |
|---|---|
| `core/` | `Cfg` (settings), `Pal` (colours), `Cur` (open/close logic), `Bus` (events) |
| `line/` | `Field.qml` (per screen: springs, shader uniforms, slots), `line.frag`, windows: `Strip`, `Surface`, `RestBar`, `Reserve`, `Catcher`, `Wallpaper` |
| `panels/` | panel contents, mapped by kind in `Cfg.panelFiles` |
| `services/`, `shared/`, `host/` | own services, the shared ones and their adapter |
| `ui/` | small controls; `ui/icons` links to the islands icon set |

## How it works

`Field` computes everything and `line.frag` draws it as one signed-distance shape; windows only read from Field.
Four slots per screen: edge (hover), user, notification, drop. Panel surfaces are created while something is open.
Shader inputs are uniforms, so change `Field.qml`, `LineFx.qml` and `line.frag` together and rebuild the `.qsb`.

`current.rest` in `shell.json` decides what shows at rest: `minimal` (default; `RestBar`: pips, time, status as bare
text and icons), `hidden`, or `line` (a thin line at the top; waves and the pointer droplet exist only
here). Without the line the edge slab sits 1 px outside the screen. `Reserve` keeps only what that content needs; for
`hidden`, `modex-theme` writes negative niri struts so windows use the whole screen.

The look (`theme`, `material`, `shape`, `density`, `accent`, `scale`) is the shared top-level one of `shell.json`, so
switching shells keeps it; everything else lives in `current{}`. Shared id lists (`themes`, `materials`, `shapes`,
`densities`, `gauges`, `splitKinds`, `suggestKinds` and labels) come from `../shared/ids.js` (generated from
`shared/ids.json`). Colours come from `theme.json`. `shape` sets the corner and join radius, `scale` scales panel sizes
and content.

Window namespaces: `modex-line`, `modex-panel` (blur layer rule), `modex-status`, `modex-reserve`, `modex-catcher`,
`modex-wallpaper`.

IPC is in `Ipc.qml` (`target: "modex"`): both shells declare the same 34 production functions (including `setMaterial`,
`toggleClipboard`, `togglePower`, `toggleThemes`, `toggleNotes`, `setMode` (`clean|liquid`) and `setRest`), answering
`"not in Current"` or `"barStyle=current"` where Current has no equivalent (`setPreset`, `cyclePreset`, `toggleFocus`,
bar/layout calls), plus test calls (`MODEX_TEST=1`, among them `testWidget`, `testQuiet` to keep notifications out of
pictures and `pose` to open any panel).

## Hover split, edge lights, offers

Hovering the resting time (`rest: minimal` only; click on it still opens the time panel) hangs up to four activity drops
from the top (`line/SplitDrops.qml`, own field for `line.frag`; beyond three activities a "+N" drop). Gauges are
`g0..g4` in `line.frag` (`g4`: the assistant's travelling light), switched by `gauges`; the timer light no longer needs
the line. One visual per change: no volume or brightness light while the sound panel is open, no timer light while
split, no assistant light while the assistant (with its `AiGlow`) is open. Offers use the drop slot (`panels/Suggest.qml`). Assistant settings are `ui/AiPrefs.qml`. See
[islands.md](islands.md) for the shared keys, test IPC and the shared visuals (`shared/ui/`).

## Design rules (user's words)

Sleek and clean, no border, frame line, rim, outline or inner glow at rest; no visible frame around the screen. A drop
hangs like water: concave tangent join at the edge, near-vertical sides, continuous convex lower end, never angled
flanks. The coloured rim belongs only to the open assistant. No boxes inside panels (fills only on controls), text
sizes 12, 14, 16, 24, 40, generous spacing.

## Voice, selection, screen region

`core/Cur.qml` opens and closes the `ai` panel for the shared `AiInput` and `ui/AskCard.qml` draws the wave, chips and
thumbnail inside `panels/Ai.qml`. While recording the panel's depth follows the loudness. Size it from `AskCard.tall`
only (see [islands.md](islands.md)). Test IPC as in the islands shell.

## Shared services

`AiService`, `AiInput` and `Clock` exist once, in `shared/` (see [islands.md](islands.md)). The other services in
`quickshell/services` and `quickshell-current/services` differ in behaviour and stay separate.
