import QtQuick
import "../core"
import "../services"
import "../ui"

// Top edge: time, calendar, timers, media and the weather from the last assistant answer.
Item {
    id: p
    property var field; property var slot; property int idx
    property int monthOffset: 0
    readonly property date base: new Date(Clock.now.getFullYear(), Clock.now.getMonth() + monthOffset, 1)
    readonly property int first: (base.getDay() + 6) % 7
    readonly property int days: new Date(base.getFullYear(), base.getMonth() + 1, 0).getDate()
    readonly property var weather: AiService.lastByKind.weather || null
    Component.onCompleted: Bus.wantPosition = true
    Component.onDestruction: Bus.wantPosition = false
    // left: clock and month
    Item { id: left; x: 16; y: 12; width: 260; height: parent.height - 24
        CText { y: 0; text: Clock.timeFull; px: 38; boxH: 48; bold: false }
        CText { y: 50; text: Clock.dateLong; px: 13; color: Pal.muted; boxH: 20 }
        CText { x: 0; y: 86; text: Qt.formatDate(p.base, "MMMM yyyy"); px: 13; bold: true; boxH: 22 }
        Row { x: left.width - 56; y: 86
            Item { width: 28; height: 22; Icon { anchors.centerIn: parent; size: 14; name: "chevron"; color: Pal.muted; rotation: 180 } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: p.monthOffset-- } }
            Item { width: 28; height: 22; Icon { anchors.centerIn: parent; size: 14; name: "chevron"; color: Pal.muted } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: p.monthOffset++ } } }
        Grid { x: 0; y: 114; columns: 7; columnSpacing: 0; rowSpacing: 0
            Repeater { model: ["M", "T", "W", "T", "F", "S", "S"]
                Item { required property string modelData; width: 36; height: 22; CText { anchors.centerIn: parent; boxH: 22; width: 36; hAlign: Text.AlignHCenter; maxW: 36; text: modelData; px: 11; color: Pal.muted } } }
            Repeater { model: 42
                Item { id: cell; required property int index; width: 36; height: 30
                    readonly property int dn: index - p.first + 1
                    readonly property bool inMonth: dn >= 1 && dn <= p.days
                    readonly property bool today: inMonth && p.monthOffset === 0 && dn === Clock.now.getDate()
                    Rectangle { anchors.centerIn: parent; width: 28; height: 28; radius: 14; color: Pal.accent; visible: cell.today }
                    CText { anchors.centerIn: parent; boxH: 28; width: 36; maxW: 36; hAlign: Text.AlignHCenter; text: cell.inMonth ? String(cell.dn) : ""; px: 12; color: cell.today ? Pal.accentText : Pal.text; bold: cell.today } } }
        }
    }
    Rectangle { x: 292; y: 16; width: 1; height: parent.height - 32; color: Pal.hair }
    // right: timers, media, weather
    Flickable { id: rf; x: 304; y: 10; width: parent.width - 304 - 12; height: parent.height - 20; contentHeight: rc.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column { id: rc; width: rf.width; spacing: 4
            Head { x: 8; text: "TIMERS" }
            Repeater { model: AiService.runningTimers.slice(0, 3)
                Row1 { required property var modelData; width: rc.width; icon: "timer"; label: modelData.label !== "" ? modelData.label : "Timer"; sub: AiService.fmtLeft(AiService.timerLeft(modelData)); onClicked: AiService.removeTimer(modelData.id) } }
            CText { x: 8; visible: AiService.runningTimers.length === 0; text: "No timer running. Ask: set a timer for 5 minutes"; px: 12; color: Pal.muted; maxW: rc.width - 16 }
            Head { x: 8; text: "MEDIA" }
            CText { x: 8; visible: !Media.ready; text: Media.reason; px: 12; color: Pal.muted }
            Item { visible: Media.ready; width: rc.width; height: 40
                CText { x: 8; y: 0; text: Media.title; maxW: rc.width - 120; bold: true }
                CText { x: 8; y: 18; text: Media.artist; px: 12; color: Pal.muted; maxW: rc.width - 120; boxH: 18 }
                Row { x: rc.width - 108; y: 4
                    Item { width: 34; height: 32; Icon { anchors.centerIn: parent; name: "prev"; size: 18; color: Pal.text } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.prev() } }
                    Item { width: 34; height: 32; Icon { anchors.centerIn: parent; name: Media.playing ? "pause" : "play"; size: 18; color: Pal.accent } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.toggle() } }
                    Item { width: 34; height: 32; Icon { anchors.centerIn: parent; name: "next"; size: 18; color: Pal.text } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.next() } } }
            }
            Head { x: 8; text: "WEATHER" }
            Row1 { width: rc.width; visible: p.weather !== null; icon: "cloud"; label: p.weather ? (p.weather.location + "  " + Math.round(p.weather.tempC) + "°") : ""; sub: p.weather ? p.weather.condition : "" }
            CText { x: 8; visible: p.weather === null; text: "Ask the assistant about the weather"; px: 12; color: Pal.muted; maxW: rc.width - 16 }
        }
    }
}
