import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"

Item {
    id: root
    Layout.fillWidth: true
    Layout.preferredHeight: 48

    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 12

        // Icon
        Text {
            text: SystemStats.osdIcon || "⚙️"
            font.pixelSize: 18
            color: Theme.textColor
            Layout.alignment: Qt.AlignVCenter
        }

        // Label
        Text {
            text: SystemStats.osdLabel || "Status"
            font.pixelSize: 14
            font.weight: Font.Medium
            color: Theme.textColor
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 90
            elide: Text.ElideRight
        }

        // Progress bar container
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 6
            Layout.alignment: Qt.AlignVCenter
            color: Theme.chipBg
            radius: 3

            Rectangle {
                width: parent.width * Math.max(0.0, Math.min(1.0, SystemStats.osdValue / 100.0))
                height: parent.height
                color: Theme.accent
                radius: 3

                Behavior on width {
                    NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                }
            }
        }

        // Mono percentage
        Text {
            text: Math.round(SystemStats.osdValue) + "%"
            font.family: Theme.fontMono
            font.pixelSize: 13
            font.weight: Font.Bold
            color: Theme.textMuted
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 40
            horizontalAlignment: Text.AlignRight
        }
    }
}
