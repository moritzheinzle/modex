#!/usr/bin/env python3
"""Modex AI Companion Harness — 3-Tier Gemini Model Router + Live Niri & System Tools."""

from __future__ import annotations

import json
import os
import re
import shlex
import subprocess
import sys
from pathlib import Path
from typing import Any

MODEX_CTL = "/home/mo/modex/scripts/modex-ctl"
AI_ENV_FILE = Path.home() / ".config/modex/ai.env"
SHELL_CFG_FILE = Path.home() / ".config/modex/shell.json"

# 3-Tier Current 2026 Gemini Models
MODEL_FAST = "gemini-3.5-flash-lite"   # Tier 1: instant commands, Niri actions, app launching
MODEL_BALANCED = "gemini-4-hydrogen"   # Tier 2: everyday Q&A, multi-step desktop workflows
MODEL_PRO = "gemini-4-argon"           # Tier 3: deep coding, debugging, complex reasoning


def emit(payload: dict[str, Any]) -> None:
    print(json.dumps(payload, ensure_ascii=False), flush=True)


def load_api_key() -> str:
    if os.environ.get("GEMINI_API_KEY"):
        return os.environ["GEMINI_API_KEY"].strip()
    if AI_ENV_FILE.exists():
        for line in AI_ENV_FILE.read_text().splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            if k.strip() == "GEMINI_API_KEY":
                val = v.strip().strip('"').strip("'")
                if val:
                    os.environ["GEMINI_API_KEY"] = val
                    return val
    return ""


def run_cmd(cmd: list[str], timeout: float = 5.0) -> str:
    try:
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return (res.stdout or res.stderr).strip()
    except Exception as exc:
        return f"error: {exc}"


def get_niri_context() -> dict[str, Any]:
    ctx: dict[str, Any] = {"workspaces": [], "windows": [], "shell": {}}
    try:
        ws_raw = run_cmd(["niri", "msg", "-j", "workspaces"])
        if ws_raw.startswith("["):
            ctx["workspaces"] = json.loads(ws_raw)
    except Exception:
        pass
    try:
        win_raw = run_cmd(["niri", "msg", "-j", "windows"])
        if win_raw.startswith("["):
            wins = json.loads(win_raw)
            ctx["windows"] = [
                {
                    "id": w.get("id"),
                    "app_id": w.get("app_id"),
                    "title": (w.get("title") or "")[:60],
                    "workspace_id": w.get("workspace_id"),
                    "focused": w.get("is_focused", False),
                }
                for w in wins[:20]
            ]
    except Exception:
        pass
    try:
        if SHELL_CFG_FILE.exists():
            ctx["shell"] = json.loads(SHELL_CFG_FILE.read_text())
    except Exception:
        pass
    return ctx


def route_model(prompt: str) -> tuple[str, str]:
    p = prompt.lower().strip()
    # Explicit overrides
    if p.startswith(("/pro", "deep:", "pro:")):
        return MODEL_PRO, "Pro"
    if p.startswith(("/fast", "fast:")):
        return MODEL_FAST, "Fast"

    # Tier 3: deep coding, architecture, debugging, math, long prompts
    pro_keywords = (
        "refactor", "debug", "architect", "prove", "algorithm", "optimize",
        "rust", "kernel", "shader", "explain in detail", "compare", "audit",
        "write a script", "implement", "design pattern", "sql", "regex",
    )
    if len(p) > 220 or any(k in p for k in pro_keywords):
        return MODEL_PRO, "Pro"

    # Tier 1: instant system/Niri/launcher/theme commands
    fast_keywords = (
        "open ", "launch ", "start ", "focus ", "switch to ", "theme ",
        "dark mode", "light mode", "paper", "obsidian", "glass", "graphite",
        "midnight", "sand", "volume", "mute", "wifi", "bluetooth", "overview",
        "screenshot", "bar ", "capsules", "menubar", "rings", "edge", "workspace",
    )
    if len(p) < 85 and any(k in p for k in fast_keywords):
        return MODEL_FAST, "Fast"

    # Tier 2: balanced everyday assistant
    return MODEL_BALANCED, "Balanced"


# ==================== SAFE SYSTEM TOOLS ====================

def tool_set_theme(theme: str) -> dict[str, Any]:
    run_cmd([MODEX_CTL, "theme", theme])
    emit({"type": "tool", "icon": "◐", "label": f"Theme: {theme}"})
    return {"ok": True, "theme": theme}


def tool_set_bar_style(style: str) -> dict[str, Any]:
    run_cmd([MODEX_CTL, "layout", style])
    emit({"type": "tool", "icon": "◫", "label": f"Bar: {style}"})
    return {"ok": True, "barStyle": style}


def tool_focus_window(query: str, niri_ctx: dict[str, Any]) -> dict[str, Any]:
    q = query.lower().strip()
    for w in niri_ctx.get("windows", []):
        app = (w.get("app_id") or "").lower()
        title = (w.get("title") or "").lower()
        if q in app or q in title:
            run_cmd(["niri", "msg", "action", "focus-window", "--id", str(w["id"])])
            label = w.get("app_id") or w.get("title") or query
            emit({"type": "tool", "icon": "⚡", "label": f"Focused {label}"})
            return {"ok": True, "focused": label, "id": w["id"]}
    return {"ok": False, "error": f"No open window matching '{query}'"}


def tool_focus_workspace(idx: int) -> dict[str, Any]:
    run_cmd(["niri", "msg", "action", "focus-workspace", str(idx)])
    emit({"type": "tool", "icon": "▤", "label": f"Workspace {idx}"})
    return {"ok": True, "workspace": idx}


def tool_toggle_overview() -> dict[str, Any]:
    run_cmd(["niri", "msg", "action", "toggle-overview"])
    emit({"type": "tool", "icon": "󱂬", "label": "Niri Overview"})
    return {"ok": True}


def tool_screenshot() -> dict[str, Any]:
    run_cmd(["niri", "msg", "action", "screenshot"])
    emit({"type": "tool", "icon": "󰄀", "label": "Screenshot"})
    return {"ok": True}


def tool_launch_app(app_name: str) -> dict[str, Any]:
    parts = shlex.split(app_name)
    if not parts:
        return {"ok": False, "error": "Empty app name"}
    subprocess.Popen(["niri", "msg", "action", "spawn", "--", *parts], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    emit({"type": "tool", "icon": "🚀", "label": f"Launched {parts[0]}"})
    return {"ok": True, "launched": app_name}


def tool_set_volume(percent: int) -> dict[str, Any]:
    pct = max(0, min(100, int(percent)))
    run_cmd(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", f"{pct / 100.0:.2f}"])
    emit({"type": "tool", "icon": "󰕾", "label": f"Volume {pct}%"})
    return {"ok": True, "volume": pct}


def tool_toggle_mute() -> dict[str, Any]:
    run_cmd(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
    emit({"type": "tool", "icon": "󰝟", "label": "Toggled Mute"})
    return {"ok": True}


def tool_set_wifi(enabled: bool) -> dict[str, Any]:
    run_cmd(["nmcli", "radio", "wifi", "on" if enabled else "off"])
    emit({"type": "tool", "icon": "󰤨", "label": f"Wi-Fi {'On' if enabled else 'Off'}"})
    return {"ok": True, "wifi": enabled}


def tool_set_bluetooth(enabled: bool) -> dict[str, Any]:
    run_cmd(["bluetoothctl", "power", "on" if enabled else "off"])
    emit({"type": "tool", "icon": "󰂯", "label": f"Bluetooth {'On' if enabled else 'Off'}"})
    return {"ok": True, "bluetooth": enabled}


TOOLS_SCHEMA = [
    {
        "type": "function",
        "name": "set_theme",
        "description": "Switch the Modex shell and Niri desktop theme live.",
        "parameters": {
            "type": "object",
            "properties": {
                "theme": {
                    "type": "string",
                    "enum": ["obsidian", "glass", "paper", "graphite", "midnight", "sand"],
                }
            },
            "required": ["theme"],
        },
    },
    {
        "type": "function",
        "name": "set_bar_style",
        "description": "Switch the top status bar style.",
        "parameters": {
            "type": "object",
            "properties": {
                "style": {
                    "type": "string",
                    "enum": ["capsules", "edge", "menubar", "rings"],
                }
            },
            "required": ["style"],
        },
    },
    {
        "type": "function",
        "name": "focus_window",
        "description": "Focus an already-open Niri window by matching app_id or title.",
        "parameters": {
            "type": "object",
            "properties": {"query": {"type": "string"}},
            "required": ["query"],
        },
    },
    {
        "type": "function",
        "name": "focus_workspace",
        "description": "Switch to a Niri workspace by 1-based index.",
        "parameters": {
            "type": "object",
            "properties": {"idx": {"type": "integer"}},
            "required": ["idx"],
        },
    },
    {
        "type": "function",
        "name": "launch_app",
        "description": "Launch a Linux desktop application or binary via Niri spawn (e.g. firefox, alacritty, code, nautilus).",
        "parameters": {
            "type": "object",
            "properties": {"app_name": {"type": "string"}},
            "required": ["app_name"],
        },
    },
    {
        "type": "function",
        "name": "toggle_overview",
        "description": "Toggle Niri workspace overview mode.",
        "parameters": {"type": "object", "properties": {}},
    },
    {
        "type": "function",
        "name": "take_screenshot",
        "description": "Trigger Niri interactive screenshot.",
        "parameters": {"type": "object", "properties": {}},
    },
    {
        "type": "function",
        "name": "set_volume",
        "description": "Set system audio volume percentage (0-100).",
        "parameters": {
            "type": "object",
            "properties": {"percent": {"type": "integer"}},
            "required": ["percent"],
        },
    },
    {
        "type": "function",
        "name": "toggle_mute",
        "description": "Toggle system audio mute.",
        "parameters": {"type": "object", "properties": {}},
    },
    {
        "type": "function",
        "name": "set_wifi",
        "description": "Enable or disable Wi-Fi.",
        "parameters": {
            "type": "object",
            "properties": {"enabled": {"type": "boolean"}},
            "required": ["enabled"],
        },
    },
    {
        "type": "function",
        "name": "set_bluetooth",
        "description": "Enable or disable Bluetooth.",
        "parameters": {
            "type": "object",
            "properties": {"enabled": {"type": "boolean"}},
            "required": ["enabled"],
        },
    },
    {
        "type": "function",
        "name": "propose_shell_command",
        "description": "Propose an arbitrary shell command for explicit user confirmation before execution. Use this whenever a task needs a bash command not covered by the safe tools.",
        "parameters": {
            "type": "object",
            "properties": {
                "command": {"type": "string"},
                "reason": {"type": "string"},
            },
            "required": ["command", "reason"],
        },
    },
]


def execute_tool(name: str, args: dict[str, Any], niri_ctx: dict[str, Any]) -> tuple[dict[str, Any], bool]:
    if name == "set_theme":
        return tool_set_theme(str(args.get("theme", "obsidian"))), False
    if name == "set_bar_style":
        return tool_set_bar_style(str(args.get("style", "capsules"))), False
    if name == "focus_window":
        return tool_focus_window(str(args.get("query", "")), niri_ctx), False
    if name == "focus_workspace":
        return tool_focus_workspace(int(args.get("idx", 1))), False
    if name == "launch_app":
        return tool_launch_app(str(args.get("app_name", ""))), False
    if name == "toggle_overview":
        return tool_toggle_overview(), False
    if name == "take_screenshot":
        return tool_screenshot(), False
    if name == "set_volume":
        return tool_set_volume(int(args.get("percent", 50))), False
    if name == "toggle_mute":
        return tool_toggle_mute(), False
    if name == "set_wifi":
        return tool_set_wifi(bool(args.get("enabled", True))), False
    if name == "set_bluetooth":
        return tool_set_bluetooth(bool(args.get("enabled", True))), False
    if name == "propose_shell_command":
        emit({
            "type": "confirm",
            "command": str(args.get("command", "")),
            "reason": str(args.get("reason", "Confirm command")),
        })
        return {"ok": True, "awaiting_user_confirmation": True}, True
    return {"ok": False, "error": f"Unknown tool: {name}"}, False


def try_local_fastpath(prompt: str, niri_ctx: dict[str, Any]) -> bool:
    """Instant zero-latency local execution for simple direct desktop commands."""
    p = prompt.strip()
    low = p.lower()

    m_theme = re.fullmatch(r"(?:theme|switch to|use)\s+(obsidian|glass|paper|graphite|midnight|sand)", low)
    if m_theme:
        emit({"type": "route", "model": "local-fastpath", "tier": "Fast"})
        tool_set_theme(m_theme.group(1))
        emit({"type": "response", "text": f"Switched theme to {m_theme.group(1)}."})
        return True

    m_bar = re.fullmatch(r"(?:bar|bar style|layout)\s+(capsules|edge|menubar|rings)", low)
    if m_bar:
        emit({"type": "route", "model": "local-fastpath", "tier": "Fast"})
        tool_set_bar_style(m_bar.group(1))
        emit({"type": "response", "text": f"Switched bar style to {m_bar.group(1)}."})
        return True

    m_vol = re.fullmatch(r"(?:vol|volume)\s+(\d{1,3})%?", low)
    if m_vol:
        emit({"type": "route", "model": "local-fastpath", "tier": "Fast"})
        tool_set_volume(int(m_vol.group(1)))
        emit({"type": "response", "text": f"Volume set to {m_vol.group(1)}%."})
        return True

    if low in ("overview", "niri overview"):
        emit({"type": "route", "model": "local-fastpath", "tier": "Fast"})
        tool_toggle_overview()
        emit({"type": "response", "text": "Toggled Niri overview."})
        return True

    m_open = re.fullmatch(r"(?:open|launch)\s+([a-zA-Z0-9._-]+)", low)
    if m_open:
        emit({"type": "route", "model": "local-fastpath", "tier": "Fast"})
        tool_launch_app(m_open.group(1))
        emit({"type": "response", "text": f"Launched {m_open.group(1)}."})
        return True

    return False


def main() -> None:
    prompt = " ".join(sys.argv[1:]).strip()
    if not prompt:
        emit({"type": "error", "text": "Empty prompt."})
        return

    niri_ctx = get_niri_context()

    # 1. Instant local fast-path for ultra-simple commands (works even offline!)
    if try_local_fastpath(prompt, niri_ctx):
        return

    # 2. Route to the optimal Gemini model tier
    model, tier = route_model(prompt)
    emit({"type": "route", "model": model, "tier": tier})

    api_key = load_api_key()
    if not api_key:
        emit({
            "type": "response",
            "text": (
                f"Routed to {model} ({tier}), but GEMINI_API_KEY is not set yet.\n"
                f"Add GEMINI_API_KEY=your_key to ~/.config/modex/ai.env to enable full Gemini cloud reasoning & tool calling."
            ),
        })
        return

    # Strip optional routing prefix
    clean_prompt = re.sub(r"^(/pro|/fast|deep:|pro:|fast:)\s*", "", prompt, flags=re.I).strip()

    from google import genai

    client = genai.Client(api_key=api_key)
    system_instruction = (
        "You are Modex AI, a sleek, concise, Siri-like Arch Linux + Niri desktop companion. "
        "Keep answers crisp (1-4 short sentences unless code/detail is requested). "
        "Use the provided tools directly for Niri windows, workspaces, launching apps, themes, bar styles, volume, Wi-Fi, and Bluetooth. "
        "For any arbitrary bash command, call propose_shell_command so the user can confirm in the notch.\n"
        f"Live Desktop Context: {json.dumps(niri_ctx)}"
    )

    try:
        interaction = client.interactions.create(
            model=model,
            input=clean_prompt,
            tools=TOOLS_SCHEMA,
            system_instruction=system_instruction,
        )

        # Tool-calling loop (max 4 hops)
        for _ in range(4):
            steps = getattr(interaction, "steps", None) or []
            calls = [s for s in steps if getattr(s, "type", None) == "function_call"]
            if not calls:
                break

            results_input = []
            stop_for_confirm = False
            for call in calls:
                fn_name = getattr(call, "name", "")
                fn_args = getattr(call, "arguments", None) or {}
                if isinstance(fn_args, str):
                    try:
                        fn_args = json.loads(fn_args)
                    except Exception:
                        fn_args = {}
                res, awaiting_confirm = execute_tool(fn_name, fn_args, niri_ctx)
                if awaiting_confirm:
                    stop_for_confirm = True
                results_input.append({
                    "type": "function_result",
                    "name": fn_name,
                    "call_id": getattr(call, "id", ""),
                    "result": [{"type": "text", "text": json.dumps(res)}],
                })

            if stop_for_confirm:
                return

            interaction = client.interactions.create(
                model=model,
                previous_interaction_id=interaction.id,
                tools=TOOLS_SCHEMA,
                system_instruction=system_instruction,
                input=results_input,
            )

        out = (getattr(interaction, "output_text", None) or "").strip()
        emit({"type": "response", "text": out if out else "Done."})
    except Exception as exc:
        emit({"type": "error", "text": f"Gemini API error: {exc}"})


if __name__ == "__main__":
    main()
