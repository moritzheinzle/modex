# AI backend (`ai/`)

One process per turn: the shell runs `modex_ai.py`, reads NDJSON events from stdout and shows them. Interface:
[../../ai/PROTOCOL.md](../../ai/PROTOCOL.md). Python 3.11+, uv project, `.venv` in `ai/`. The user has said that
Gemini also writes code here, and once asked to leave `ai/` alone during a shell task: check the scope.

## Files

| File | Role |
|---|---|
| `modex_ai.py` | CLI, quota, sessions, confirm/continue, tool schema and `tool_*` handlers, model loop |
| `fastpath.py` | German/English commands answered locally without a model (pure parsing) |
| `local_ai.py` | local model on Ollama (loopback only, stdlib HTTP): routing, short answers, safe tool subset |
| `desktop_ctrl.py` | apps, screenshots, pointer and keyboard control |
| `widgets_tools.py` | weather, timers, system status, media, clipboard, web search, shell command classifier |
| `tools_extra.py` | files, notes, to-dos, units, clocks, window matching |
| `comm_tools.py` | WhatsApp and e-mail drafts, local calendar and `.ics` |
| `math_engine.py` | arithmetic and sandboxed SymPy |
| `netsafe.py`, `proc.py`, `state_io.py`, `i18n.py` | safe HTTP, child processes, atomic 0600 state, DE/EN |
| `memory_store.py`, `cron_jobs.py` | long-term memory and scheduled jobs: **not wired up yet** |
| `test_backend.py` | older test script, outside the `tests/` suite |

## Rules that must hold

- Only `gemini-3.5-flash-lite` and `gemini-4-hydrogen` may be called online; no fallback model. The only other model
  is the local one (default `gemma4:e4b`, user service `config/systemd/modex-ollama.service`, port 11435).
- Order: fast path, local model, Gemini. A missing, cold or slow local server must never make a turn worse.
  `LOCAL_TOOLS` stays harmless: no shell, pointer or keyboard, window closing, files, clipboard, web or messaging.
  Local calls are never counted. Tests have it off (`_isolate.py`) and use fakes (`tests/test_ai_local.py`).
- Every API call is counted before it is sent (10/min, 200/day; settings can only lower it). State is under flock.
- stdout carries JSON lines only; secrets are redacted by `emit`. The key is in `~/.config/modex/ai.env` or
  `GEMINI_API_KEY`: never print, log or commit it.
- Read-only commands run by themselves; changing commands and private-file reads emit `confirm` and the backend
  never runs them; destructive ones are blocked. The user does not want to confirm every action, so widen the
  automatic set only for commands that are provably read-only, with a test in `tests/test_ai_safety.py`.
- Both models share the saved session. Up to 10 tool hops (12 with GUI tools).
- GUI tools and the big model only for real screen reading or control (`_GUI_RE`; cases in `tests/test_ai_comm.py`).
- A failed action returns a short error with the fix, in the user's language: texts and the command-to-message
  mapping are in `i18n.py` (`err`, `cmd_error`); both `run_cmd` helpers use it.
- The AI should look things up (for example an installed version) and answer with the finding.
- Input typing and clicking are refused when a terminal, or an unknown window, has focus.
- Messages and mail are drafts the user sends.
- Web, command and clipboard results are untrusted data to the model and to the UI.

## Adding a tool

Handler `tool_<name>` in `modex_ai.py`, an `_fn(...)` entry in `TOOLS_SCHEMA`, an entry in `TOOL_IMPLS`
(looked up by `execute_tool`), argument checks with the `_str/_int/_enum` helpers, a label in the user's language,
tests with a fake client (`tests/test_ai_tools.py`). A new widget or event type also needs `PROTOCOL.md` and
**both** shells' `AiService.qml`.

Theme, bar style and preset ids are copied into `modex_ai.py`; tests compare some of these lists.

State in `~/.local/state/modex/`: `ai-quota.json`, `ai-session.json` (5 min), `ai-history.json` (5 min, shared by local and cloud), `ai-pending/` (10 min, single
use), `ai-timers.json`, `ai-todos.json`, `ai-notes.json`, `ai-calendar.json`, caches.
