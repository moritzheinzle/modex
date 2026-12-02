"""Loopback-only Ollama HTTP client for Modex AI.

Supports:
- Chat / routing / trivial single-step tool calls via `gemma4:e4b` (default)
- Local text embeddings via `nomic-embed-text` (`/api/embed`, pure stdlib HTTP)
- Model liveness, installation checks, and warming

Security: only `http://` to a loopback address (`127.0.0.1`, `localhost`, `::1`) is accepted;
no `*cloud` model names; no HTTP proxy or redirects.
"""

from __future__ import annotations

import contextlib
import http.client
import ipaddress
import json
import os
import re
import socket
import threading
import time
from dataclasses import dataclass
from typing import Any, Callable, Iterator
from urllib.parse import urlsplit

DEFAULT_MODEL = "gemma4:e4b"
DEFAULT_EMBED_MODEL = "nomic-embed-text"
DEFAULT_URL = "http://127.0.0.1:11435"
KEEP_ALIVE = "15m"
NUM_CTX = 4096

CONNECT_TIMEOUT = 0.5
EMBED_TIMEOUT = 10.0
WARM_TIMEOUT = 90.0
MAX_EMBED_TEXTS = 64
MAX_EMBED_CHARS = 4000


class LocalError(Exception):
    """Raised when the local Ollama server is unreachable, slow, or returns bad data."""


@dataclass(frozen=True)
class OllamaSettings:
    host: str
    port: int
    model: str
    embed_model: str = DEFAULT_EMBED_MODEL


def _loopback_host(host: str) -> str | None:
    if host == "localhost":
        return "127.0.0.1"
    try:
        ip = ipaddress.ip_address(host)
    except ValueError:
        return None
    return host if ip.is_loopback and "%" not in host else None


def _valid_model_name(name: Any) -> str | None:
    if not isinstance(name, str) or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._:/-]{0,99}", name):
        return None
    if re.search(r"[:-]cloud$", name, re.I):
        return None
    return name


def check_settings(cfg: dict[str, Any] | None) -> tuple[OllamaSettings | None, str]:
    """Return `(OllamaSettings, "")` when local Ollama may be used, else `(None, reason)`."""
    if os.environ.get("MODEX_AI_LOCAL") == "0":
        return None, "disabled by MODEX_AI_LOCAL=0"
    ai = cfg.get("ai") if isinstance(cfg, dict) else None
    raw = ai.get("local") if isinstance(ai, dict) else None
    local = raw if isinstance(raw, dict) else {}
    if local.get("enabled", True) is not True:
        return None, "disabled in shell.json (ai.local.enabled)"
    model = _valid_model_name(local.get("model", DEFAULT_MODEL))
    if not model:
        return None, "ai.local.model is invalid or is a cloud model"
    embed_model = _valid_model_name(local.get("embedModel", DEFAULT_EMBED_MODEL))
    if not embed_model:
        embed_model = DEFAULT_EMBED_MODEL
    url = local.get("url", DEFAULT_URL)
    try:
        u = urlsplit(url if isinstance(url, str) else "")
        port = u.port or 11434
        host = _loopback_host(u.hostname or "")
    except ValueError:
        return None, "ai.local.url is not a valid address"
    if u.scheme != "http" or not host or u.username or u.password or u.path not in ("", "/") or u.query:
        return None, "ai.local.url must be http://<loopback address>:<port>"
    return OllamaSettings(host=host, port=port, model=model, embed_model=embed_model), ""


def settings(cfg: dict[str, Any] | None) -> OllamaSettings | None:
    return check_settings(cfg)[0]


def embed_settings(cfg: dict[str, Any] | None) -> OllamaSettings | None:
    """Return OllamaSettings configured with the embedding model, or None if local AI is off."""
    return settings(cfg)


@contextlib.contextmanager
def _request(
    s: OllamaSettings, method: str, path: str, body: Any, deadline: float
) -> Iterator[tuple[http.client.HTTPResponse, Callable[[float], None]]]:
    conn = http.client.HTTPConnection(s.host, s.port, timeout=CONNECT_TIMEOUT)
    timer: list[threading.Timer] = []
    try:
        conn.connect()
        if conn.sock is not None:
            conn.sock.settimeout(max(0.2, deadline - time.monotonic()))

        def cut() -> None:
            with contextlib.suppress(OSError):
                if conn.sock is not None:
                    conn.sock.shutdown(socket.SHUT_RDWR)
            with contextlib.suppress(OSError):
                conn.close()

        def rearm(until: float) -> None:
            if timer:
                timer.pop().cancel()
            t = threading.Timer(max(0.05, until - time.monotonic()), cut)
            t.daemon = True
            t.start()
            timer.append(t)

        rearm(deadline)
        data = None if body is None else json.dumps(body).encode("utf-8")
        headers = {"Content-Type": "application/json"} if data is not None else {}
        conn.request(method, path, body=data, headers=headers)
        resp = conn.getresponse()
        if resp.status != 200:
            raise LocalError(f"HTTP {resp.status}")
        yield resp, rearm
    except LocalError:
        raise
    except (OSError, http.client.HTTPException, ValueError) as exc:
        raise LocalError(str(exc)) from exc
    finally:
        if timer:
            timer.pop().cancel()
        with contextlib.suppress(OSError):
            conn.close()


def get_json(s: OllamaSettings, path: str, timeout: float = 2.0) -> dict[str, Any]:
    with _request(s, "GET", path, None, time.monotonic() + timeout) as (resp, _):
        raw = resp.read(2 * 1024 * 1024)
    try:
        data = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise LocalError("bad JSON from Ollama") from exc
    if not isinstance(data, dict):
        raise LocalError("unexpected JSON root from Ollama")
    return data


def post_json(s: OllamaSettings, path: str, body: dict[str, Any], timeout: float = EMBED_TIMEOUT) -> dict[str, Any]:
    with _request(s, "POST", path, body, time.monotonic() + timeout) as (resp, _):
        raw = resp.read(8 * 1024 * 1024)
    try:
        data = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise LocalError("bad JSON from Ollama") from exc
    if not isinstance(data, dict):
        raise LocalError("unexpected JSON root from Ollama")
    return data


def _model_matches(entry_name: str, wanted: str) -> bool:
    return entry_name == wanted or entry_name.split(":", 1)[0] == wanted


def is_loaded(s: OllamaSettings, model: str | None = None) -> bool:
    wanted = model or s.model
    try:
        models_list = get_json(s, "/api/ps", timeout=1.5).get("models") or []
    except LocalError:
        return False
    return any(isinstance(m, dict) and _model_matches(str(m.get("name", "")), wanted) for m in models_list)


def is_installed(s: OllamaSettings, model: str | None = None) -> bool:
    wanted = model or s.model
    try:
        models_list = get_json(s, "/api/tags", timeout=1.5).get("models") or []
    except LocalError:
        return False
    return any(isinstance(m, dict) and _model_matches(str(m.get("name", "")), wanted) for m in models_list)


def warm(s: OllamaSettings, model: str | None = None, timeout: float = WARM_TIMEOUT) -> bool:
    """Pre-load a model into Ollama memory without generating tokens."""
    target = model or s.model
    try:
        post_json(
            s,
            "/api/chat",
            {"model": target, "messages": [], "keep_alive": KEEP_ALIVE, "options": {"num_ctx": NUM_CTX}},
            timeout=timeout,
        )
        return True
    except LocalError:
        return False


def embed(
    s: OllamaSettings,
    texts: list[str],
    model: str | None = None,
    timeout: float = EMBED_TIMEOUT,
) -> list[list[float]]:
    """Compute vector embeddings via Ollama `/api/embed` (loopback-only, pure stdlib).

    Returns a list of float vectors matching the input `texts` order.
    """
    if not texts:
        return []
    cleaned = [str(t)[:MAX_EMBED_CHARS] for t in texts[:MAX_EMBED_TEXTS]]
    target = model or s.embed_model
    resp = post_json(
        s,
        "/api/embed",
        {"model": target, "input": cleaned, "keep_alive": KEEP_ALIVE},
        timeout=timeout,
    )
    vecs = resp.get("embeddings")
    if not isinstance(vecs, list) or len(vecs) != len(cleaned):
        raise LocalError("unexpected embeddings payload from Ollama")
    out: list[list[float]] = []
    for v in vecs:
        if not isinstance(v, list) or not v:
            raise LocalError("empty embedding vector from Ollama")
        out.append([float(x) for x in v])
    return out
