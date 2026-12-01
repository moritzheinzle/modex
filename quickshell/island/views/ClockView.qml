import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../services"
import "../../components"
import "../../panels"

// The clock's panel (in the centre island, or in the left one when the clock is placed there): time and date, the month, timers and the weather the assistant already fetched (never asked for
// here) on the left; upcoming events and to-dos on the right. Scrolls when the output is short.
Item {
    id: v
    property var screenObj
    property real capH: Theme.sp(520)
    readonly property var wx: AiService.lastByKind.weather || null
    property real maxW: 100000
    implicitWidth: Math.min(maxW, Theme.sp(560 * Settings.islandScale))
    readonly property bool two: width >= Theme.sp(460)
    implicitHeight: Math.min(capH, flick.contentHeight + Theme.s3 * 2)
    component Card: Rectangle { default property alias inner: holder.data; Layout.fillWidth: true; implicitHeight: holder.childrenRect.height + Theme.sp(20)
        radius: Theme.radius * 0.8; color: Theme.chip
        Item { id: holder; x: Theme.sp(10); y: Theme.sp(10); width: parent.width - Theme.sp(20) } }
    Flickable { id: flick; x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2; height: v.implicitHeight - Theme.s3 * 2; clip: true
        contentWidth: width; contentHeight: grid.implicitHeight; boundsBehavior: Flickable.StopAtBounds
        GridLayout { id: grid; width: flick.width; columns: v.two ? 2 : 1; columnSpacing: Theme.sp(8); rowSpacing: Theme.sp(8)
            ColumnLayout { Layout.preferredWidth: v.two ? Theme.sp(250) : flick.width; Layout.fillWidth: !v.two; Layout.alignment: Qt.AlignTop; spacing: Theme.sp(8)
                Column { Layout.leftMargin: Theme.sp(6)
                    Label { text: Clock.timeFull; font.pixelSize: Theme.sp(38); font.weight: Font.Light; font.features: { "tnum": 1 }; elide: Text.ElideNone }
                    Label { text: Clock.dateLong; color: Theme.muted; font.weight: Font.Medium; elide: Text.ElideNone }
                    RiseIn { order: 0 } }
                Card { CalendarView { width: parent.width } RiseIn { order: 1 } }
                Card { visible: AiService.runningTimers.length > 0
                    Column { width: parent.width; spacing: Theme.sp(6)
                        Title { text: "Timers" }
                        Repeater { model: AiService.runningTimers.slice(0, 4)
                            RowLayout { required property var modelData; width: parent.width; spacing: Theme.sp(8)
                                Icon { name: "hourglass"; size: Theme.sp(14); color: Theme.accent }
                                Label { Layout.fillWidth: true; text: modelData.label !== "" ? modelData.label : "Timer" }
                                Label { text: AiService.fmtLeft(AiService.timerLeft(modelData)); font.weight: Font.DemiBold; font.features: { "tnum": 1 }; elide: Text.ElideNone }
                                IconButton { icon: "close"; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: AiService.removeTimer(modelData.id) } } } }
                    RiseIn { order: 2 } }
                Card { visible: v.wx !== null
                    RowLayout { width: parent.width; spacing: Theme.sp(10)
                        Label { text: v.wx ? Math.round(v.wx.tempC) + "°" : ""; font.pixelSize: Theme.sp(26); font.weight: Font.Light; elide: Text.ElideNone }
                        Column { Layout.fillWidth: true
                            Label { width: parent.width; text: v.wx ? v.wx.condition : "" }
                            Label { width: parent.width; text: v.wx ? v.wx.location : ""; color: Theme.muted; font.pixelSize: Theme.fsSmall } } }
                    RiseIn { order: 3 } }
            }
            Card { Layout.alignment: Qt.AlignTop; EventsView { width: parent.width } RiseIn { order: 2 } }
        }
    }
}
