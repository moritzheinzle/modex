"""Thin Unix domain socket client for `modex-ai-daemon`.

Used by `ai/modex_ai.py` so both Quickshell UIs keep their exact `PROTOCOL.md` NDJSON
CLI interface while benefiting from sub-10ms warm daemon execution whenever the daemon
is running. Falls back transparently to in-process execution when the daemon is off
or when `MODEX_AI_DAEMON=0`.
"""

from __future__ import annotations

import json
import os
import socket
import sys
from pathlib import Path
from typing import Any, Callable


CONNECT_TIMEOUT = 0.35
PING_TIMEOUT = 0.5
READ_TIMEOUT = 180.0
MAX_LINE_BYTES = 1024 * 1024


def socket_path() -> Path | None:
    """Return the daemon Unix socket path, or None if no runtime dir is available."""
    override = os.environ.get("MODEX_AI_SOCKET", "").strip()
    if override:
        return Path(override)
    runtime = os.environ.get("XDG_RUNTIME_DIR", "").strip()
    if not runtime:
        return None
    return Path(runtime) / "modex" / "ai.sock"


def _connect(path: Path, timeout: float = CONNECT_TIMEOUT) -> socket.socket | None:
    if not path.exists():
        return None
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.settimeout(timeout)
    try:
        sock.connect(str(path))
        return sock
    except OSError:
        sock.close()
        return None


def is_running(path: Path | None = None) -> bool:
    """Return True if a healthy `modex-ai-daemon` responds to `ping` on the socket."""
    p = path or socket_path()
    if p is None:
        return False
    sock = _connect(p, timeout=PING_TIMEOUT)
    if sock is None:
        return False
    try:
        sock.settimeout(PING_TIMEOUT)
        sock.sendall(b'{"op":"ping"}\n')
        sock.shutdown(socket.SHUT_WR)
        raw = sock.recv(4096)
        first = raw.split(b"\n", 1)[0]
        if not first:
            return False
        obj = json.loads(first.decode("utf-8"))
        return isinstance(obj, dict) and obj.get("type") == "pong"
    except (OSError, UnicodeDecodeError, json.JSONDecodeError):
        return False
    finally:
        sock.close()


def request_json(op: str, payload: dict[str, Any] | None = None, path: Path | None = None) -> list[dict[str, Any]] | None:
    """Send a control op (`ping`, `status`, `shutdown`) and return parsed JSON lines, or None if unreachable."""
    p = path or socket_path()
    if p is None:
        return None
    sock = _connect(p, timeout=PING_TIMEOUT)
    if sock is None:
        return None
    try:
        sock.settimeout(5.0)
        msg = {"op": op}
        if payload:
            msg.update(payload)
        sock.sendall((json.dumps(msg, ensure_ascii=False) + "\n").encode("utf-8"))
        sock.shutdown(socket.SHUT_WR)
        f = sock.makefile("rb")
        out: list[dict[str, Any]] = []
        for raw in f:
            if len(raw) > MAX_LINE_BYTES:
                continue
            line = raw.decode("utf-8", errors="replace").strip()
            if not line:
                continue
            try:
                obj = json.loads(line)
            except json.JSONDecodeError:
                continue
            if isinstance(obj, dict):
                out.append(obj)
        return out
    except OSError:
        return None
    finally:
        sock.close()


def run_via_daemon(
    argv: list[str],
    *,
    stdin_text: str | None = None,
    on_line: Callable[[str], None] | None = None,
    path: Path | None = None,
) -> int | None:
    """Forward a CLI invocation to `modex-ai-daemon` and stream NDJSON events.

    Returns the integer exit code if handled by the daemon, or `None` if the daemon
    is unavailable (so the caller should fall back to in-process execution).
    """
    if os.environ.get("MODEX_AI_DAEMON") == "0":
        return None
    p = path or socket_path()
    if p is None:
        return None
    sock = _connect(p, timeout=CONNECT_TIMEOUT)
    if sock is None:
        return None
    emit_line = on_line or (lambda s: (sys.stdout.write(s + "\n"), sys.stdout.flush()))
    try:
        sock.settimeout(READ_TIMEOUT)
        req: dict[str, Any] = {"op": "run", "argv": list(argv)}
        if stdin_text is not None:
            req["stdin"] = stdin_text
        sock.sendall((json.dumps(req, ensure_ascii=False) + "\n").encode("utf-8"))
        sock.shutdown(socket.SHUT_WR)

        f = sock.makefile("rb")
        exit_code: int | None = None
        saw_any = False
        for raw in f:
            if len(raw) > MAX_LINE_BYTES:
                continue
            line = raw.decode("utf-8", errors="replace").rstrip("\r\n")
            if not line:
                continue
            saw_any = True
            try:
                obj = json.loads(line)
            except json.JSONDecodeError:
                continue
            if isinstance(obj, dict) and obj.get("type") == "_exit":
                code = obj.get("code", 0)
                exit_code = int(code) if isinstance(code, int) else 0
                break
            emit_line(line)
        if not saw_any:
            return None
        return 0 if exit_code is None else exit_code
    except OSError:
        return None
    finally:
        sock.close()
