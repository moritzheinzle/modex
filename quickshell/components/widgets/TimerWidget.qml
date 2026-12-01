import QtQuick
import "../../core"
import "../../services"
import ".."

// Timers: a thin ring and large numerals, several at once. The remaining time is always end date minus now.
WidgetBase {
    id: w
    kind: "timer"
    property var wd: ({})
    readonly property var list: wd.timers || []
    readonly property bool single: list.length === 1
    implicitHeight: col.implicitHeight
    Column { id: col; width: parent.width; spacing: Theme.sp(single ? 0 : 8)
        Repeater { model: w.list.slice(0, 4)
            Item { id: row; required property var modelData; width: col.width; height: w.single ? Theme.sp(80) : Theme.sp(40)
                readonly property int secs: { const n = AiService.nowSec; return AiService.timerLeft(modelData); }
                readonly property bool done: modelData.status === "done" || secs <= 0
                Ring { id: ring; width: w.single ? Theme.sp(72) : Theme.sp(32); height: width; anchors.verticalCenter: parent.verticalCenter
                    thickness: Theme.sp(2); track: w.hair; value: row.done ? 1 : row.secs / modelData.durationSec
                    color: row.done ? Theme.good : Theme.accent; animate: false }
                Column { x: ring.width + Theme.sp(w.single ? 24 : 16); anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - Theme.sp(40)
                    Label { width: parent.width; text: row.done ? "Time is up" : AiService.fmtLeft(row.secs); font.pixelSize: w.single ? w.fsHero : Theme.sp(22); font.weight: Font.Light
                        color: row.done ? Theme.good : Theme.text; elide: Text.ElideNone }
                    Label { width: parent.width; visible: text !== ""; text: (modelData.label !== "" ? modelData.label + "  ·  " : "") + Math.round(modelData.durationSec / 60 * 10) / 10 + " min"; color: Theme.muted; font.pixelSize: w.fsLabel } }
                Item { id: xb; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: Theme.sp(32); height: width
                    opacity: w.hovered ? (xm.containsMouse ? 1 : 0.6) : 0
                    Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 140 } }
                    Icon { anchors.centerIn: parent; name: "close"; size: Theme.sp(14); color: Theme.muted; check: "box" }
                    MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: xb.opacity > 0.3; onClicked: AiService.removeTimer(row.modelData.id) } }
            } }
    }
}
