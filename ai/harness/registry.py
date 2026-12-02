"""Declarative Tool Registry for the Modex AI Agent Harness.

Single source of truth for tool metadata:
- JSON schema (for Gemini / Ollama tool calling)
- Risk tier (`read` | `safe_write` | `confirm` | `gui`)
- Policy flags (`local_allowed`, `routine_allowed`, `harmless_when_tainted`, `taints_turn`, `gui_only`)
- Execution timeout and callable handler
"""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any, Callable


RISK_TIERS = frozenset({"read", "safe_write", "confirm", "gui"})


@dataclass(frozen=True)
class ToolSpec:
    name: str
    description: str
    parameters: dict[str, Any]
    handler: Callable[[dict[str, Any]], dict[str, Any]]
    risk: str = "read"                     # read | safe_write | confirm | gui
    local_allowed: bool = False            # callable by small local router model
    routine_allowed: bool = False          # callable during unattended routines
    harmless_when_tainted: bool = False    # allowed without confirm after untrusted content
    taints_turn: bool = False              # returning data from this tool taints the turn
    gui_only: bool = False                 # included only when prompt needs screen/pointer control
    timeout_sec: float = 30.0
    tags: tuple[str, ...] = field(default_factory=tuple)

    def schema(self) -> dict[str, Any]:
        return {
            "type": "function",
            "name": self.name,
            "description": self.description,
            "parameters": self.parameters,
        }


class ToolRegistry:
    """Declarative registry of all tools available to the harness."""

    def __init__(self) -> None:
        self._specs: dict[str, ToolSpec] = {}

    def register(self, spec: ToolSpec) -> None:
        if spec.risk not in RISK_TIERS:
            raise ValueError(f"invalid risk tier {spec.risk!r} for tool {spec.name!r}")
        self._specs[spec.name] = spec

    def get(self, name: str) -> ToolSpec | None:
        return self._specs.get(name)

    def names(self) -> set[str]:
        return set(self._specs)

    def all_specs(self) -> list[ToolSpec]:
        return list(self._specs.values())

    def schemas(
        self,
        *,
        include_gui: bool = False,
        local_only: bool = False,
        routine_only: bool = False,
        exclude: set[str] | frozenset[str] = frozenset(),
    ) -> list[dict[str, Any]]:
        out: list[dict[str, Any]] = []
        for s in self._specs.values():
            if s.name in exclude:
                continue
            if local_only and not s.local_allowed:
                continue
            if routine_only and not s.routine_allowed:
                continue
            if not include_gui and s.gui_only:
                continue
            out.append(s.schema())
        return out

    def local_names(self) -> frozenset[str]:
        return frozenset(s.name for s in self._specs.values() if s.local_allowed)

    def routine_names(self) -> frozenset[str]:
        return frozenset(s.name for s in self._specs.values() if s.routine_allowed)

    def gui_names(self) -> frozenset[str]:
        return frozenset(s.name for s in self._specs.values() if s.gui_only)

    def harmless_when_tainted_names(self) -> frozenset[str]:
        return frozenset(s.name for s in self._specs.values() if s.harmless_when_tainted)

    def tainting_names(self) -> frozenset[str]:
        return frozenset(s.name for s in self._specs.values() if s.taints_turn)

    def execute(self, name: str, args: dict[str, Any]) -> dict[str, Any]:
        spec = self._specs.get(name)
        if spec is None:
            return {"ok": False, "error": f"Unknown tool: {name}"}
        return spec.handler(args)

    @classmethod
    def from_legacy(
        cls,
        schemas: list[dict[str, Any]],
        impls: dict[str, Callable[[dict[str, Any]], dict[str, Any]]],
        *,
        local_tools: frozenset[str],
        routine_tools: frozenset[str],
        gui_tools: frozenset[str],
        harmless_when_tainted: frozenset[str],
        tainting_tools: frozenset[str],
    ) -> "ToolRegistry":
        """Build a declarative ToolRegistry from legacy schema/impl tables."""
        reg = cls()
        for entry in schemas:
            name = entry.get("name")
            if not isinstance(name, str) or name not in impls:
                continue
            if name in gui_tools:
                risk = "gui"
            elif name in ("run_shell_command", "propose_shell_command", "compose_whatsapp", "compose_email"):
                risk = "confirm"
            elif name in harmless_when_tainted:
                risk = "read"
            else:
                risk = "safe_write"
            reg.register(
                ToolSpec(
                    name=name,
                    description=str(entry.get("description", "")),
                    parameters=dict(entry.get("parameters", {"type": "object", "properties": {}})),
                    handler=impls[name],
                    risk=risk,
                    local_allowed=name in local_tools,
                    routine_allowed=name in routine_tools,
                    harmless_when_tainted=name in harmless_when_tainted,
                    taints_turn=name in tainting_tools,
                    gui_only=name in gui_tools,
                )
            )
        return reg
