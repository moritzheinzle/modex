"""Structured multi-step Plan -> Execute -> Verify coordinator for Gemini Deep turns.

Tracks every executed tool step, prevents tight retry loops on identical failing tool calls,
emits concise localized progress statuses, and synthesizes a compact execution summary.
"""

from __future__ import annotations

import json
import time
from dataclasses import dataclass, field
from typing import Any, Callable


@dataclass
class StepRecord:
    hop: int
    tool: str
    args_sig: str
    ok: bool
    error: str = ""
    elapsed_ms: int = 0
    mutating: bool = False


class TurnPlanner:
    """Tracks multi-step tool execution, loop guards, and verification state for one turn."""

    def __init__(
        self,
        *,
        enabled: bool,
        lang: str = "en",
        max_same_failure: int = 2,
        on_status: Callable[[str], None] | None = None,
    ) -> None:
        self.enabled = enabled
        self.lang = lang
        self.max_same_failure = max_same_failure
        self._on_status = on_status
        self.steps: list[StepRecord] = []
        self._failure_counts: dict[tuple[str, str], int] = {}
        self._started_at: float = time.monotonic()

    @staticmethod
    def _signature(args: dict[str, Any]) -> str:
        try:
            return json.dumps(args, sort_keys=True, ensure_ascii=False)[:240]
        except TypeError:
            return str(args)[:240]

    def on_hop_start(self, hop: int, call_names: list[str]) -> None:
        if not self.enabled or not self._on_status or not call_names:
            return
        if hop == 0:
            msg = "Plane Schritte…" if self.lang == "de" else "Planning steps…"
        else:
            msg = f"Schritt {hop + 1}: {', '.join(call_names[:3])}" if self.lang == "de" else f"Step {hop + 1}: {', '.join(call_names[:3])}"
        self._on_status(msg)

    def should_block_repeat(self, tool: str, args: dict[str, Any]) -> str | None:
        """Return an error message if the model is repeating the exact same failing call."""
        key = (tool, self._signature(args))
        if self._failure_counts.get(key, 0) >= self.max_same_failure:
            if self.lang == "de":
                return f"Wiederholter Fehler bei {tool} gestoppt; bitte anderen Ansatz wählen oder dem Nutzer berichten."
            return f"Stopped repeated failing call to {tool}; try a different approach or report the issue."
        return None

    def record_step(
        self,
        *,
        hop: int,
        tool: str,
        args: dict[str, Any],
        result: dict[str, Any],
        elapsed_ms: int = 0,
        mutating: bool = False,
    ) -> StepRecord:
        ok = bool(result.get("ok", True))
        err = "" if ok else str(result.get("error", ""))[:200]
        sig = self._signature(args)
        rec = StepRecord(
            hop=hop,
            tool=tool,
            args_sig=sig,
            ok=ok,
            error=err,
            elapsed_ms=elapsed_ms,
            mutating=mutating,
        )
        self.steps.append(rec)
        key = (tool, sig)
        if not ok:
            self._failure_counts[key] = self._failure_counts.get(key, 0) + 1
        else:
            self._failure_counts.pop(key, None)
        return rec

    def verify_hint(self) -> str | None:
        """Return a short verification reminder after mutating or failed steps, if helpful."""
        if not self.enabled or not self.steps:
            return None
        last = self.steps[-1]
        if not last.ok:
            return "The last step failed. Either fix the inputs and try an alternative approach once, or explain the exact cause to the user."
        if last.mutating and len(self.steps) >= 2:
            return "Verify that the requested change succeeded before giving the final answer."
        return None

    def summary(self) -> dict[str, Any]:
        return {
            "enabled": self.enabled,
            "totalSteps": len(self.steps),
            "failedSteps": sum(1 for s in self.steps if not s.ok),
            "elapsedMs": int((time.monotonic() - self._started_at) * 1000),
            "tools": [s.tool for s in self.steps],
        }
