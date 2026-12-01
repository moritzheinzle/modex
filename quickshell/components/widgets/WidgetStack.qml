import QtQuick
import "../../core"
import "../../services"
import ".."

// Several widgets stacked in a scrollable column. Data is already validated by AiService.
Flickable {
    id: s
    property var model: AiService.widgets
    property real maxH: Theme.sp(380)
    implicitHeight: Math.min(maxH, col.implicitHeight)
    contentHeight: col.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    Column { id: col; width: s.width; spacing: Theme.s2
        Repeater { model: s.model
            Loader { required property var modelData; width: col.width
                sourceComponent: ({ weather: weather, timer: timer, math: math, system: system, card: card, list: listW, files: filesW })[modelData.kind] || card
                onLoaded: if (item) item.wd = modelData.data
            } } }
    Component { id: weather; WeatherWidget { } }
    Component { id: timer; TimerWidget { } }
    Component { id: math; MathWidget { } }
    Component { id: system; SystemWidget { } }
    Component { id: card; CardWidget { } }
    Component { id: listW; ListWidget { } }
    Component { id: filesW; FilesWidget { } }
}
