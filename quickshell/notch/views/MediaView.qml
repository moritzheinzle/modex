import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"

Item {
    id: root
    width: parent ? parent.width : 460
    height: parent ? parent.height : 140

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // Main Now Playing Row
        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            // Rounded 48x48 album art with smooth gradient fallback
            Rectangle {
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                radius: 12
                color: Theme.chipBg
                clip: true

                Image {
                    anchors.fill: parent
                    source: MediaService.artUrl
                    fillMode: Image.PreserveAspectCrop
                    visible: MediaService.artUrl !== ""
                }

                Rectangle {
                    anchors.fill: parent
                    visible: MediaService.artUrl === ""
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.accent }
                        GradientStop { position: 1.0; color: Theme.accentSecondary }
                    }
                }
            }

            // Track title & artist
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Layout.alignment: Qt.AlignVCenter

                Text {
                    Layout.fillWidth: true
                    text: MediaService.trackTitle !== "" ? MediaService.trackTitle : "No music playing"
                    font.family: Theme.fontSans
                    font.pixelSize: 14
                    font.weight: Font.Bold
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }

                    Text {
                    Layout.fillWidth: true
                    text: MediaService.artist !== "" ? MediaService.artist : "Select a player"
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    color: Theme.textMuted
                    elide: Text.ElideRight
                }
            }

            // Clean prev / play-pause / next icon buttons
            RowLayout {
                spacing: 8
                Layout.alignment: Qt.AlignVCenter

                MediaButton {
                    text: "󰒮"
                    onClicked: MediaService.previous()
                }

                MediaButton {
                    text: MediaService.isPlaying ? "󰏤" : "󰐊"
                    isPrimary: true
                    onClicked: MediaService.togglePlayPause()
                }

                MediaButton {
                    text: "󰒭"
                    onClicked: MediaService.next()
                }
            }
        }

        // Slim animated progress bar at the bottom
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 4
            radius: 2
            color: Theme.chipBg

            Rectangle {
                width: parent.width * Math.max(0.0, Math.min(1.0, MediaService.position / (MediaService.duration > 0 ? MediaService.duration : 1)))
                height: parent.height
                radius: 2
                color: Theme.accent

                Behavior on width {
                    NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                }
            }
        }
    }

    component MediaButton: Rectangle {
        property string text: ""
        property bool isPrimary: false
        signal clicked()

        width: 32; height: 32; radius: 16
        color: isPrimary ? Theme.accent : Theme.chipBg

        Text {
            anchors.centerIn: parent
            text: parent.text
            font.family: Theme.fontMono
            font.pixelSize: 14
            color: parent.isPrimary ? (Theme.isLight ? "#FFFFFF" : "#000000") : Theme.textPrimary
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }
}
