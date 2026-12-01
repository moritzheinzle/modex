"""Child processes that die with us: own process group, killed on timeout and on SIGTERM."""

from __future__ import annotations

import contextlib
import os
import signal
import subprocess
import threading
from typing import Any

_CHILDREN: set[subprocess.Popen] = set()
_LOCK = threading.Lock()


def kill_all() -> None:
    with _LOCK:
        procs = list(_CHILDREN)
    for p in procs:
        with contextlib.suppress(OSError):
            os.killpg(p.pid, signal.SIGKILL)


def run(argv: list[str], *, input: bytes | None = None, timeout: float = 5.0, env: dict[str, str] | None = None,
        limit_bytes: int | None = None) -> tuple[int, bytes, bytes]:
    """Run argv (no shell). Raises subprocess.TimeoutExpired after killing the whole process group."""
    def _limits() -> None:
        if limit_bytes:
            import resource
            resource.setrlimit(resource.RLIMIT_AS, (limit_bytes, limit_bytes))
        resource_cpu = int(timeout) + 2
        import resource
        resource.setrlimit(resource.RLIMIT_CPU, (resource_cpu, resource_cpu))

    p = subprocess.Popen(argv, stdin=subprocess.PIPE if input is not None else subprocess.DEVNULL,
                         stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env,
                         start_new_session=True, preexec_fn=_limits)
    with _LOCK:
        _CHILDREN.add(p)
    try:
        out, err = p.communicate(input, timeout=timeout)
        return p.returncode, out, err
    except BaseException:
        with contextlib.suppress(OSError):
            os.killpg(p.pid, signal.SIGKILL)
        with contextlib.suppress(Exception):
            p.communicate(timeout=1)
        raise
    finally:
        with _LOCK:
            _CHILDREN.discard(p)
