import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"

Item {
    id: root

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 12
        anchors.bottomMargin: 12
        spacing: 10

        // Focused Notch Navigation (Live Activities & AI Companion only — Controls live on the Right Bar!)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { label: "Live", state: "hub" },
                    { label: "Media", state: "media" },
                    { label: "✦ AI Companion", state: "gemini" }
                ]
                delegate: Rectangle {
                    readonly property bool active: Config.notchState === modelData.state
                    implicitWidth: tabLbl.implicitWidth + 18
                    implicitHeight: 24
                    radius: 12
                    color: active ? Theme.accent : (tabArea.containsMouse ? Theme.chipHover : Theme.chipBg)
                    scale: tabArea.pressed ? 0.94 : 1.0
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 100 } }

                    Text {
                        id: tabLbl
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        font.weight: active ? Font.DemiBold : Font.Medium
                        color: active ? (Theme.isLight ? "#FFFFFF" : "#000000") : Theme.textPrimary
                    }

                    MouseArea {
                        id: tabArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Config.openNotch(modelData.state, true)
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                text: NotificationService.history.length > 0 ? (NotificationService.history.length + " alerts") : "Quiet"
                font.family: Theme.fontSans
                font.pixelSize: 11
                color: Theme.textMuted
            }
        }

        // Main Notch Live Activity Card: Media Player + Recent Notification / AI Quick Launch
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            // Media / Now Playing Card
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1.3
                radius: 14
                color: Theme.chipBg

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Rectangle {
                        width: 44
                        height: 44
                        radius: 11
                        color: Theme.accent
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: MediaService.artUrl
                            fillMode: Image.PreserveAspectCrop
                            visible: MediaService.artUrl !== ""
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: MediaService.artUrl === ""
                            text: "󰎈"
                            font.family: Theme.fontMono
                            font.pixelSize: 18
                            color: "#FFFFFF"
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text {
                            Layout.fillWidth: true
                            text: MediaService.hasPlayer ? (MediaService.trackTitle || "Playing") : "Nothing Playing"
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: MediaService.hasPlayer ? (MediaService.artist || "Media") : "Start music to control here"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            color: Theme.textMuted
                            elide: Text.ElideRight
                        }

                        Row {
                            visible: MediaService.hasPlayer
                            spacing: 6
                            Repeater {
                                model: [
                                    { icon: "󰒮", fn: () => MediaService.previous() },
                                    { icon: MediaService.isPlaying ? "󰏤" : "󰐊", fn: () => MediaService.togglePlay() },
                                    { icon: "󰒭", fn: () => MediaService.next() }
                                ]
                                delegate: Rectangle {
                                    width: 24; height: 24; radius: 12
                                    color: mb.containsMouse ? Theme.chipHover : Theme.pillBg
                                    scale: mb.pressed ? 0.88 : 1.0
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.icon
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        color: Theme.textPrimary
                                    }
                                    MouseArea {
                                        id: mb
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: modelData.fn()
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // AI Companion Quick Launch Card
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 0.9
                radius: 14
                color: aiArea.containsMouse ? Theme.chipHover : Theme.chipBg
                scale: aiArea.pressed ? 0.95 : 1.0
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on scale { NumberAnimation { duration: 100 } }

                Column {
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 32
                        height: 32
                        radius: 16
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#4285F4" }
                            GradientStop { position: 0.5; color: "#BF5AF2" }
                            GradientStop { position: 1.0; color: "#5AC8FA" }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: "✦"
                            font.pixelSize: 14
                            color: "#FFFFFF"
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Ask Modex AI"
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: Theme.textPrimary
                    }
                }

                MouseArea {
                    id: aiArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Config.openNotch("gemini", true)
                }
            }
        }
    }
}
