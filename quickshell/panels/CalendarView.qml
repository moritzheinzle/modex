import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    id: v
    spacing: Theme.sp(6)
    readonly property date base: new Date(Clock.now.getFullYear(), Clock.now.getMonth() + Ui.calOffset, 1)
    readonly property int lead: (base.getDay() + 6) % 7
    readonly property int days: new Date(base.getFullYear(), base.getMonth() + 1, 0).getDate()
    RowLayout {
        width: parent.width
        IconButton { icon: "chevron-left"; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Ui.calOffset-- }
        Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; font.weight: Font.DemiBold; elide: Text.ElideNone
            text: Qt.formatDate(v.base, "MMMM yyyy"); MouseArea { anchors.fill: parent; onClicked: Ui.calOffset = 0 } }
        IconButton { icon: "chevron-right"; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Ui.calOffset++ }
    }
    Grid {
        columns: 7; width: parent.width
        readonly property real cell: width / 7
        Repeater { model: ["M", "T", "W", "T", "F", "S", "S"]
            Label { width: parent.cell; height: Theme.sp(18); horizontalAlignment: Text.AlignHCenter; text: modelData; color: Theme.muted; font.pixelSize: Theme.fsSmall } }
        Repeater { model: 42
            Item {
                readonly property int day: index - v.lead + 1
                readonly property bool inMonth: day >= 1 && day <= v.days
                readonly property bool today: Ui.calOffset === 0 && inMonth && day === Clock.now.getDate()
                width: parent.cell; height: Theme.sp(24)
                Rectangle { anchors.centerIn: parent; width: Theme.sp(22); height: width; radius: width / 2; color: Theme.accent; visible: parent.today }
                Label { anchors.centerIn: parent; visible: parent.inMonth; text: parent.day; font.pixelSize: Theme.fsSmall
                    color: parent.today ? Theme.accentText : Theme.text }
            }
        }
    }
}
