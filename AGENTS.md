# modex: guide for agents

A desktop shell for the niri compositor (Arch Linux): QML on Quickshell, a Python AI backend (Gemini), a few
scripts and theme files. Single user, running live on this machine. Versions: Quickshell 0.3.2, niri 26.04.

Read this file first, then only the page for the area you touch.

| Area | Where | Guide |
|---|---|---|
| Islands shell (default) | `quickshell/` | [docs/agents/islands.md](docs/agents/islands.md) |
| Current shell (second version) | `quickshell-current/` | [docs/agents/current.md](docs/agents/current.md) |
| Services both shells share | `shared/` | [docs/agents/islands.md](docs/agents/islands.md) |
| AI backend | `ai/` | [docs/agents/ai.md](docs/agents/ai.md), [ai/PROTOCOL.md](ai/PROTOCOL.md) |
| Scripts, themes, settings, niri | `scripts/`, `themes/`, `config/niri/` | [docs/agents/system.md](docs/agents/system.md) |
| Running tests, safe development | `tests/` | [docs/agents/workflow.md](docs/agents/workflow.md) |
| What is unfinished (dated, check it) | | [docs/agents/status.md](docs/agents/status.md) |
| Interfaces: themes, settings, IPC, windows | | [docs/contract.md](docs/contract.md) |
| Install, keys, commands (for the user) | | [README.md](README.md) |

## ~/modex is the live desktop

`~/.config/quickshell/modex` and `~/.config/niri/{config.kdl,modex}` are links into this repo. Saving a file in
`quickshell/`, `scripts/` or `config/niri/` can change or break the running desktop at once (Quickshell and niri
both reload on change). So:

- Develop shell, script and niri changes in a worktree (`~/modex-next`, branch `rework`), not here. Check
  `git -C ~/modex-next status` first: it may hold someone's unfinished work.
- While developing, do not write to `~/.config` or `~/.local`, and do not run gsettings or `niri msg action`.
  Use a scratch HOME, `--out DIR` or `--dry-run`.
- Uncommitted changes in either tree belong to someone. Never reset, stash or overwrite them without asking.

## Working with the user

- Do only the step asked for. A setup or documentation request is not a request for code.
- Visual and design choices: ask with the question dialog, write a short plan, get approval, then build. Leave
  unanswered questions open instead of assuming.
- The user wants coding done by a Sonnet agent and reviewed. Test what could damage files or break the desktop,
  one picture round, short reports.
- Commit, push or install packages only when asked.

## Code rules

- Processes get argv lists. Never put user input, model output or file names into a shell string
  (a fixed `sh -c` script with `"$1"` arguments is the accepted pattern).
- State files are written atomically (temp file and rename). User paths come from `$HOME` and the `MODEX_*`
  variables.
- `shared/` is used by both shells; check both after changing it. `scripts/` and tests need only the Python standard library (icon pixel tests use numpy/PIL if present).
  `ai/` has its own uv project; do not add dependencies without asking.
- Model output, widget data, clipboard and web content are untrusted: check types, clamp lengths, show as plain
  text, load no URL from them.
- Keyboard: a surface takes exclusive focus only for the assistant, the launcher or a clicked field. Esc, outside
  click and `modex-ctl dismiss` release it. Never bind bare Escape in niri.
- Compiled shaders (`.qsb`) are committed next to their `.frag`; rebuild after every shader edit.
- IPC target `modex`: both shells answer the same function names, so every `modex-ctl` command works on either.

## Quick commands

```bash
ai/.venv/bin/python -m unittest discover -s tests   # use a scratch HOME, see workflow.md
scripts/modex-ctl doctor                             # read-only check (modex-ctl is not on PATH here)
scripts/modex-ctl restart                            # restarts the LIVE shell
/usr/lib/qt6/bin/qsb --qt6 -o x.frag.qsb x.frag      # rebuild a shader
```

Keep these pages short and true: when you change behaviour they describe, update them in the same change.
