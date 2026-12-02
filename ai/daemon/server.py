"""Persistent local Unix socket daemon (`modex-ai-daemon`) for Modex AI.

Listens on `$XDG_RUNTIME_DIR/modex/ai.sock` (0600 permissions) and handles:
- `run`: executes a `modex_ai` turn in-process with warm imports and streams NDJSON lines back
- `ping`: liveness check
- `status`: daemon uptime, PID, socket path, and background scheduler status
- `shutdown`: clean graceful shutdown

Also owns the `BackgroundScheduler` for hourly API feed polling (Phase 4/5) and
async post-turn memory extraction/consolidation (Phase 3).
"""

from __future__ import annotations

import contextlib
import io
import json
import os
import signal
import socket
import socketserver
import sys
import threading
import time
from pathlib import Path
from typing import Any, Callable

from daemon.client import MAX_LINE_BYTES, socket_path
from daemon.scheduler import BackgroundScheduler


class _LineStreamWriter(io.TextIOBase):
    """Forwards every complete line written to stdout directly to the Unix socket client."""

    def __init__(self, send_fn: Callable[[bytes], None]) -> None:
        self._send = send_fn
        self._buf = ""

    def write(self, s: str) -> int:
        if not s:
            return 0
        self._buf += s
        while "\n" in self._buf:
            line, self._buf = self._buf.split("\n", 1)
            if line:
                self._send((line + "\n").encode("utf-8", errors="replace"))
        return len(s)

    def flush(self) -> None:
        if self._buf:
            self._send((self._buf + "\n").encode("utf-8", errors="replace"))
            self._buf = ""


class _DaemonRequestHandler(socketserver.StreamRequestHandler):
    def _send_obj(self, obj: dict[str, Any]) -> None:
        data = (json.dumps(obj, ensure_ascii=False) + "\n").encode("utf-8")
        self.wfile.write(data)
        self.wfile.flush()

    def _send_raw(self, data: bytes) -> None:
        self.wfile.write(data)
        self.wfile.flush()

    def handle(self) -> None:
        srv: ModexDaemonServer = self.server  # type: ignore[assignment]
        raw = self.rfile.readline(MAX_LINE_BYTES)
        if not raw:
            return
        try:
            req = json.loads(raw.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            self._send_obj({"type": "error", "text": "Invalid daemon request JSON"})
            self._send_obj({"type": "_exit", "code": 2})
            return
        if not isinstance(req, dict):
            self._send_obj({"type": "error", "text": "Invalid daemon request"})
            self._send_obj({"type": "_exit", "code": 2})
            return

        op = req.get("op")
        if op == "ping":
            self._send_obj({"type": "pong", "pid": os.getpid(), "uptimeSec": int(time.monotonic() - srv.started_at)})
            self._send_obj({"type": "_exit", "code": 0})
            return

        if op == "status":
            self._send_obj({
                "type": "daemon_status",
                "pid": os.getpid(),
                "socket": str(srv.sock_path),
                "uptimeSec": int(time.monotonic() - srv.started_at),
                "turnsHandled": srv.turns_handled,
                "scheduler": srv.scheduler.status(),
            })
            self._send_obj({"type": "_exit", "code": 0})
            return

        if op == "shutdown":
            self._send_obj({"type": "daemon_shutdown", "ok": True})
            self._send_obj({"type": "_exit", "code": 0})
            threading.Thread(target=srv.shutdown, daemon=True).start()
            return

        if op == "run":
            argv = req.get("argv")
            if not isinstance(argv, list) or not all(isinstance(x, str) for x in argv):
                self._send_obj({"type": "error", "text": "Daemon run requires string argv list"})
                self._send_obj({"type": "_exit", "code": 2})
                return
            stdin_val = req.get("stdin")
            stdin_stream = io.StringIO(stdin_val) if isinstance(stdin_val, str) else io.StringIO("")
            code = srv.execute_turn(argv, stdin_stream, self._send_raw)
            self._send_obj({"type": "_exit", "code": code})
            return

        self._send_obj({"type": "error", "text": f"Unknown daemon op: {op}"})
        self._send_obj({"type": "_exit", "code": 2})


class ModexDaemonServer(socketserver.ThreadingMixIn, socketserver.UnixStreamServer):
    daemon_threads = True
    allow_reuse_address = True

    def __init__(
        self,
        sock_path: Path,
        runner: Callable[[list[str], io.StringIO], int],
        *,
        scheduler: BackgroundScheduler | None = None,
        on_turn_finished: Callable[[list[str], int], None] | None = None,
    ) -> None:
        self.sock_path = sock_path
        self._runner = runner
        self._on_turn_finished = on_turn_finished
        self._turn_lock = threading.Lock()
        self.started_at = time.monotonic()
        self.turns_handled = 0
        self.scheduler = scheduler or BackgroundScheduler()

        sock_path.parent.mkdir(parents=True, exist_ok=True)
        with contextlib.suppress(OSError):
            os.chmod(sock_path.parent, 0o700)
        if sock_path.exists():
            with contextlib.suppress(OSError):
                sock_path.unlink()

        old_umask = os.umask(0o177)
        try:
            super().__init__(str(sock_path), _DaemonRequestHandler)
        finally:
            os.umask(old_umask)
        with contextlib.suppress(OSError):
            os.chmod(sock_path, 0o600)

    def execute_turn(
        self,
        argv: list[str],
        stdin_stream: io.StringIO,
        send_raw: Callable[[bytes], None],
    ) -> int:
        writer = _LineStreamWriter(send_raw)
        with self._turn_lock:
            self.turns_handled += 1
            with contextlib.redirect_stdout(writer):
                try:
                    code = int(self._runner(argv, stdin_stream))
                except SystemExit as exc:
                    code = int(exc.code) if isinstance(exc.code, int) else 1
                except Exception as exc:
                    writer.write(json.dumps({"type": "error", "text": f"Daemon error: {exc}"}) + "\n")
                    code = 1
            writer.flush()
        if self._on_turn_finished is not None:
            self.scheduler.submit_async("post-turn", lambda: self._on_turn_finished(argv, code))
        return code

    def server_close(self) -> None:
        self.scheduler.stop()
        super().server_close()
        with contextlib.suppress(OSError):
            if self.sock_path.exists():
                self.sock_path.unlink()


def serve_forever(
    sock_path: Path | None = None,
    runner: Callable[[list[str], io.StringIO], int] | None = None,
) -> int:
    """Start `modex-ai-daemon` and serve until SIGTERM/SIGINT."""
    p = sock_path or socket_path()
    if p is None:
        sys.stderr.write("modex-ai-daemon: XDG_RUNTIME_DIR or MODEX_AI_SOCKET must be set\n")
        return 2

    if runner is None:
        ai_dir = Path(__file__).resolve().parent.parent
        if str(ai_dir) not in sys.path:
            sys.path.insert(0, str(ai_dir))
        import modex_ai  # noqa: PLC0415

        def _default_runner(argv: list[str], stdin_stream: io.StringIO) -> int:
            return modex_ai.main_inprocess(argv, stdin=stdin_stream)

        runner = _default_runner

    server = ModexDaemonServer(p, runner)
    # Register hourly API feed poller in the daemon background scheduler
    def _poll_hourly_feeds() -> None:
        ai_dir = Path(__file__).resolve().parent.parent
        if str(ai_dir) not in sys.path:
            sys.path.insert(0, str(ai_dir))
        import modex_ai  # noqa: PLC0415
        from feeds import default_feed_manager  # noqa: PLC0415

        cfg = modex_ai.load_shell_cfg()
        default_feed_manager().poll_all(cfg, modex_ai.state_dir(), modex_ai.config_dir(), only_due=True)

    server.scheduler.add_periodic("hourly-feeds", 3600.0, _poll_hourly_feeds, run_immediately=False)
    server.scheduler.start()

    def _handle_sig(_signum: int, _frame: Any) -> None:
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, _handle_sig)
    signal.signal(signal.SIGINT, _handle_sig)
    try:
        server.serve_forever(poll_interval=0.25)
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(serve_forever())
