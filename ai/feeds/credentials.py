"""0600 credential & OAuth token management under `$MODEX_CONFIG_DIR`.

Stores:
- Key/value secrets in `$MODEX_CONFIG_DIR/ai.env` (0600, atomic update)
- Per-service OAuth tokens in `$MODEX_CONFIG_DIR/oauth-<service>.json` (0600, atomic write)

Provides PKCE generation and a loopback-only HTTP OAuth callback server for `modex-ctl connect`.
"""

from __future__ import annotations

import base64
import hashlib
import http.server
import json
import os
import secrets
import threading
import time
import urllib.parse
from pathlib import Path
from typing import Any

import state_io


def load_env_file(config_dir: Path) -> dict[str, str]:
    """Read key=value pairs from `$MODEX_CONFIG_DIR/ai.env` (env vars override file values)."""
    out: dict[str, str] = {}
    p = config_dir / "ai.env"
    if p.is_file() and not p.is_symlink():
        try:
            for line in p.read_text(encoding="utf-8", errors="replace").splitlines():
                s = line.strip()
                if not s or s.startswith("#") or "=" not in s:
                    continue
                k, v = s.split("=", 1)
                k = k.strip()
                v = v.strip().strip('"').strip("'")
                if k:
                    out[k] = v
        except OSError:
            pass
    for k, v in os.environ.items():
        if v:
            out[k] = v
    return out


def set_env_values(config_dir: Path, updates: dict[str, str]) -> Path:
    """Atomically update keys in `$MODEX_CONFIG_DIR/ai.env` with mode 0600."""
    config_dir.mkdir(parents=True, exist_ok=True)
    p = config_dir / "ai.env"
    existing_lines: list[str] = []
    if p.is_file() and not p.is_symlink():
        try:
            existing_lines = p.read_text(encoding="utf-8", errors="replace").splitlines()
        except OSError:
            existing_lines = []

    seen: set[str] = set()
    new_lines: list[str] = []
    for line in existing_lines:
        stripped = line.strip()
        if stripped and not stripped.startswith("#") and "=" in stripped:
            k = stripped.split("=", 1)[0].strip()
            if k in updates:
                val = str(updates[k]).replace("\n", "").replace("\r", "")
                new_lines.append(f'{k}="{val}"')
                seen.add(k)
                continue
        new_lines.append(line)
    for k, v in updates.items():
        if k not in seen:
            val = str(v).replace("\n", "").replace("\r", "")
            new_lines.append(f'{k}="{val}"')

    state_io.atomic_write(p, "\n".join(new_lines) + "\n", mode=0o600)
    return p


def token_path(config_dir: Path, service: str) -> Path:
    safe = "".join(c for c in service.lower() if c.isalnum() or c in "-_")
    return config_dir / f"oauth-{safe}.json"


def load_oauth_token(config_dir: Path, service: str) -> dict[str, Any] | None:
    p = token_path(config_dir, service)
    if p.is_symlink() or not p.is_file():
        return None
    try:
        data = json.loads(p.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else None
    except (OSError, json.JSONDecodeError, UnicodeDecodeError):
        return None


def save_oauth_token(config_dir: Path, service: str, token: dict[str, Any]) -> Path:
    config_dir.mkdir(parents=True, exist_ok=True)
    p = token_path(config_dir, service)
    state_io.atomic_write(p, json.dumps(token, ensure_ascii=False, indent=2) + "\n", mode=0o600)
    return p


def generate_pkce() -> tuple[str, str]:
    """Return `(code_verifier, code_challenge_s256)` for OAuth 2.0 PKCE."""
    verifier = base64.urlsafe_b64encode(secrets.token_bytes(48)).decode("ascii").rstrip("=")
    digest = hashlib.sha256(verifier.encode("ascii")).digest()
    challenge = base64.urlsafe_b64encode(digest).decode("ascii").rstrip("=")
    return verifier, challenge


def wait_for_oauth_callback(
    *,
    port: int = 0,
    expected_state: str,
    timeout: float = 180.0,
) -> tuple[str, int, threading.Event, dict[str, str]]:
    """Start a temporary 127.0.0.1 HTTP server to receive one OAuth `code` callback.

    Returns `(redirect_uri, actual_port, done_event, result_dict)`.
    Caller opens the auth URL in a browser, then waits on `done_event.wait(timeout)`.
    """
    done = threading.Event()
    result: dict[str, str] = {}

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self) -> None:  # noqa: N802
            parsed = urllib.parse.urlsplit(self.path)
            qs = urllib.parse.parse_qs(parsed.query)
            st = (qs.get("state") or [""])[0]
            code = (qs.get("code") or [""])[0]
            err = (qs.get("error") or [""])[0]
            if err:
                result["error"] = err
                body = b"<h1>Authorization cancelled or failed. You may close this tab.</h1>"
            elif st != expected_state or not code:
                result["error"] = "state_mismatch"
                body = b"<h1>Invalid OAuth callback state.</h1>"
            else:
                result["code"] = code
                body = b"<h1>Modex connected! You may close this tab.</h1>"
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.end_headers()
            self.wfile.write(body)
            done.set()

        def log_message(self, *args: Any) -> None:
            pass

    srv = http.server.HTTPServer(("127.0.0.1", port), Handler)
    actual_port = srv.server_port

    def _serve() -> None:
        srv.timeout = 0.5
        deadline = time.monotonic() + timeout
        try:
            while not done.is_set() and time.monotonic() < deadline:
                srv.handle_request()
        finally:
            srv.server_close()

    threading.Thread(target=_serve, name="modex-oauth", daemon=True).start()
    return f"http://127.0.0.1:{actual_port}/callback", actual_port, done, result
