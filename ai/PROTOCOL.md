# Modex AI Backend Protocol (`ai/modex_ai.py`)

This document defines the CLI interface and newline-delimited JSON (NDJSON) event stream emitted by `ai/modex_ai.py` for the Quickshell / Modex UI.

## Invocation

```bash
uv run --project ~/modex/ai ~/modex/ai/modex_ai.py <prompt>
uv run --project ~/modex/ai ~/modex/ai/modex_ai.py --new <prompt>
uv run --project ~/modex/ai ~/modex/ai/modex_ai.py --quota
uv run --project ~/modex/ai ~/modex/ai/modex_ai.py --timers
uv run --project ~/modex/ai ~/modex/ai/modex_ai.py --clear-session
uv run --project ~/modex/ai ~/modex/ai/modex_ai.py --warm
uv run ... modex_ai.py --memory | --routines | --index --status      # JSON listings, no quota
uv run ... modex_ai.py --index                                       # update the search index
uv run ... modex_ai.py --memory-forget <note> [mark]                 # remove Modex's own lines (one with mark)
uv run ... modex_ai.py --routine toggle|remove <id>
uv run ... modex_ai.py --cron-run <routine id>                       # one unattended run (systemd timer)
uv run ... modex_ai.py [--new] --voice <path>                        # a recording in the runtime folder
printf %s "$text" | uv run ... modex_ai.py [--new] --selection explain|translate|rewrite|summarize
printf %s "$text" | uv run ... modex_ai.py [--new] --selection ask <question>
uv run ... modex_ai.py [--new] --image <path> [question]             # a picked screen region
echo '{"approved":true}'                           | uv run ... modex_ai.py --continue <confirm id of kind "tool">
echo '{"exit_code":0,"stdout":"...","stderr":""}' | uv run ... modex_ai.py --continue <confirm id>
echo '{"declined":true}'                          | uv run ... modex_ai.py --continue <confirm id>
```

- `--timers` prints one `widget` event (`kind: "timer"`, `data: {"status":"list","timers":[...]}`) and costs no quota.
- `--continue <id>` finishes a turn that paused at a `confirm` (see "Confirm and continue"). Exit code 2 if the id is
  unknown, already used or expired, or the stdin JSON is invalid; the confirmation is then NOT consumed for bad stdin.
- Exit code: 0 normally (also after handled errors, which are `error` events), 1 after an unexpected internal error
  (one `error` event is still printed), 143 on SIGTERM (child processes are killed; timer notifiers survive on purpose).
- stdout is always one JSON object per line, nothing else. Diagnostics never go to stdout.

- `--new` (or prefixing the prompt with `/new`) ignores the 5-minute short-term conversation memory.
- `/fast <prompt>` forces `gemini-3.5-flash-lite`; `/deep <prompt>` forces `gemini-4-hydrogen`; both skip the local model.
  `/local <prompt>` forces the local model (an `error` event if it is off or does not answer).
- `--warm` loads the local model and prints nothing (exit 0 also when it is off or unreachable). The shells call it when
  the AI field opens, at most once a minute. The server frees the memory 15 minutes after the last request.
- `shell.json` `ai.local`: `{"enabled": true, "model": "gemma4:e4b", "url": "http://127.0.0.1:11435"}` (these are the
  defaults). Only `http://` to a loopback address is accepted, and no `*cloud` model. `MODEX_AI_LOCAL=0` turns it off.
- Environment: `MODEX_AI_STREAM=0` turns streaming off.
- `shell.json` `ai.city` sets the weather city used when none is named (`ai.perMinute`/`ai.perDay` can only lower the 10/min, 200/day caps).
- `shell.json` `ai` also: `vault` (memory folder inside `$HOME`, default `~/Documents/Modex`), `history` (daily notes,
  default `true`), `index` (extra folders to search, source and README files only, default `["~/modex"]`),
  `autonomy` (`"high"` default, anything else means `"ask"`), `webSearch` (`"google"` default, or `"duckduckgo"`),
  `routinesPerDay` (can only lower 8). `MODEX_VAULT` overrides the vault, `MODEX_NO_SYSTEMD=1` writes routine units
  without calling systemctl.
- Environment overrides: `MODEX_CONFIG_DIR` (`~/.config/modex`), `MODEX_STATE_DIR` (`~/.local/state/modex`), `GEMINI_API_KEY` (or `~/.config/modex/ai.env`).

## NDJSON Event Stream (stdout)

Every line on `stdout` is a single JSON object with a `"type"` field. Existing UI consumers that ignore unknown `"type"` values remain 100% backward-compatible (new in this version: `status`, `delta`, `confirm.id`/`ttlSec`, `route.lang`, widget kinds `files` and `list`, weather `assumed`).

| `type` | Fields | Description |
|---|---|---|
| `transcript` | `text: string` | `--voice` only: what was said. Show it as the question; the events of a normal turn follow. |
| `route` | `model: string`, `tier: "Fast" \| "Balanced" \| "Local"`, `lang: "de" \| "en"` | Emitted once, before any output. `model` is `"local-fastpath"`, the local model name (tier `"Local"`, no `quota` events), `"gemini-3.5-flash-lite"`, or `"gemini-4-hydrogen"`. `lang` is the detected language of the question (answers use it). |
| `remembered` | `note: string`, `mark: string`, `text: string` | Something new was saved to memory. Show "saved to memory" with Undo (`--memory-forget note mark`). |
| `status` | `text: string` | Short progress line while a slow tool runs ("Looking up weather"), in the user's language. Replace the previous status; not part of the answer. |
| `delta` | `text: string` | A chunk of streamed model text (only for model turns, only if the SDK streams). Append to a live bubble. See "Streaming". |
| `tool` | `icon: string`, `label: string` | Compact pill/badge for each executed tool action. |
| `widget` | `kind: string`, `data: object` | **Structured rich widget** for custom UI rendering (see schemas below). Multiple widgets may be emitted per turn. |
| `confirm` | `id: string`, `command: string`, `reason: string`, `ttlSec: int`, `kind: "command" \| "tool"` | The turn is paused (nothing was run). Ask the user; then run the command yourself if approved and call `--continue <id>`. Valid once, for `ttlSec` (600) seconds. |
| `response` | `text: string` | Final natural-language answer, always the COMPLETE text. When deltas were shown, replace the streamed bubble with it. |
| `error` | `text: string` | Friendly error message (secrets and API keys are always redacted). |
| `quota` | `minuteLeft: int`, `dayLeft: int`, `resetSec: int` | Updated rate-limit counters after every Gemini API call (or `--quota`). |

## Voice, selected text, screen region

**Files** (`--voice`, `--image`) are accepted only from `$XDG_RUNTIME_DIR/modex/`, as a regular file of this user (no
links) of a known type (`.wav .ogg .opus .mp3 .m4a` up to 10 MB; `.png .jpg .jpeg .webp` up to 30 MB). The backend
deletes the file right after reading it, so every later outcome (error, quota, no key, SIGTERM) leaves nothing.
Anything else is refused and left alone.

- `--voice`: the recording becomes text first: by the local model if it is loaded and the WAV is at most 28 s
  (`ai.local.voice: false` turns that off), otherwise by one counted `gemini-3.5-flash-lite` call without tools. Then
  `transcript`, and the text runs like a typed question (fast path, local model, Gemini). It counts as the user's own
  words; content it pulls in taints as usual. No speech: an `error`.
- `--selection`: the text comes on stdin (never argv), clipped to 8000 characters, is marked as untrusted between random
  markers and taints the turn. The four fixed tasks get no tools; up to 2000 characters they go to the local model when
  it is loaded (without tools). `ask` is an online turn with tools under the taint rule. Addresses in the text do not
  count as named by the user. These turns start a new conversation and are not written to the daily notes.
- `--image`: scaled to at most 1600x1600 JPEG (Pillow), online only, with tools under the taint rule. No question: "What
  is in this picture?".

### The shell's helper (`ai/capture.py`, NDJSON on stdout, standard library only)

| Command | Events and rules |
|---|---|
| `record` | `recording{maxSec}`, `level{v: 0..1, sec}` about 20/s, then `recorded{path, seconds, reason: stop|silence|limit|ended}` or `error`. `stop\n` on stdin finishes; 1.8 s of silence after speech and 60 s also do. Closing stdin or SIGTERM cancels. Audio stays in memory until finished; the WAV is written 0600. |
| `region` | opens `niri msg action screenshot --path <runtime file>`; `picking`, then `image{path}` (saved file, or a new clipboard image after Ctrl+C), `cancelled` after 60 s, or `error`. Same cancel rules. niri reports no Esc. |
| `selection` | `selection{text, clipped}` from `wl-paste --primary`, or `error` |
| `discard <path>` | deletes an unused `voice-*`/`shot-*` file |

Leftovers older than 10 minutes are removed at the next `record` or `region`.

## Listings

Each prints one line and exits.

- `--memory`: `{"type":"memory","history":bool,"vault":path,"count":n,"notes":[{note,kind,path,lines[]}]}`
- `--routines`: `{"type":"routines","jobs":[{id,name,schedule,prompt,enabled,created,last_run}],"suggestions":[{name,schedule,prompt}],"runsToday":n,"runsPerDay":n}`
- `--index --status`: `{"type":"index","roots":[{path,mode}],"files":n,"updated":ts,"complete":bool,"running":bool,"bytes":n}`
- `--index` prints `{"type":"index","ok":true,"running":bool,"files":n,"changed":n,"removed":n,"complete":bool}`
  (`running: true`, nothing else, when another run holds the lock).

- `--memory-forget` prints `{"type":"memory_forget","note","mark","ok",...}`; text the user wrote or edited stays.
- `--routine` prints `{"type":"routine","ok":bool,"error"?}`.

## Confirm and continue

`kind: "tool"` is an action of the assistant itself (asked after content from outside was read). `command` is a one-line
description starting with `#`; the UI must not run it. On a click it sends `{"approved":true}` to `--continue` and the
backend performs the stored action exactly once; anything else counts as declined. `kind: "command"` works as below.

State-changing shell commands (and any read of private files) do not run. The backend emits

```json
{"type":"confirm","id":"3f9c1a7e5b2d4c60","command":"sudo pacman -Syu","reason":"update","ttlSec":600}
```

and the process ends (exit 0, no `response`). The pause is saved in `$MODEX_STATE_DIR/ai-pending/<id>.json` (0600,
single use, 10 minute TTL) with the model's interaction id, every function call of that step and the results already
computed for the other calls. **The backend never runs the confirmed command.** The UI runs it (for example in a terminal
or via its own runner) and reports back:

```bash
echo '{"exit_code":0,"stdout":"...","stderr":"..."}' | modex_ai.py --continue 3f9c1a7e5b2d4c60   # it ran
echo '{"declined":true}'                              | modex_ai.py --continue 3f9c1a7e5b2d4c60   # user said no
```

stdin is limited to 64 KB, stdout/stderr are cut to 3000/1000 chars, API keys are redacted, and the model is told the
output is untrusted data. `--continue` makes one more model call (counted by the quota) and then emits the usual
`delta` / `status` / `tool` / `widget` / `response` / `quota` events; it may pause again with a new `confirm` id.
A quota refusal during `--continue` leaves the confirmation valid for a retry. If the server forgot the conversation
you get an `error` ("The earlier conversation expired. Please ask again.").

A turn that pauses, errors, hits the quota or hits the tool-step limit never becomes the saved 5 minute session (its
interaction would hold unanswered function calls), so the next question always starts from a clean state.

## Streaming

If the installed SDK can stream (`interactions.create(stream=True)`), model text arrives as `delta{text}` events while it
is generated; otherwise (or with `MODEX_AI_STREAM=0`) only the final `response` comes. Rules for the UI:

- `response.text` is always the full final answer. Prefer it over the concatenated deltas.
- A model step that ends in tool calls may stream a few words first ("Let me check"). A `tool`/`widget`/`status` event
  after deltas means those words were a preamble; keep appending or clear on the next `status`, but `response` wins.
- Streaming costs the same as a normal call: one counted API call per model step, counted before it is sent.

## Local model

Order: local fast path, then the local model (`ai/local_ai.py`), then Gemini. The local model answers short simple
messages itself, calls tools from a fixed harmless subset, or hands over with `ask_cloud(fast|deep)`.

- Nothing is emitted until the turn is certainly local: a tool call, a finished short answer, or 60 characters of text
  without a tool call (later tool calls are then ignored). Only then come `route` (tier `Local`), `delta`, `response`.
- Skipped for `/fast`, `/deep`, and requests routed to the big model (long, reasoning, screen control).
- With an API key the cloud takes over when the server is missing, the model is not loaded yet (a background `--warm`
  is started), nothing arrives within 6 s or the answer takes over 20 s. Without a key it waits up to 60 s.
- After a local tool call the turn never goes to the cloud (the action would repeat).
- Escalations without a usable online AI answer with a `response` or `error` that says it is unavailable.
- Both sides share `ai-history.json` (6 turns, clipped, 5 minutes). The cloud gets the turns it has not seen in front
  of the prompt; the local model gets all of them. `--new` and `--clear-session` delete it.

## Language

Fast-path commands and model answers follow the language of the question (German or English, `route.lang`). German
answers use decimal commas ("12,5 °C"). Widget data is language-neutral numbers (dots) with localized texts only in
`condition` and card labels.

---

## Widget Event Schemas (`type: "widget"`)

### 1. `kind: "math"`
Emitted for local arithmetic (`1+2`), trig, and SymPy calculus/algebra (`integrate x^2 sin(x) dx`, `diff`, `limit`, `solve`, `factor`, `expand`), as well as when Gemini calls `solve_math`.

```json
{
  "type": "widget",
  "kind": "math",
  "data": {
    "operation": "definite_integral",
    "input": "integrate x^2 from 0 to 1",
    "result": "1/3",
    "numeric": "0.3333333333",
    "latex": "\\int_{0}^{1} x^{2}\\,dx = \\frac{1}{3}"
  }
}
```
- `operation`: `"evaluate" | "integral" | "definite_integral" | "derivative" | "limit" | "solve" | "simplify" | "factor" | "expand"`
- `numeric`: string or `null` (present when a real numeric approximation exists)
- Plain arithmetic runs in-process; symbolic work (SymPy) runs in a sandboxed child with an 8 s / 2 GB limit and a strict expression whitelist (letters, digits, operators, known functions; no code). A runaway calculation returns an `error`, never hangs.
- Suggested UI: large monospaced/formatted result with copy-to-clipboard button, subtle expression subtitle, and optional numeric approximation pill.

### 2. `kind: "weather"`
Emitted for `weather [city]` (local fast-path) or Gemini's `get_weather` tool (powered by Open-Meteo over https, no API key required).

```json
{
  "type": "widget",
  "kind": "weather",
  "data": {
    "location": "Berlin, DE",
    "tempC": 12.4,
    "feelsLikeC": 10.8,
    "humidityPct": 68,
    "windKmh": 14.2,
    "condition": "Partly cloudy",
    "icon": "partly-cloudy",
    "highC": 15.0,
    "lowC": 7.1,
    "forecast": [
      { "date": "2026-11-30", "highC": 15.0, "lowC": 7.1, "condition": "Partly cloudy", "icon": "partly-cloudy", "rainPct": 20 }
    ]
  }
}
```
- `icon` values: `"clear" | "partly-cloudy" | "cloudy" | "fog" | "rain" | "snow" | "thunderstorm"`
- Keys with no data are omitted (never `null`): `feelsLikeC`, `humidityPct`, `windKmh`, `highC`, `lowC` and per-day fields can be missing. Only `location`, `tempC`, `condition`, `icon` are guaranteed.
- `"assumed": true` appears when no city was given or configured and the city was derived from the system timezone
  (`/etc/localtime`, e.g. Europe/Vienna -> Vienna). Show "assumed" next to the location and offer to change it. There is no IP geolocation.
- Location order: explicit city, `shell.json` `ai.city`, timezone city. `condition` is German when the user wrote German. Results are cached for 10 minutes.
- Suggested UI: hero temperature + weather icon + location + high/low, humidity/wind chips, and compact 4-day forecast row.

### 3. `kind: "timer"`
Emitted for `timer 5m [label]` (local fast-path) or Gemini's `set_timer` / `list_timers` tools. The backend spawns a detached notifier (`notify-send`) and persists timers in `$MODEX_STATE_DIR/ai-timers.json` (0600, atomic). Timers survive restarts (a missing notifier is respawned for the remaining time on the next timer command, also after a reboot), identical requests within 10 s do not create duplicates, finished timers are removed, and cancelling stops the notifier (verified by pid + start time).

Single timer:
```json
{
  "type": "widget",
  "kind": "timer",
  "data": {
    "id": "t-1796071526-12345",
    "label": "Pasta",
    "durationSec": 300,
    "startedAt": 1796071526,
    "endsAt": 1796071826,
    "status": "running"
  }
}
```
- `startedAt` and `endsAt` are Unix timestamps in seconds so the QML UI can drive a smooth 1-second live countdown and progress ring directly from `Date.now() / 1000`.
- Reminders ("remind me in 20 minutes to ...", "erinnere mich in 20 Minuten an ...") are timers with `"reminder": true`, `label` = the reminder text and `text` = the notification message.
- When listing multiple timers (`list_timers`, `--timers`), `data` has `{"status": "list", "timers": [...]}`; every item also has `remainingSec`. `--timers` always prints the list form, `timers` may be empty.

### 4. `kind: "system"`
Emitted for `system status` / `battery` / `ram` / `cpu` or Gemini's `get_system_status` tool.

```json
{
  "type": "widget",
  "kind": "system",
  "data": {
    "load1": 0.84,
    "cpuCount": 16,
    "uptimeSec": 14230,
    "ramUsedGb": 8.4,
    "ramTotalGb": 32.0,
    "ramPct": 26,
    "diskUsedGb": 142.3,
    "diskTotalGb": 930.0,
    "diskPct": 15,
    "batteryPct": 82,
    "batteryStatus": "Discharging"
  }
}
```
- `batteryPct` / `batteryStatus` are omitted on desktops without a battery.

### 5. `kind: "card"`
Generic structured key-value card emitted when Gemini calls `show_card` (e.g. unit/currency conversions, definitions, checklists, summaries).

```json
{
  "type": "widget",
  "kind": "card",
  "data": {
    "title": "USD to EUR",
    "subtitle": "Approximate conversion",
    "icon": "⇄",
    "items": [
      { "label": "100 USD", "value": "94.20 EUR" }
    ],
    "footer": "Updated today"
  }
}
```

### 6. `kind: "files"`
Emitted by `find_files` (names under `$HOME`; hidden/private folders, symlinks and junk are skipped).

```json
{"type":"widget","kind":"files","data":{"query":"report","count":2,"truncated":false,
 "files":[{"name":"Report 2026.pdf","path":"/home/u/Documents/Report 2026.pdf","dir":"/home/u/Documents","size":10234,"mtime":1796071526}]}}
```
- The UI reads `data.files` (`name`, `path`, `dir`); entries outside `$HOME` are dropped.
- Opening a file is a separate action (`open_file`, only regular non-executable non-private files under `$HOME`). The UI may open `path` itself.

### 7. `kind: "list"`
Emitted by the to-do tool (`todo add|done|undo|remove|clear_done|list`).

```json
{"type":"widget","kind":"list","data":{"title":"To-do","icon":"☑","footer":"1 open",
 "items":[{"id":1,"text":"buy milk","done":false},{"id":2,"text":"call mom","done":true}]}}
```
`id` is the 1-based position. Items are stored in `$MODEX_STATE_DIR/ai-todos.json`.

World clocks and unit conversions use the existing `card` widget.

---

### 8. `kind: "sources"`
Emitted once, just before `response`, when the answer used web pages (Google Search citations, `web_search`,
`read_page`).

```json
{"type":"widget","kind":"sources","data":{"items":[{"title":"kernel.org","url":"https://..."}]}}
```
At most 8, https only, no user name in the address. Google's citation addresses are redirect links; `title` is then the
site name. Show them as plain text and open one in the browser only on a click.

`search_knowledge` uses the `files` widget for the documents its snippets come from.

---

## Memory, search, web, routines

- **Memory vault**: Markdown notes in `People/`, `Projects/`, `Preferences/`, `Facts/`, joined by `[[links]]`, index
  `Modex.md`, daily questions and answers in `Daily/`, routine results in `Routines/`. Tools `remember`, `recall`,
  `forget`. Lines Modex writes end in `^m-<hash>`; only unchanged lines of its own are ever removed. The model gets
  the notes matching the question (700 characters), never the whole vault. Old `ai-notes.json` is imported once.
- **Search** (`search_knowledge`): SQLite FTS5 in `$MODEX_STATE_DIR/ai-knowledge.db` (0600) over Documents, Downloads,
  the vault, `ai.index` folders, to-dos and calendar; PDFs through `pdftotext`. Updated in a background process when
  older than 10 minutes. Hidden, secret-looking, linked, binary, build and vendor files are skipped.
- **Web**: cloud turns send `{"type":"google_search"}` instead of `web_search` (checked to work with function tools for
  both models); a refusal falls back to the DuckDuckGo tool. `read_page` reads one public https page.
- **Routines** (`routine` tool): systemd user timers `modex-cron-<id>`. A run has reading tools only, no confirm, no
  session, counts against the quota, at most 8 runs a day; result as notification and vault note.

## Autonomy and the taint rule

- In `high` mode `run_shell_command` also runs ONE plain command from a fixed list (`ai/autonomy.py`): `xdg-open`,
  niri window and workspace actions (not close, spawn or quit), `playerctl`, `wpctl` volume and mute, `brightnessctl set`,
  `nmcli radio`/connection up/down, `bluetoothctl` power/connect, `systemctl --user start|stop|restart`, `mkdir`,
  `touch`, `cp`/`mv` without overwriting, `git -C DIR add|commit` (hooks off, plain repository config only). Paths
  stay inside `$HOME`, nothing hidden or secret; writes also stay out of `~/modex` and `PATH` folders.
- Once a turn, the resumed session or the shared history holds outside content (web, page, file search, knowledge,
  clipboard, screen, command output, media titles), every change asks first (`confirm`), including `open_url`,
  `remember`, new `read_page` addresses and pointer clicks and typing. `/new` or 5 quiet minutes clear it.
- Window titles and the playing track in the desktop context do not count as outside content.

## Capabilities Summary

- **All tools** (`TOOL_IMPLS`): `set_theme set_bar_style set_preset focus_mode set_brightness focus_window window_action focus_workspace launch_app open_url open_file find_files toggle_overview take_screenshot set_volume toggle_mute set_wifi set_bluetooth solve_math capture_screen mouse_move mouse_click mouse_scroll mouse_drag type_text press_keys wait compose_whatsapp compose_email calendar_event get_weather set_timer list_timers cancel_timer get_system_status media_control clipboard_read clipboard_write web_search read_page routine show_card package_info get_time convert_units remember recall forget search_knowledge todo run_shell_command propose_shell_command`.

- **Local Fast-Path ($0 API cost, <50ms)**:
  - Bare app names (`firefox`, `alacritty`, `code`, `browser`, `files`) and `open/launch <app>`
  - Arithmetic (`1+2`, `sin(pi/4)`, `25% of 320`) and symbolic calculus (`integrate x^2 sin(x) dx`, `diff x^3`, `limit sin(x)/x as x -> 0`, `solve x^2 - 4 = 0`, `factor`, `expand`, `simplify`)
  - `timer 5m [label]`, `weather [city]`, `system status` / `battery` / `ram`, date/time, `time in <city>`, unit conversion (`5 km in miles`), reminders, `todo ...`, `remember ...`
  - `theme <id>`, `bar <style>`, `preset <id>`, `vol <0-100>`, `mute`, `brightness <n>`, `workspace <n>`, `overview`, `focus mode`, `play`/`pause`/`next track`
  - German equivalents: `wetter [in] Wien`, `timer 5 min Tee`, `lautstärke 40`, `stumm`, `öffne/starte firefox`, `rechne 2,5*3`, `akku`, `helligkeit 60`, `arbeitsbereich 3`, `nächster titel`, `erinnere mich in 20 Minuten an ...`, `merk dir ...`, `uhrzeit in Tokio`. Answers come back in the language of the question.
- **Model Routing**:
  - Default: `gemini-3.5-flash-lite` (cheapest & fastest); only these two models can ever be called, never a fallback
  - Escalated to `gemini-4-hydrogen`: requests to read or control the screen, pointer or keyboard (German and English), explicit deep reasoning (analyze, debug, prove, ...), prompts over 400 chars, or `/deep`
  - Tool schemas: the core set always (including compose, calendar and screenshot tools); screen/pointer/keyboard tools only for real screen reading or control requests
  - Both models share one 5 minute session (`previous_interaction_id` continues across them); `--new` clears it
  - The local model comes before these (see "Local model") and is never counted
  - Tool loop: at most 10 follow-up calls (12 for screen control); the quota still refuses before each call
  - Every API call (also streaming, retries without a stale id, and `--continue`) is counted BEFORE it is sent: 10/min, 200/day; SDK retries and auto-continuation are off
- **Visual & Pointer Control**:
  - On-demand `capture_screen` / `capture_window` via native `niri msg action screenshot-screen` (downscaled JPEG for low token cost)
  - Mouse & keyboard (`mouse_move`, `mouse_click`, `mouse_scroll`, `mouse_drag`, `type_text`, `press_keys`) auto-detecting `ydotool` / `dotool` / `wtype`
- **Action errors**: `error` is a short sentence in the user's language that names the fix (missing program and package, stopped service, missing permission; for ydotool `modex-ctl fix-ydotool`). The local fast path shows it as an `error` event; the model is told to relay it
  - Terminal guard: `type_text`, `press_keys`, clicks and drags are refused while the focused window is a terminal (Alacritty, foot, kitty, ghostty, wezterm, konsole, gnome-terminal, xterm, ...) or cannot be determined; the model is told to use `run_shell_command`. The check is repeated right before the input is sent. Another confirmation is needed only under the taint rule (a captured screen counts).
- **Other tools** (all validated, argv only, no shell): `open_url` (http/https via xdg-open), `find_files`, `open_file`, `window_action` (close/fullscreen/maximize/move to workspace; close only when exactly one window matches), `set_brightness` (`modex-ctl brightness N`, falls back to `brightnessctl` if installed), `set_preset`, `focus_mode`, `todo`, `get_time`, `convert_units`, `set_timer` with `message` (reminders).
- **Web safety**: web search and weather use https only, responses are size-capped, redirects to non-http(s) or private/loopback/link-local hosts are refused, result URLs are filtered and text is stripped of HTML. Results are marked untrusted for the model.
- **Tiered Shell Execution**:
  - Read-only commands (`ls`, `cat`, `df`, `ps`, `git status`, `pacman -Q`, etc.) run automatically
  - Listed everyday changes run automatically (see "Autonomy and the taint rule")
  - Other commands that change state or read private files (`rm`, `sudo`, redirects, installs, `~/.ssh`, `.env`, ...) emit `confirm` and wait for `--continue`
  - Catastrophic commands (`rm -rf /`, `mkfs`, fork bombs) are hard-blocked
