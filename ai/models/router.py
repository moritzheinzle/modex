"""Intent routing for Modex AI.

Order of execution:
1. Pure local fastpath (`fastpath.py`, $0, <50ms)
2. Small local Ollama model (`gemma4:e4b`) strictly for:
   - intent routing (`direct_tool` vs `gemini_fast` vs `gemini_deep`)
   - trivial single-step lookups/controls (weather, Spotify play/pause/skip, timers,
     volume/brightness, workspace/window focus, app launch, unit conversion, time, etc.)
3. Cloud Gemini (`gemini-3.5-flash-lite` Fast or `gemini-4-hydrogen` Deep) for all real
   conversation, reasoning, and multi-step tasks.
"""

from __future__ import annotations

import re
from dataclasses import dataclass

MODEL_FAST = "gemini-3.5-flash-lite"
MODEL_BALANCED = "gemini-4-hydrogen"
ALLOWED_MODELS = frozenset({MODEL_FAST, MODEL_BALANCED})

# Trivial single-step lookups and desktop controls allowed for the small local router model.
# Never includes shell execution, pointer/keyboard control, file/clipboard/web reading, or messaging.
LOCAL_DIRECT_TOOLS: frozenset[str] = frozenset({
    "get_weather",
    "media_control",
    "set_timer",
    "list_timers",
    "cancel_timer",
    "set_volume",
    "toggle_mute",
    "set_brightness",
    "focus_window",
    "focus_workspace",
    "toggle_overview",
    "launch_app",
    "todo",
    "convert_units",
    "get_time",
    "set_theme",
    "set_bar_style",
    "set_preset",
    "focus_mode",
})

_REASONING_KEYWORDS = (
    "analyze", "analyse", "compare", "debug", "explain why", "refactor", "design",
    "architecture", "plan ", "write a script", "prove ", "derive ", "optimize",
    "step by step", "step-by-step", "review ", "tradeoff", "trade-off",
    "config", "niri", "opacity", "transparen", "systemd", "fix ", "broken",
    "analysiere", "vergleiche", "warum funktioniert", "erkläre warum", "entwirf",
    "schritt für schritt", "beweise", "optimiere", "reparier", "konfigur",
)

_GUI_RE = re.compile(
    r"(?:"
    r"\b(?:on|in|from|at)\s+(?:my|the)\s+screen\b|\bmy\s+screen\b|\bwhat(?:'s| is)\s+on\s+(?:the\s+)?screen\b|"
    r"\blook\s+at\s+(?:my|the)\s+screen\b|\bscreen\s+shows?\b|"
    r"\b(?:click|double[- ]?click|right[- ]?click|drag|hover)\s+(?:on|at|the|in|to)\b|"
    r"\bmove\s+(?:the\s+)?(?:mouse|cursor|pointer)\b|\bscroll\s+(?:down|up|left|right)\b|"
    r"\btype\s+.+\s+(?:into|in)\b|\bpress\s+(?:ctrl|alt|super|shift|enter|escape|tab)\b|"
    r"\b(?:auf|an)\s+(?:meinem|dem)\s+bildschirm\b|\bwas\s+(?:ist|steht)\s+auf\s+(?:dem|meinem)\s+bildschirm\b|"
    r"\bschirm\s+anschauen\b|\bklick(?:e|en)?\s+(?:auf|an|in)\b|\bdoppelklick\b|\brechtsklick\b|"
    r"\bmaus\s+(?:bewegen|ziehen)\b|\bscrolle?\s+(?:nach|hoch|runter)\b|\btippe\s+.+\s+in\b"
    r")",
    re.I,
)

_LOCAL_PREFIX = re.compile(r"^\s*/local\b\s*", re.I)
_CLOUD_PREFIX = re.compile(r"^\s*/(fast|deep)\b\s*", re.I)

# Short conversational or question-like prompts that are NOT trivial desktop/API controls
# should still be routable by the local router (or escalated directly to Gemini Fast).
_TRIVIAL_HINT_RE = re.compile(
    r"(?:"
    r"\b(?:weather|wetter|forecast|vorhersage|temp(?:erature)?|regen|rain)\b|"
    r"\b(?:play|pause|resume|skip|next|prev(?:ious)?|spotify|music|musik|song|track|titel|wiedergabe)\b|"
    r"\b(?:timer|wecker|alarm|remind(?:er)?|erinner(?:e|ung))\b|"
    r"\b(?:vol(?:ume)?|lautstärke|mute|stumm|brightness|helligkeit)\b|"
    r"\b(?:workspace|arbeitsbereich|focus|fokus|overview|übersicht|open|launch|start(?:e)?|öffne)\b|"
    r"\b(?:theme|design|bar|preset|todo|to-do|aufgabe|convert|umrechn|time\s+in|uhrzeit)\b"
    r")",
    re.I,
)


@dataclass(frozen=True)
class RouteDecision:
    """Routing decision produced before invoking any model."""
    target: str          # "local_router" | "gemini_fast" | "gemini_deep" | "local_forced"
    model: str           # MODEL_FAST | MODEL_BALANCED | local model name
    tier: str            # "Local" | "Fast" | "Balanced"
    reason: str
    use_gui: bool = False
    use_planner: bool = False


def wants_gui(prompt: str) -> bool:
    return bool(_GUI_RE.search(prompt))


def route_cloud_model(prompt: str) -> tuple[str, str, bool]:
    """Choose between Gemini Fast and Gemini Deep. Returns `(model, tier, use_planner)`."""
    p = prompt.strip()
    low = p.lower()
    if low.startswith("/deep "):
        return MODEL_BALANCED, "Balanced", True
    if low.startswith("/fast "):
        return MODEL_FAST, "Fast", False
    if wants_gui(p):
        return MODEL_BALANCED, "Balanced", True
    if len(p) > 400 or any(kw in low for kw in _REASONING_KEYWORDS):
        return MODEL_BALANCED, "Balanced", True
    return MODEL_FAST, "Fast", False


def route_intent(
    prompt: str,
    *,
    local_available: bool,
    has_cloud_key: bool,
    local_model: str = "gemma4:e4b",
    router_only: bool = True,
) -> RouteDecision:
    """Decide whether a prompt goes to the local router/direct-tool tier or directly to Gemini.

    In `router_only=True` mode (the Phase 2 default):
    - Explicit `/local` forces local.
    - Explicit `/fast` or `/deep` skips local.
    - Deep reasoning / GUI / long prompts (>400 chars) skip local and go straight to Gemini Deep
      (with the Plan/Execute/Verify harness enabled).
    - If `local_available` is True and the prompt is short, the local model may inspect it to either
      dispatch a trivial single-step `LOCAL_DIRECT_TOOLS` call OR hand off cleanly to Gemini Fast/Deep.
      (If `has_cloud_key` is False, local handles what it can.)
    """
    p = prompt.strip()
    if _LOCAL_PREFIX.match(p):
        return RouteDecision(
            target="local_forced",
            model=local_model,
            tier="Local",
            reason="explicit /local prefix",
        )
    m_cloud = _CLOUD_PREFIX.match(p)
    if m_cloud:
        kind = m_cloud.group(1).lower()
        if kind == "deep":
            return RouteDecision(
                target="gemini_deep",
                model=MODEL_BALANCED,
                tier="Balanced",
                reason="explicit /deep prefix",
                use_gui=wants_gui(p),
                use_planner=True,
            )
        return RouteDecision(
            target="gemini_fast",
            model=MODEL_FAST,
            tier="Fast",
            reason="explicit /fast prefix",
            use_gui=wants_gui(p),
            use_planner=False,
        )

    cloud_model, cloud_tier, use_planner = route_cloud_model(p)
    gui = wants_gui(p)
    if cloud_model == MODEL_BALANCED:
        return RouteDecision(
            target="gemini_deep",
            model=MODEL_BALANCED,
            tier="Balanced",
            reason="gui/deep reasoning/long prompt",
            use_gui=gui,
            use_planner=use_planner,
        )

    if local_available and (not has_cloud_key or not router_only or _TRIVIAL_HINT_RE.search(p)):
        return RouteDecision(
            target="local_router",
            model=local_model,
            tier="Local",
            reason="local router / trivial control candidate",
            use_gui=False,
            use_planner=False,
        )

    return RouteDecision(
        target="gemini_fast",
        model=MODEL_FAST,
        tier="Fast",
        reason="conversational or non-trivial request -> Gemini Fast",
        use_gui=False,
        use_planner=False,
    )
