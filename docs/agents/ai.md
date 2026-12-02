# AI backend (`ai/`)

One process per turn: the shell runs `modex_ai.py`, reads NDJSON events from stdout and shows them. Interface:
[../../ai/PROTOCOL.md](../../ai/PROTOCOL.md). Python 3.11+, uv project, `.venv` in `ai/`. The user has said that
Gemini also writes code here, and once asked to leave `ai/` alone during a shell task: check the scope.

## Files

| File | Role |
|---|---|
| `modex_ai.py` | CLI, quota, sessions, confirm/continue, tool schema and `tool_*` handlers, model loop |
| `fastpath.py` | German/English commands answered locally without a model (pure parsing) |
| `local_ai.py` | local model on Ollama (loopback only, stdlib HTTP): routing, short answers, safe tool subset, speech to text, tool-free answers |
| `capture.py` | run by the shells: microphone (`pw-record`, silence detection), screen region (niri screenshot UI), primary selection |
| `inputs.py` | the private runtime folder for recordings and shots: checked reading, deletion |
| `desktop_ctrl.py` | apps, screenshots, pointer and keyboard control |
| `widgets_tools.py` | weather, timers, system status, media, clipboard, web search, shell command classifier |
| `tools_extra.py` | files, notes, to-dos, units, clocks, window matching |
| `comm_tools.py` | WhatsApp and e-mail drafts, local calendar and `.ics` |
| `math_engine.py` | arithmetic and sandboxed SymPy |
| `netsafe.py`, `proc.py`, `state_io.py`, `i18n.py` | safe HTTP, child processes, atomic 0600 state, DE/EN |
| `memory_store.py` | memory vault of Markdown notes, daily notes, routine reports; forgetting for the settings page and Undo |
| `knowledge.py` | FTS5 search index over the user's files |
| `cron_jobs.py` | routines as systemd user timers, daily run cap |
| `autonomy.py` | allowlist of everyday changes that run without asking (argv rebuilt, no shell) |

## Rules that must hold

- Only `gemini-3.5-flash-lite` and `gemini-4-hydrogen` may be called online; no fallback model. The only other model
  is the local one (default `gemma4:e4b`, user service `config/systemd/modex-ollama.service`, port 11435).
- Order: fast path, local model, Gemini. A missing, cold or slow local server must never make a turn worse.
  `LOCAL_TOOLS` stays harmless: no shell, pointer or keyboard, window closing, files, clipboard, web or messaging.
  Local calls are never counted. Tests have it off (`_isolate.py`) and use fakes (`tests/test_ai_local.py`).
- Every API call is counted before it is sent (10/min, 200/day; settings can only lower it). State is under flock.
- stdout carries JSON lines only; secrets are redacted by `emit`. The key is in `~/.config/modex/ai.env` or
  `GEMINI_API_KEY`: never print, log or commit it.
- Read-only commands and the changes listed in `autonomy.py` run by themselves; everything else and private-file
  reads emit `confirm` and the backend never runs such a command; catastrophic ones are blocked. The user does not want
  to confirm every action. Add to the list only harmless, non-destructive changes, validate every flag and path, and
  add adversarial cases to `tests/test_ai_safety.py`.
- Taint rule: after outside content (`note_outside_content`, grounding steps) only `harmless_when_tainted` actions run;
  a new tool asks by default there. A tool that returns outside text must be added to `note_outside_content`.
- Routines (`ROUTINE_TOOLS`) only read and never use autonomy.
- Both models share the saved session. Up to 10 tool hops (12 with GUI tools).
- GUI tools and the big model only for real screen reading or control (`_GUI_RE`; cases in `tests/test_ai_comm.py`).
- A failed action returns a short error with the fix, in the user's language: texts and the command-to-message
  mapping are in `i18n.py` (`err`, `cmd_error`); both `run_cmd` helpers use it.
- The AI should look things up (for example an installed version) and answer with the finding.
- Input typing and clicking are refused when a terminal, or an unknown window, has focus.
- Messages and mail are drafts the user sends.
- The vault is the user's: only append, and remove only unchanged lines Modex wrote.
- Local model tools never read private or outside content.
- Web, command and clipboard results are untrusted data to the model and to the UI.

- Voice, selection and picture turns: see `PROTOCOL.md`. Nothing is recorded without a wave on screen, nothing from a
  selection or picture is sent before a chip or Enter, and both of those taint the turn (pass only the user's own words as
  `user_words` to `run_turn`).

## Adding a tool

Handler `tool_<name>` in `modex_ai.py`, an `_fn(...)` entry in `TOOLS_SCHEMA`, an entry in `TOOL_IMPLS`
(looked up by `execute_tool`), argument checks with the `_str/_int/_enum` helpers, a label in the user's language,
tests with a fake client (`tests/test_ai_tools.py`). A new widget or event type also needs `PROTOCOL.md` and
`shared/AiService.qml` (listings: `shared/AiSettings.qml`), drawn by **both** shells.

Theme, bar style and preset ids are read from `shared/ids.json` (the canonical source of truth, not duplicated in `modex_ai.py`); tests verify parity with `modex-ctl` and the shells.

State in `~/.local/state/modex/`: `ai-quota.json`, `ai-session.json` (5 min), `ai-history.json` (5 min, shared by local and cloud), `ai-pending/` (10 min, single
use), `ai-timers.json`, `ai-todos.json`, `ai-calendar.json`, `ai-knowledge.db`, `ai-crons.json`, `ai-routine-runs.json`,
caches (`ai-notes.json` only as an old file to import). The vault is outside the state folder (`~/Documents/Modex`).
