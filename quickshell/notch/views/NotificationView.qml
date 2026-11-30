import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"

Item {
    id: root
    width: parent ? parent.width : 420
    height: parent ? parent.height : 120

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        // Rounded Icon Badge
        Rectangle {
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
            radius: 12
            color: Theme.chipBg

            Text {
                anchors.centerIn: parent
                text: NotificationService.activeNotification && NotificationService.activeNotification.icon ? NotificationService.activeNotification.icon : "󰂚"
                font.pixelSize: 20
                color: Theme.accent
            }
        }

        // Crisp typography: appName, summary, body
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 3
            Layout.alignment: Qt.AlignVCenter

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: NotificationService.activeNotification ? (NotificationService.activeNotification.appName || "System") : "Notification"
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    color: Theme.textMuted
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Just now"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textMuted
                }
            }

            Text {
                Layout.fillWidth: true
                text: NotificationService.activeNotification ? (NotificationService.activeNotification.summary || "") : ""
                font.family: Theme.fontSans
                font.pixelSize: 13
                font.weight: Font.Bold
                color: Theme.textPrimary
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: NotificationService.activeNotification ? (NotificationService.activeNotification.body || "") : ""
                font.family: Theme.fontSans
                font.pixelSize: 12
                color: Theme.textMuted
                elide: Text.ElideRight
                maximumLineCount: 2
            }
        }

        // Subtle Dismiss pill button
        Rectangle {
            Layout.preferredWidth: 64
            Layout.preferredHeight: 28
            Layout.alignment: Qt.AlignVCenter
            radius: 14
            color: dismissHover.containsMouse ? Theme.chipHover : Theme.chipBg

            Text {
                anchors.centerIn: parent
                text: "Dismiss"
                font.family: Theme.fontSans
                font.pixelSize: 11
                font.weight: Font.Medium
                color: Theme.textPrimary
            }

            MouseArea {
                id: dismissHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: NotificationService.dismissActive()
            }
        }
    }
}
