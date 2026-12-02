"""Modex Hourly API Feeds & Live Integrations (all 9 providers)."""

from feeds.arch_pulse import ArchPulseFeedProvider
from feeds.base import FeedManager, FeedProvider, FeedSnapshot, feeds_dir, read_snapshot, write_snapshot
from feeds.calendar_feed import CalendarFeedProvider
from feeds.email_feed import EmailFeedProvider
from feeds.finance import FinanceFeedProvider
from feeds.github import GitHubFeedProvider
from feeds.news import NewsFeedProvider
from feeds.spotify import SpotifyFeedProvider, spotify_control
from feeds.transit import TransitFeedProvider
from feeds.weather import WeatherFeedProvider


def default_feed_manager() -> FeedManager:
    return FeedManager([
        WeatherFeedProvider(),
        SpotifyFeedProvider(),
        NewsFeedProvider(),
        FinanceFeedProvider(),
        ArchPulseFeedProvider(),
        CalendarFeedProvider(),
        GitHubFeedProvider(),
        EmailFeedProvider(),
        TransitFeedProvider(),
    ])


__all__ = [
    "ArchPulseFeedProvider",
    "CalendarFeedProvider",
    "EmailFeedProvider",
    "FeedManager",
    "FeedProvider",
    "FeedSnapshot",
    "FinanceFeedProvider",
    "GitHubFeedProvider",
    "NewsFeedProvider",
    "SpotifyFeedProvider",
    "TransitFeedProvider",
    "WeatherFeedProvider",
    "default_feed_manager",
    "feeds_dir",
    "read_snapshot",
    "spotify_control",
    "write_snapshot",
]
