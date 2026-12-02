# Status on 2026-12-01 (snapshot: verify before relying on it)

## Trees

- `~/modex` (live, branch `live-snapshot`): at `762caa6`, clean. It has the Current redesign, memory, search, web,
  routines, autonomy, voice/selection/screen input, hover split, edge lights, suggestions, assistant view/settings and
  these docs.
- `~/modex-next` (branch `rework`): Phase 1 cleanup on top of `762caa6` — dead file removal, `modex-ctl doctor`/`usage`
  fixes, `shared/ids.{json,js}` single source of truth, and 34-function IPC alignment across both shells. Not live, not
  pushed.

## Done

Both shells with shared services; local model; memory vault, file search, web sources, routines, autonomy with the taint
rule; voice, selected text and screen region; hover split; edge lights; local suggestions; step list, Stop, memory Undo;
assistant settings. Checked with the Python tests and pictures from nested niri (`MODEX_TEST=1`, faked assistant).

## Not tried on the real desktop

- Split drops: real hover and clicks, pointer movement between drops (possible flicker), music controls on hover.
- niri blur, input masks, negative struts, several screens, frame rate.
- Suggestions against the real clipboard, folders and battery; running an offer's action.
- Assistant settings: real listings, Forget, Undo and routine switches from a shell; the lower part of both settings
  pages was not looked at.
- Routine timers on real systemd; tool confirmations clicked in a shell; grounding after a function call.
- Voice: real microphone and silence thresholds, German speech locally; selection and picture questions online;
  keyboard use of niri's screenshot UI (a pick cancelled with Esc ends only after 60 s).
- Current: hover and click on resting content, dragging files, filled workspaces in its panels.

## Known gaps

- `toggleNotes` (`Mod+Ctrl+N` / `modex-ctl notes`), `setMode` and `setRest` are Current-only (they answer `"not in Islands"`
  on the islands shell); `toggleClipboard`, `togglePower`, `toggleThemes` and `setMaterial` work on both shells.
- Current: at most clock plus three split drops ("+N"), no focus drop, split only with rest "minimal"; opening a panel by
  hovering a bare edge is not wired; `openDrop` has no caller.

## Idea, not asked to build

A version in the manner of caelestia-shell.
