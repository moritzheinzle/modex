import QtQuick
import "../../core"
import "../../services"
import ".."

// Several widgets stacked directly on the surface, 24 apart. Data is already validated by AiService. The answer body scrolls.
Column {
    id: s
    property var model: AiService.widgets
    property real maxH: 0                 // kept for callers; the body scrolls
    spacing: Theme.sp(24)
    Repeater { model: s.model
        Loader { required property var modelData; width: s.width
            sourceComponent: ({ weather: weather, timer: timer, math: math, system: system, card: card, list: listW, files: filesW, sources: sourcesW, feed: feedW, spotify: spotifyW })[modelData.kind] || card
            onLoaded: if (item) item.wd = modelData.data
        } }
    Component { id: weather; WeatherWidget { } }
    Component { id: timer; TimerWidget { } }
    Component { id: math; MathWidget { } }
    Component { id: system; SystemWidget { } }
    Component { id: card; CardWidget { } }
    Component { id: listW; ListWidget { } }
    Component { id: filesW; FilesWidget { } }
    Component { id: sourcesW; SourcesWidget { } }
    Component { id: feedW; FeedWidget { } }
    Component { id: spotifyW; SpotifyWidget { } }
}
