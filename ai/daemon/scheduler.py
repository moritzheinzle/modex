"""Lightweight background scheduler for the Modex AI daemon.

Runs:
- Periodic jobs (e.g. hourly feed polling, periodic memory profile consolidation)
- One-shot async tasks (e.g. post-turn local memory extraction)

All jobs run on daemon threads with strict exception isolation so a failing job
never crashes the server or blocks user turns.
"""

from __future__ import annotations

import queue
import threading
import time
from dataclasses import dataclass, field
from typing import Any, Callable


@dataclass
class ScheduledJob:
    name: str
    interval_sec: float
    fn: Callable[[], Any]
    next_run: float = 0.0
    last_run: float = 0.0
    last_ok: bool = True
    last_error: str = ""
    runs: int = 0


class BackgroundScheduler:
    """Thread-safe periodic + async task runner."""

    def __init__(self, tick_sec: float = 1.0) -> None:
        self._tick_sec = max(0.05, tick_sec)
        self._lock = threading.Lock()
        self._jobs: dict[str, ScheduledJob] = {}
        self._stop = threading.Event()
        self._async_q: queue.Queue[tuple[str, Callable[[], Any]]] = queue.Queue(maxsize=128)
        self._loop_thread: threading.Thread | None = None
        self._worker_thread: threading.Thread | None = None
        self._async_completed: int = 0
        self._async_failed: int = 0

    def add_periodic(
        self,
        name: str,
        interval_sec: float,
        fn: Callable[[], Any],
        *,
        run_immediately: bool = False,
    ) -> None:
        now = time.monotonic()
        with self._lock:
            self._jobs[name] = ScheduledJob(
                name=name,
                interval_sec=max(1.0, float(interval_sec)),
                fn=fn,
                next_run=now if run_immediately else now + max(1.0, float(interval_sec)),
            )

    def submit_async(self, name: str, fn: Callable[[], Any]) -> bool:
        """Enqueue a fire-and-forget async task (e.g. post-turn memory learning)."""
        try:
            self._async_q.put_nowait((name, fn))
            return True
        except queue.Full:
            return False

    def trigger_now(self, name: str) -> bool:
        with self._lock:
            job = self._jobs.get(name)
            if job is None:
                return False
            job.next_run = 0.0
            return True

    def start(self) -> None:
        if self._loop_thread is not None and self._loop_thread.is_alive():
            return
        self._stop.clear()
        self._loop_thread = threading.Thread(target=self._run_periodic_loop, name="modex-sched", daemon=True)
        self._worker_thread = threading.Thread(target=self._run_async_worker, name="modex-async", daemon=True)
        self._loop_thread.start()
        self._worker_thread.start()

    def stop(self, timeout: float = 3.0) -> None:
        self._stop.set()
        if self._loop_thread is not None:
            self._loop_thread.join(timeout=timeout)
        if self._worker_thread is not None:
            self._worker_thread.join(timeout=timeout)

    def _run_periodic_loop(self) -> None:
        while not self._stop.is_set():
            now = time.monotonic()
            due: list[ScheduledJob] = []
            with self._lock:
                for job in self._jobs.values():
                    if now >= job.next_run:
                        due.append(job)
            for job in due:
                if self._stop.is_set():
                    break
                try:
                    job.fn()
                    ok, err = True, ""
                except Exception as exc:
                    ok, err = False, str(exc)[:200]
                done_at = time.monotonic()
                with self._lock:
                    job.last_run = time.time()
                    job.last_ok = ok
                    job.last_error = err
                    job.runs += 1
                    job.next_run = done_at + job.interval_sec
            self._stop.wait(self._tick_sec)

    def _run_async_worker(self) -> None:
        while not self._stop.is_set():
            try:
                _name, fn = self._async_q.get(timeout=0.25)
            except queue.Empty:
                continue
            try:
                fn()
                with self._lock:
                    self._async_completed += 1
            except Exception:
                with self._lock:
                    self._async_failed += 1
            finally:
                self._async_q.task_done()

    def status(self) -> dict[str, Any]:
        with self._lock:
            jobs = {
                name: {
                    "intervalSec": j.interval_sec,
                    "runs": j.runs,
                    "lastRun": j.last_run,
                    "lastOk": j.last_ok,
                    "lastError": j.last_error,
                }
                for name, j in self._jobs.items()
            }
            return {
                "jobs": jobs,
                "asyncPending": self._async_q.qsize(),
                "asyncCompleted": self._async_completed,
                "asyncFailed": self._async_failed,
            }
