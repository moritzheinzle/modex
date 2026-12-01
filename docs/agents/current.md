# Current shell (`quickshell-current/`)

The second version: a liquid shape on the screen edge instead of islands. Only one of the two shells runs at a
time; `Mod+Shift+S` or `modex-ctl shell toggle` switches, falling back to islands if it does not start in 5 s.
Start: `qs -p ~/modex/quickshell-current`. Untracked in git in this tree as of 2026-12-01.

## Layout

| Folder | Content |
|---|---|
| `core/` | `Cfg` (settings), `Pal` (colours), `Cur` (open/close logic), `Bus` (events) |
| `line/` | `Field.qml` (per screen: springs, shader uniforms, slots), `line.frag`, windows: `Strip`, `Surface`, `Reserve`, `Catcher`, `StatusBar`, `Wallpaper` |
| `panels/` | panel contents, mapped by kind in `Cfg.panelFiles` |
| `services/` | its **own** copies of the services |
| `ui/` | small controls and its own icon component |

## How it works

`Field` computes everything and `line.frag` draws it as one signed-distance shape; windows only read from Field.
Four slots per screen: edge (hover), user, notification, drop. Edge strips exist at rest; panel surfaces are
created while something is open. Shader inputs are uniforms, so change `Field.qml` and `line.frag` together.

Settings live in the `current` object of `shell.json`, while `theme` and `wallpaper` are the shared top-level
keys. Colours come from `theme.json` (`colors: theme`), a dark variant, or matugen on the wallpaper.
Window namespaces: `modex-line`, `modex-panel`, `modex-status`, `modex-reserve`, `modex-catcher`,
`modex-wallpaper`.

IPC is in `Ipc.qml`: the islands' function names, answering "not in Current" where there is no equivalent,
plus `setMode` (clean|liquid), `setStatusStyle` (notches|bezel|hidden) and test calls (`MODEX_TEST=1`).

## Voice, selection, screen region

`services/AiInput.qml` is a copy of the islands file (keep them identical); `core/Cur.qml` opens and closes the `ai`
panel for it and `ui/AskCard.qml` draws the wave, chips and thumbnail inside `panels/Ai.qml`. While recording the
panel's depth follows the loudness. Size it from `AskCard.tall` only (see [islands.md](islands.md)). Test IPC as in the
islands shell.

## Services are duplicated

`quickshell/services` and `quickshell-current/services` are separate files that have drifted apart (including
`AiService`). A fix or protocol change usually has to be made in both. The user chose shared settings, AI and
services for the two versions, so merging them is the intended direction, not yet done.

## Design direction (user's words, 2026-12-01)

More fluid; liquid water-drop shapes where panels meet the edge, no angled flanks; sleek, no border or frame
line; the same themes as the islands version; clean; not Apple-styled as a whole. Check
[status.md](status.md) for what of this is still open.
