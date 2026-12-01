import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../services"
import ".."

// Timers: progress ring plus live countdown, several at once. The remaining time is always end date minus now.
WidgetBase {
    id: w
    kind: "timer"
    property var wd: ({})
    readonly property var list: wd.timers || []
    readonly property bool single: list.length === 1
    implicitHeight: Theme.sp(single ? 104 : 24 + Math.min(list.length, 4) * 52 + 12)
    Column {
        anchors.fill: parent; anchors.margins: Theme.s3; spacing: Theme.s2
        Repeater { model: w.list.slice(0, 4)
            Item { id: row; required property var modelData; width: parent.width; height: w.single ? Theme.sp(80) : Theme.sp(44)
                readonly property int secs: { const n = AiService.nowSec; return AiService.timerLeft(modelData); }
                readonly property bool done: modelData.status === "done" || left <= 0
                Ring { id: ring; width: parent.height; height: width; thickness: Theme.sp(w.single ? 7 : 5); value: row.done ? 1 : row.secs / modelData.durationSec
                    color: row.done ? Theme.good : Theme.accent; animate: false
                    Icon { anchors.centerIn: parent; name: row.done ? "check" : "hourglass"; color: row.done ? Theme.good : Theme.muted; size: w.single ? Theme.sp(18) : Theme.sp(14); check: "box" } }
                Column { x: ring.width + Theme.s3; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - Theme.sp(52); spacing: 0
                    Label { width: parent.width; text: AiService.fmtLeft(row.secs); font.pixelSize: Theme.sp(w.single ? 34 : 20); font.weight: Font.Light; font.features: { "tnum": 1 }; color: row.done ? Theme.good : Theme.text; elide: Text.ElideNone
                        visible: !row.done }
                    Label { width: parent.width; visible: row.done; text: "Time is up"; font.pixelSize: Theme.sp(w.single ? 24 : 16); color: Theme.good; font.weight: Font.DemiBold }
                    Label { width: parent.width; text: (modelData.label !== "" ? modelData.label + "  ·  " : "") + Math.round(modelData.durationSec / 60 * 10) / 10 + " min"; color: Theme.muted; font.pixelSize: Theme.fsSmall } }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: w.single ? Theme.sp(26) : 0; anchors.verticalCenter: parent.verticalCenter; width: Theme.sp(24); height: width; radius: width / 2; color: xm.containsMouse ? Theme.chipHover : "transparent"
                    Icon { anchors.centerIn: parent; name: "close"; size: Theme.sp(14); color: Theme.muted }
                    MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: AiService.removeTimer(row.modelData.id) } }
            } }
    }
}
