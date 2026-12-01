# Modex AI Backend Protocol (`ai/modex_ai.py`)

This document defines the CLI interface and newline-delimited JSON (NDJSON) event stream emitted by `ai/modex_ai.py` for the Quickshell / Modex UI.

## Invocation

```bash
uv run --project /home/mo/modex/ai /home/mo/modex/ai/modex_ai.py <prompt>
uv run --project /home/mo/modex/ai /home/mo/modex/ai/modex_ai.py --new <prompt>
uv run --project /home/mo/modex/ai /home/mo/modex/ai/modex_ai.py --quota
uv run --project /home/mo/modex/ai /home/mo/modex/ai/modex_ai.py --clear-session
```

- `--new` (or prefixing the prompt with `/new`) ignores the 5-minute short-term conversation memory.
- `/fast <prompt>` forces `gemini-3.5-flash-lite`; `/deep <prompt>` forces `gemini-4-hydrogen`.
- Environment overrides: `MODEX_CONFIG_DIR` (`~/.config/modex`), `MODEX_STATE_DIR` (`~/.local/state/modex`), `GEMINI_API_KEY` (or `~/.config/modex/ai.env`).

## NDJSON Event Stream (stdout)

Every line on `stdout` is a single JSON object with a `"type"` field. Existing UI consumers that ignore unknown `"type"` values remain 100% backward-compatible.

| `type` | Fields | Description |
|---|---|---|
| `route` | `model: string`, `tier: "Fast" \| "Balanced"` | Emitted once at start. `model` is `"local-fastpath"`, `"gemini-3.5-flash-lite"`, or `"gemini-4-hydrogen"`. |
| `tool` | `icon: string`, `label: string` | Compact pill/badge for each executed tool action. |
| `widget` | `kind: string`, `data: object` | **Structured rich widget** for custom UI rendering (see schemas below). Multiple widgets may be emitted per turn. |
| `confirm` | `command: string`, `reason: string` | Pauses/stops the turn and asks the user to approve or decline a state-changing shell command. |
| `response` | `text: string` | Final short natural-language answer. |
| `error` | `text: string` | Friendly error message (secrets and API keys are always redacted). |
| `quota` | `minuteLeft: int`, `dayLeft: int`, `resetSec: int` | Updated rate-limit counters after every Gemini API call (or `--quota`). |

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
- Suggested UI: large monospaced/formatted result with copy-to-clipboard button, subtle expression subtitle, and optional numeric approximation pill.

### 2. `kind: "weather"`
Emitted for `weather [city]` (local fast-path) or Gemini's `get_weather` tool (powered by Open-Meteo, no API key required).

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
- Suggested UI: hero temperature + weather icon + location + high/low, humidity/wind chips, and compact 4-day forecast row.

### 3. `kind: "timer"`
Emitted for `timer 5m [label]` (local fast-path) or Gemini's `set_timer` / `list_timers` tools. The backend also spawns a detached `notify-send` alert on expiry and persists active timers in `~/.local/state/modex/ai-timers.json`.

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
- When listing multiple timers (`list_timers`), `data` has `{"status": "list", "timers": [...]}`.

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

---

## Capabilities Summary

- **Local Fast-Path ($0 API cost, <50ms)**:
  - Bare app names (`firefox`, `alacritty`, `code`, `browser`, `files`) and `open/launch <app>`
  - Arithmetic (`1+2`, `sin(pi/4)`, `25% of 320`) and symbolic calculus (`integrate x^2 sin(x) dx`, `diff x^3`, `limit sin(x)/x as x -> 0`, `solve x^2 - 4 = 0`, `factor`, `expand`, `simplify`)
  - `timer 5m [label]`, `weather [city]`, `system status` / `battery` / `ram`
  - `theme <id>`, `bar <style>`, `vol <0-100>`, `mute`, `workspace <n>`, `overview`, `play`/`pause`/`next track`
- **Model Routing**:
  - Default: `gemini-3.5-flash-lite` (cheapest & fastest)
  - Escalated to `gemini-4-hydrogen`: visual inspection, mouse/keyboard GUI control, complex reasoning/analysis, long prompts (>180 chars), or `/deep`
- **Visual & Pointer Control**:
  - On-demand `capture_screen` / `capture_window` via native `niri msg action screenshot-screen` (downscaled JPEG for low token cost)
  - Mouse & keyboard (`mouse_move`, `mouse_click`, `mouse_scroll`, `mouse_drag`, `type_text`, `press_keys`) auto-detecting `ydotool` / `dotool` / `wtype` with a clear setup hint if not installed yet
- **Tiered Shell Execution**:
  - Read-only commands (`ls`, `cat`, `df`, `ps`, `git status`, `pacman -Q`, etc.) run automatically
  - Destructive or state-changing commands (`rm`, `sudo`, redirects, installs) emit `confirm` for user approval
  - Catastrophic commands (`rm -rf /`, `mkfs`, fork bombs) are hard-blocked
