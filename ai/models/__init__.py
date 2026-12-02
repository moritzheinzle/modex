"""Model backends and intent routing for Modex AI (Ollama local + Gemini cloud)."""

from models.ollama import (
    DEFAULT_EMBED_MODEL,
    DEFAULT_MODEL,
    DEFAULT_URL,
    LocalError,
    OllamaSettings,
    check_settings,
    embed,
    embed_settings,
    get_json,
    is_installed,
    is_loaded,
    settings,
    warm,
)
from models.router import (
    LOCAL_DIRECT_TOOLS,
    MODEL_BALANCED,
    MODEL_FAST,
    RouteDecision,
    route_intent,
)

__all__ = [
    "DEFAULT_EMBED_MODEL",
    "DEFAULT_MODEL",
    "DEFAULT_URL",
    "LOCAL_DIRECT_TOOLS",
    "LocalError",
    "MODEL_BALANCED",
    "MODEL_FAST",
    "OllamaSettings",
    "RouteDecision",
    "check_settings",
    "embed",
    "embed_settings",
    "get_json",
    "is_installed",
    "is_loaded",
    "route_intent",
    "settings",
    "warm",
]
