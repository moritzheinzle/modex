# Workflow and testing

## Python tests

```bash
H=$(mktemp -d)
HOME=$H MODEX_STATE_DIR=$H/state MODEX_CONFIG_DIR=$H/config MODEX_NO_GSETTINGS=1 PYTHONDONTWRITEBYTECODE=1 \
  ai/.venv/bin/python -m unittest discover -s tests
```

Tests use a fake model client and spend no quota; routines never call systemctl there (`MODEX_NO_SYSTEMD=1`); the local model is off in them (`MODEX_AI_LOCAL=0`). Every test module must have `import _isolate` as its first
import (scratch HOME and `MODEX_*`, no session sockets); `tests/test_isolation.py` enforces it. Use
`ai/.venv/bin/python` in `~/modex-next` (or `~/modex/ai/.venv/bin/python` in a fresh worktree without its own `.venv`).

## Shells

There is no automated QML test suite. Verify in a scratch environment, away from the live desktop:

- `tests/nested.sh islands|current OUT [script]` does this (use a fresh OUT folder per run);
- or run a nested niri with its own config and a scratch `HOME`/`MODEX_*`, and start the shell from the worktree
  inside it;
- set `MODEX_TEST=1`: the assistant is faked, nothing is spawned, and extra IPC calls drive states
  (`testEvent`, `testWidget`, `hoverModule`, `layoutCheck`, `alignCheck`; Current: `hoverEdge`, `pose`);
- when calling IPC, target the test instance, not the live one;
- read the log for QML warnings, then take screenshots and look at them. `tests/icon_sheet_check.py` measures
  icon alignment from such a screenshot.

After a shader edit, rebuild its `.qsb` with `/usr/lib/qt6/bin/qsb --qt6 -o name.frag.qsb name.frag`.

## Going live

1. Work in the worktree; run the tests there.
2. Show the user pictures or a short report. Commit when asked.
3. Test a clean checkout of what you will ship (new files are easy to forget).
4. Bring it into `~/modex` without losing uncommitted work there, then `scripts/modex-ctl restart` and check
   `state` and the log.

Rollback: `git reset --keep <commit>`, then restart. It does not touch `~/.config/modex`.

Commit subjects are short plain sentences ("Clean AI mode, thread animation, liquid edge joins"). The live tree is
on branch `live-snapshot`.
