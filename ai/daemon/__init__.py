"""Persistent local user daemon (`modex-ai-daemon`) for Modex AI."""

from daemon.client import is_running, run_via_daemon, socket_path
from daemon.scheduler import BackgroundScheduler, ScheduledJob
from daemon.server import ModexDaemonServer, serve_forever

__all__ = [
    "BackgroundScheduler",
    "ModexDaemonServer",
    "ScheduledJob",
    "is_running",
    "run_via_daemon",
    "serve_forever",
    "socket_path",
]
