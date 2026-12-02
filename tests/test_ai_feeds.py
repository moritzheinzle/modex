"""Phase 4 & 5 tests: all 9 hourly FeedProviders, Verbundlinie OGD TRIAS XML parsing,
Spotify Web API + MPRIS fallback, 0600 credentials, and modex-ctl connect wizard. Offline only."""

import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import json
import stat
import sys
import tempfile
import threading
import time
import unittest
import urllib.request
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "ai"))

import connect  # noqa: E402
from feeds import (  # noqa: E402
    ArchPulseFeedProvider,
    CalendarFeedProvider,
    EmailFeedProvider,
    FinanceFeedProvider,
    GitHubFeedProvider,
    NewsFeedProvider,
    SpotifyFeedProvider,
    TransitFeedProvider,
    WeatherFeedProvider,
    default_feed_manager,
    read_snapshot,
)
from feeds.calendar_feed import parse_ics_events  # noqa: E402
from feeds.credentials import load_env_file, load_oauth_token, save_oauth_token, set_env_values  # noqa: E402
from feeds.news import parse_rss_atom  # noqa: E402
from feeds.spotify import spotify_control  # noqa: E402
from feeds.transit import build_stop_event_request, parse_trias_stop_events  # noqa: E402


SAMPLE_TRIAS_XML = b"""<?xml version="1.0" encoding="UTF-8"?>
<Trias version="1.2" xmlns="http://www.vdv.de/trias">
  <ServiceDelivery>
    <DeliveryPayload>
      <StopEventResponse>
        <StopEventResult>
          <StopEvent>
            <ThisCall>
              <CallAtStop>
                <PlannedBay><Text>B</Text></PlannedBay>
                <ServiceDeparture>
                  <TimetabledTime>2026-12-02T11:30:00Z</TimetabledTime>
                  <EstimatedTime>2026-12-02T11:33:00Z</EstimatedTime>
                </ServiceDeparture>
              </CallAtStop>
            </ThisCall>
            <Service>
              <PublishedLineName><Text>1</Text></PublishedLineName>
              <DestinationText><Text>Eggenberg / UKH</Text></DestinationText>
            </Service>
          </StopEvent>
        </StopEventResult>
      </StopEventResponse>
    </DeliveryPayload>
  </ServiceDelivery>
</Trias>"""

SAMPLE_RSS = b"""<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel>
  <item><title>Arch Linux 6.12 released</title><link>https://archlinux.org/news/1</link><pubDate>Tue, 02 Dec 2026</pubDate></item>
</channel></rss>"""


class FeedsFrameworkTest(unittest.TestCase):
    def test_all_nine_providers_registered_and_dormant_when_unconfigured(self):
        mgr = default_feed_manager()
        ids = {p.id for p in mgr.all_providers()}
        self.assertEqual(ids, {"weather", "spotify", "news", "finance", "arch_pulse", "calendar", "github", "email", "transit"})

        with tempfile.TemporaryDirectory() as td:
            sd, cd = Path(td) / "state", Path(td) / "cfg"
            cd.mkdir()
            for pid in ("spotify", "github", "email", "transit"):
                snap = mgr.poll_one(pid, {}, sd, cd)
                self.assertEqual(snap.status, "unconfigured")
                saved = read_snapshot(sd, pid)
                self.assertEqual(saved["status"], "unconfigured")
                self.assertEqual(stat.S_IMODE((sd / "feeds" / f"{pid}.json").stat().st_mode), 0o600)

    def test_verbundlinie_trias_request_and_parser(self):
        req = build_stop_event_request("at:46:4001:0:1", num_results=5)
        self.assertIn(b"<StopPointRef>at:46:4001:0:1</StopPointRef>", req)
        self.assertIn(b"<IncludeRealtimeData>true</IncludeRealtimeData>", req)

        deps = parse_trias_stop_events(SAMPLE_TRIAS_XML)
        self.assertEqual(len(deps), 1)
        self.assertEqual(deps[0]["line"], "1")
        self.assertEqual(deps[0]["destination"], "Eggenberg / UKH")
        self.assertEqual(deps[0]["delayMin"], 3)
        self.assertEqual(deps[0]["platform"], "B")
        self.assertTrue(deps[0]["realtime"])

        with tempfile.TemporaryDirectory() as td:
            sd, cd = Path(td) / "state", Path(td) / "cfg"
            prov = TransitFeedProvider()
            cfg = {"ai": {"feeds": {"transit": {"stopRef": "at:46:4001:0:1", "stopName": "Graz Jakominiplatz"}}}}
            with mock.patch.object(prov, "_post_trias", return_value=SAMPLE_TRIAS_XML):
                snap = prov.poll(cfg, sd, cd)
            self.assertEqual(snap.status, "ok")
            self.assertIn("Graz Jakominiplatz", snap.summary)
            self.assertIn("Eggenberg / UKH", snap.summary)
            self.assertIn("(+3m)", snap.summary)

    def test_rss_ics_weather_finance_arch_github_email(self):
        items = parse_rss_atom(SAMPLE_RSS, "Arch News")
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]["title"], "Arch Linux 6.12 released")

        ics = "BEGIN:VEVENT\nSUMMARY:Dentist\nDTSTART:20261202T140000Z\nLOCATION:Graz\nEND:VEVENT"
        evs = parse_ics_events(ics)
        self.assertEqual(evs[0]["title"], "Dentist")

        with tempfile.TemporaryDirectory() as td:
            sd, cd = Path(td) / "state", Path(td) / "cfg"
            cd.mkdir()

            # Weather + Air Quality
            wp = WeatherFeedProvider()
            with mock.patch("widgets_tools.get_weather", return_value={"ok": True, "location": "Graz", "tempC": 11.2, "condition": "Clear", "lat": 47.07, "lon": 15.44}), \
                 mock.patch.object(wp, "_fetch_air_quality", return_value={"aqi": 18, "uvIndex": 2.1}):
                wsnap = wp.poll({}, sd, cd)
            self.assertEqual(wsnap.status, "ok")
            self.assertIn("AQI 18", wsnap.summary)

            # Finance
            fp = FinanceFeedProvider()
            with mock.patch.object(fp, "_fetch_fx", return_value={"USD": 1.08}), \
                 mock.patch.object(fp, "_fetch_crypto", return_value=[{"id": "bitcoin", "price": 92000.0, "currency": "EUR", "change24hPct": 2.4}]):
                fsnap = fp.poll({}, sd, cd)
            self.assertEqual(fsnap.status, "ok")
            self.assertIn("1 EUR=1.08 USD", fsnap.summary)

            # Arch Pulse
            ap = ArchPulseFeedProvider()
            with mock.patch("feeds.arch_pulse._run_lines", side_effect=[["linux 6.12 -> 6.12.1"], [], [], []]), \
                 mock.patch("netsafe.fetch_page", return_value=("https://archlinux.org/feeds/news/", "application/xml", SAMPLE_RSS)):
                asnap = ap.poll({}, sd, cd)
            self.assertEqual(asnap.status, "ok")
            self.assertEqual(asnap.data["totalUpdates"], 1)

            # GitHub (tainted!)
            set_env_values(cd, {"GITHUB_TOKEN": "ghp_fake_token_123"})
            gp = GitHubFeedProvider()
            with mock.patch.object(gp, "_get", side_effect=[
                [{"repository": {"full_name": "mo/modex"}, "subject": {"title": "Fix IPC", "type": "PullRequest"}, "reason": "mention"}],
                [],
            ]):
                gsnap = gp.poll({}, sd, cd)
            self.assertEqual(gsnap.status, "ok")
            self.assertTrue(gsnap.tainted)
            self.assertEqual(gsnap.data["unreadCount"], 1)

    def test_spotify_web_api_and_mpris_fallback(self):
        with tempfile.TemporaryDirectory() as td:
            cd = Path(td) / "cfg"
            cd.mkdir()
            # Without OAuth token -> falls back to MPRIS
            with mock.patch("feeds.spotify._mpris_fallback", return_value={"ok": True, "action": "play-pause", "source": "mpris"}):
                r = spotify_control(cd, "play-pause")
            self.assertEqual(r["source"], "mpris")

            # With valid OAuth token -> calls Web API
            save_oauth_token(cd, "spotify", {"access_token": "tok_test", "expires_at": time.time() + 3600})
            self.assertEqual(stat.S_IMODE((cd / "oauth-spotify.json").stat().st_mode), 0o600)
            with mock.patch("feeds.spotify.spotify_request", return_value={"ok": True, "data": {"is_playing": True, "item": {"name": "Blue in Green", "artists": [{"name": "Miles Davis"}], "uri": "spotify:track:123"}}}):
                st = spotify_control(cd, "status")
            self.assertEqual(st["source"], "web_api")
            self.assertEqual(st["title"], "Blue in Green")
            self.assertEqual(st["artist"], "Miles Davis")

    def test_connect_wizard_github_email_and_spotify_oauth(self):
        with tempfile.TemporaryDirectory() as td:
            cd = Path(td) / "cfg"
            self.assertEqual(connect.connect_github(cd, prompt_fn=lambda _: "ghp_secret_abc"), 0)
            self.assertEqual(stat.S_IMODE((cd / "ai.env").stat().st_mode), 0o600)
            self.assertEqual(load_env_file(cd)["GITHUB_TOKEN"], "ghp_secret_abc")

            answers = iter(["imap.example.com", "993", "me@example.com"])
            self.assertEqual(connect.connect_email(cd, input_fn=lambda _: next(answers), secret_fn=lambda _: "app_pw"), 0)
            self.assertEqual(load_env_file(cd)["EMAIL_IMAP_HOST"], "imap.example.com")

            # Loopback OAuth callback test for Spotify
            def fake_browser(url: str) -> None:
                parsed = urllib.parse.urlsplit(url)
                qs = urllib.parse.parse_qs(parsed.query)
                cb = qs["redirect_uri"][0]
                st = qs["state"][0]
                threading.Thread(
                    target=lambda: urllib.request.urlopen(f"{cb}?code=auth_code_1&state={st}", timeout=3).read(),
                    daemon=True,
                ).start()

            rc = connect.connect_spotify(
                cd,
                input_fn=lambda _: "client_id_xyz",
                open_url=fake_browser,
                token_exchange=lambda form: {"access_token": "sp_acc", "refresh_token": "sp_ref", "expires_in": 3600},
                port=0,
                timeout=5.0,
            )
            self.assertEqual(rc, 0)
            tok = load_oauth_token(cd, "spotify")
            self.assertEqual(tok["access_token"], "sp_acc")
            self.assertEqual(tok["refresh_token"], "sp_ref")


if __name__ == "__main__":
    unittest.main()
