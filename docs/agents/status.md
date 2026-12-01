# Status on 2026-12-01 13:40 (snapshot: verify before relying on it)

Last commit in both trees: `65c8a9c`. It has the islands shell with the clean AI view, the thread animation and
liquid edge joins.

## Added in `rework` (stage 5, not live)

Hover split in both shells, edge lights, local suggestions, step list with Stop and memory Undo, assistant settings in
both shells. Checked with tests and nested niri pictures. Not tried: real hover and clicks (including pointer movement
between drops), niri blur and input masks on the real desktop, the suggestion watcher against the real clipboard,
folders and battery, the settings listings and routine switches from a real shell, several screens.

## Added later in `rework` (stage 2 of the plan, not live)

Memory vault, file search, web grounding with sources, routines and the autonomy list with the taint rule are wired
and tested (see [ai.md](ai.md), `ai/PROTOCOL.md`). Not tried live: routine timers on the real systemd, tool
confirmations clicked in a real shell (focus for clicks and typing afterwards), grounding after a function call.
No settings page yet. The sections below are older.

Voice input, ask-about-selection and ask-about-screen-region are built in `rework`, tested with fakes and in nested
niri. Not tried: the real microphone (`pw-record --raw -` output and the silence thresholds), the keys on the live
desktop, saving or cancelling in niri's screenshot UI by keyboard (only the clipboard path was exercised), German
speech with the local model, and selection or picture questions against the online API. A pick cancelled with Esc ends
only after 60 s (niri reports nothing); an image copied in that time is taken as the pick.

## Current redesign (stage 4, in `rework`)

Shared services, the drop shape, the rest setting and the shared look are built; checked with tests and nested niri
pictures only. Not tried: niri blur and the negative struts on the real desktop, hover and click on the resting content,
dragging files, several screens, window-filled workspaces in the workspaces and apps panels, frame rate. Opening a panel
by hovering a bare edge is not wired (keys, IPC and the resting content open them), and `openDrop` has no caller.

## `~/modex` (main), uncommitted, some of it already running

- Hub cards `events` and `clipboard` (`EventsView`, `ClipboardView`, `services/Clipboard.qml`, which polls
  `wl-paste`), media progress and AI status text on the resting island, a `frame` layout with `FrameEdges`.
- AI: `comm_tools.py` wired in with tests. `memory_store.py` and `cron_jobs.py` exist but no tool calls them
  (`cron_jobs` is only imported). The `modex_ai.py` usage text lists `--voice` and `--cron-run`, which `main`
  does not handle. `PROTOCOL.md` does not describe the new tools.
- `quickshell-current/`, shell switching in `modex-ctl`, new binds, theme tool changes.
- Files were last changed at 13:35; the work looks interrupted. Origin of each change was not established.

## `~/modex-next` (rework), uncommitted, last Claude agent work

Both agents stopped on a usage limit at about 12:30 and nothing shows they were resumed there.

- Its own `quickshell-current/`, `modex-ctl`, `modex-theme` changes.

The two trees have diverged in the same files (`Island.qml`, `Settings.qml`, `IdleContent.qml`, `modex-ctl`,
`quickshell-current/` and more). Compare before copying anything either way.

## Asked for, not confirmed done

- Raised as an idea: a version in the manner of caelestia-shell.

## Documentation drift

- `docs/contract.md`: written for the rework phase. Its "work only in ~/modex-next, no commits" preamble is a
  task instruction of that time; it uses `barStyle` (the key is now `layout`), lists 7 of the 10 themes and old
  status modules, and describes only the islands shell.
- `README.md`: no mention of Current, clipboard or notes binds; the link list differs from this machine
  (see [system.md](system.md)).
- `ai/PROTOCOL.md` examples use `/home/mo/modex` paths and omit the newest tools and files.
