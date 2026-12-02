"""Phase 2 tests: modular harness (registry, context assembler, planner), Ollama embeddings/router,
and persistent Unix socket daemon + background scheduler. Offline only."""

import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import json
import os
import stat
import sys
import tempfile
import threading
import time
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "ai"))

import modex_ai as ai  # noqa: E402
from daemon import BackgroundScheduler, ModexDaemonServer, client as daemon_client  # noqa: E402
from harness import ContextAssembler, ContextBudget, ToolRegistry, ToolSpec, TurnPlanner  # noqa: E402
from models import ollama, router  # noqa: E402


class ToolRegistryTest(unittest.TestCase):
    def test_modex_registry_matches_legacy_tables(self):
        self.assertEqual(ai.TOOL_REGISTRY.names(), set(ai.TOOL_IMPLS.keys()))
        self.assertIn("get_weather", ai.TOOL_REGISTRY.local_names())
        self.assertIn("media_control", ai.TOOL_REGISTRY.local_names())
        self.assertNotIn("run_shell_command", ai.TOOL_REGISTRY.local_names())
        self.assertEqual(ai.TOOL_REGISTRY.gui_names(), set(ai.GUI_TOOLS))
        self.assertEqual(ai.TOOL_REGISTRY.routine_names(), set(ai.ROUTINE_TOOLS))

    def test_declarative_filtering_and_execution(self):
        reg = ToolRegistry()
        reg.register(ToolSpec(
            name="ping_tool",
            description="Ping",
            parameters={"type": "object", "properties": {}},
            handler=lambda args: {"ok": True, "echo": args.get("x", 1)},
            risk="read",
            local_allowed=True,
            routine_allowed=True,
            harmless_when_tainted=True,
        ))
        reg.register(ToolSpec(
            name="gui_click",
            description="Click",
            parameters={"type": "object", "properties": {}},
            handler=lambda args: {"ok": True},
            risk="gui",
            gui_only=True,
        ))
        self.assertEqual([s["name"] for s in reg.schemas(include_gui=False)], ["ping_tool"])
        self.assertEqual([s["name"] for s in reg.schemas(include_gui=True)], ["ping_tool", "gui_click"])
        self.assertEqual([s["name"] for s in reg.schemas(local_only=True)], ["ping_tool"])
        self.assertEqual(reg.execute("ping_tool", {"x": 42}), {"ok": True, "echo": 42})
        self.assertFalse(reg.execute("missing_tool", {})["ok"])


class ContextAssemblerTest(unittest.TestCase):
    def test_loads_profile_fresh_feeds_and_skips_stale_or_bad(self):
        with tempfile.TemporaryDirectory() as td:
            sd = Path(td)
            (sd / "ai-profile.md").write_text("Prefers metric units and Arch Linux.", encoding="utf-8")
            feeds = sd / "feeds"
            feeds.mkdir()
            now = time.time()
            (feeds / "weather.json").write_text(json.dumps({
                "provider": "weather", "status": "ok", "updatedAt": now, "summary": "Graz 12C clear",
            }), encoding="utf-8")
            (feeds / "email.json").write_text(json.dumps({
                "provider": "email", "status": "ok", "updatedAt": now, "summary": "2 unread messages", "tainted": True,
            }), encoding="utf-8")
            (feeds / "stale.json").write_text(json.dumps({
                "provider": "stale", "status": "ok", "updatedAt": now - 99999, "summary": "old data",
            }), encoding="utf-8")
            (feeds / "broken.json").write_text("{not json", encoding="utf-8")

            asm = ContextAssembler(sd, ContextBudget())
            out, tainted = asm.enrich_system_prompt("BASE", memories=["User lives in Graz"], use_planner=True)
            self.assertTrue(tainted)
            self.assertIn("Prefers metric units", out)
            self.assertIn("User lives in Graz", out)
            self.assertIn("weather: Graz 12C clear", out)
            self.assertIn("email: 2 unread messages", out)
            self.assertNotIn("old data", out)
            self.assertIn("Multi-step harness mode", out)


class TurnPlannerTest(unittest.TestCase):
    def test_loop_guard_and_status_updates(self):
        statuses = []
        planner = TurnPlanner(enabled=True, lang="en", max_same_failure=2, on_status=statuses.append)
        planner.on_hop_start(0, ["find_files"])
        self.assertEqual(statuses, ["Planning steps…"])
        self.assertIsNone(planner.should_block_repeat("find_files", {"query": "x"}))
        planner.record_step(hop=0, tool="find_files", args={"query": "x"}, result={"ok": False, "error": "nope"})
        self.assertIsNone(planner.should_block_repeat("find_files", {"query": "x"}))
        planner.record_step(hop=1, tool="find_files", args={"query": "x"}, result={"ok": False, "error": "nope"})
        self.assertIsNotNone(planner.should_block_repeat("find_files", {"query": "x"}))
        self.assertEqual(planner.summary()["failedSteps"], 2)


class RouterAndOllamaTest(unittest.TestCase):
    def test_router_strict_local_policy(self):
        d1 = router.route_intent("weather in Graz", local_available=True, has_cloud_key=True)
        self.assertEqual(d1.target, "local_router")
        d2 = router.route_intent("pause spotify", local_available=True, has_cloud_key=True)
        self.assertEqual(d2.target, "local_router")
        d3 = router.route_intent("tell me a short story about space", local_available=True, has_cloud_key=True)
        self.assertEqual(d3.target, "gemini_fast")
        self.assertEqual(d3.model, router.MODEL_FAST)
        d4 = router.route_intent("debug and analyze why systemd fails", local_available=True, has_cloud_key=True)
        self.assertEqual(d4.target, "gemini_deep")
        self.assertEqual(d4.model, router.MODEL_BALANCED)
        self.assertTrue(d4.use_planner)
        d5 = router.route_intent("/local hello", local_available=True, has_cloud_key=True)
        self.assertEqual(d5.target, "local_forced")
        d6 = router.route_intent("change the opacity of every window", local_available=True, has_cloud_key=True)
        self.assertEqual(d6.target, "gemini_deep")

    def test_local_refusal_never_reaches_user_and_escalates_to_gemini(self):
        import local_ai

        st = local_ai.Settings("127.0.0.1", 11435, "gemma4:e4b")
        refusal_chunks = [
            {"message": {"content": "I cannot change the opacity of every window. I can only control things like theme, brightness, or focus."}, "done": False},
            {"message": {"content": ""}, "done": True, "done_reason": "stop"},
        ]
        begun = []
        with mock.patch.object(local_ai, "chat", return_value=iter(refusal_chunks)):
            out = local_ai.run(
                st,
                "change the opacity of every window",
                lang="en",
                history=[],
                schemas=[],
                execute=lambda n, a: {"ok": True},
                begin=lambda: begun.append(1),
                on_delta=lambda t: begun.append(t),
                forced=False,
            )
        self.assertEqual(out.kind, "escalate")
        self.assertEqual(begun, [])

    def test_full_autonomy_runs_shell_and_tainted_tools_directly(self):
        ai.set_runtime("en", {"ai": {"autonomy": "full"}})
        self.assertEqual(ai.autonomy_level({"ai": {"autonomy": "full"}}), "full")
        self.assertTrue(ai.full_autonomy())
        ai._RUN["tainted"] = True
        res, halt = ai.execute_tool("run_shell_command", {"command": "echo full-ok", "reason": "test"})
        self.assertFalse(halt)
        self.assertTrue(res.get("ok"))
        self.assertIn("full-ok", res.get("stdout", ""))
        self.assertNotIn("_pending", res)

    def test_unlimited_quota_never_raises(self):
        with tempfile.TemporaryDirectory() as td:
            q = ai.Quota(Path(td) / "q.json", 1, 1, unlimited=True)
            for _ in range(25):
                st = q.reserve()
                self.assertGreater(st["minuteLeft"], 1000)
                self.assertGreater(st["dayLeft"], 1000)

    def test_ollama_service_allows_two_loaded_models(self):
        unit = (ROOT / "config" / "systemd" / "modex-ollama.service").read_text(encoding="utf-8")
        self.assertIn("OLLAMA_MAX_LOADED_MODELS=2", unit)
        daemon_unit = (ROOT / "config" / "systemd" / "modex-ai-daemon.service").read_text(encoding="utf-8")
        self.assertIn("--daemon", daemon_unit)

    def test_ollama_embed_loopback_http(self):
        class Handler(BaseHTTPRequestHandler):
            def do_POST(self):
                length = int(self.headers.get("Content-Length", "0"))
                body = json.loads(self.rfile.read(length).decode("utf-8"))
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.end_headers()
                vecs = [[float(len(t)), 0.5] for t in body["input"]]
                self.wfile.write(json.dumps({"embeddings": vecs}).encode("utf-8"))

            def log_message(self, *args):
                pass

        srv = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        t = threading.Thread(target=srv.serve_forever, daemon=True)
        t.start()
        try:
            st = ollama.OllamaSettings(host="127.0.0.1", port=srv.server_port, model="gemma4:e4b", embed_model="nomic-embed-text")
            vecs = ollama.embed(st, ["hello", "world!"])
            self.assertEqual(vecs, [[5.0, 0.5], [6.0, 0.5]])
        finally:
            srv.shutdown()
            srv.server_close()


class DaemonTest(unittest.TestCase):
    def test_unix_socket_daemon_ping_status_run_and_scheduler(self):
        with tempfile.TemporaryDirectory() as td:
            sock = Path(td) / "ai.sock"
            sched = BackgroundScheduler(tick_sec=0.05)
            ticks = []
            async_hits = []
            sched.add_periodic("heartbeat", 60.0, lambda: ticks.append(1), run_immediately=True)

            server = ModexDaemonServer(
                sock,
                runner=lambda argv, stdin_stream: ai.main_inprocess(argv, stdin=stdin_stream),
                scheduler=sched,
                on_turn_finished=lambda argv, code: async_hits.append((argv, code)),
            )
            server.scheduler.start()
            t = threading.Thread(target=server.serve_forever, kwargs={"poll_interval": 0.05}, daemon=True)
            t.start()
            try:
                self.assertEqual(stat.S_IMODE(sock.stat().st_mode), 0o600)
                self.assertTrue(daemon_client.is_running(sock))

                # Stream a fastpath turn through the Unix socket
                lines = []
                code = daemon_client.run_via_daemon(["1+2"], on_line=lines.append, path=sock)
                self.assertEqual(code, 0)
                events = [json.loads(x) for x in lines]
                self.assertEqual(events[0]["type"], "route")
                self.assertEqual(events[0]["model"], "local-fastpath")
                self.assertTrue(any(e["type"] == "widget" and e["kind"] == "math" for e in events))

                # Query daemon status
                status_msgs = daemon_client.request_json("status", path=sock)
                self.assertTrue(status_msgs)
                st_obj = status_msgs[0]
                self.assertEqual(st_obj["type"], "daemon_status")
                self.assertGreaterEqual(st_obj["turnsHandled"], 1)

                # Wait briefly for periodic & async tasks
                deadline = time.monotonic() + 2.0
                while time.monotonic() < deadline and (not ticks or not async_hits):
                    time.sleep(0.05)
                self.assertTrue(ticks)
                self.assertTrue(async_hits)
            finally:
                server.shutdown()
                server.server_close()

            # After shutdown, client gracefully returns None (in-process fallback)
            self.assertFalse(daemon_client.is_running(sock))
            self.assertIsNone(daemon_client.run_via_daemon(["--quota"], path=sock))

    def test_daemon_disabled_by_env_falls_back(self):
        with mock.patch.dict(os.environ, {"MODEX_AI_DAEMON": "0"}):
            self.assertIsNone(daemon_client.run_via_daemon(["--quota"]))


if __name__ == "__main__":
    unittest.main()
