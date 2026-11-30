import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"

Item {
    id: root

    property int monthOffset: 0

    readonly property var calData: {
        const now = new Date();
        const view = new Date(now.getFullYear(), now.getMonth() + monthOffset, 1);
        const year = view.getFullYear();
        const month = view.getMonth();
        const firstDay = (view.getDay() + 6) % 7; // Mon=0..Sun=6
        const daysInMonth = new Date(year, month + 1, 0).getDate();
        const isCurrentMonth = (year === now.getFullYear() && month === now.getMonth());
        const todayDate = now.getDate();

        const cells = [];
        for (let i = 0; i < firstDay; i++) cells.push({ label: "", today: false });
        for (let d = 1; d <= daysInMonth; d++) {
            cells.push({ label: String(d), today: isCurrentMonth && d === todayDate });
        }
        return {
            title: Qt.formatDate(view, "MMMM yyyy"),
            cells: cells
        };
    }

    RowLayout {
        anchors.fill: parent
        anchors.topMargin: 14
        anchors.bottomMargin: 14
        spacing: 14

        // LEFT: Interactive Calendar with Prev / Today / Next
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1.15
            spacing: 8

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: root.calData.title
                    font.family: Theme.fontSans
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.monthOffset = 0
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    width: 22; height: 22; radius: 11
                    color: prevA.containsMouse ? Theme.chipHover : Theme.chipBg
                    Text { anchors.centerIn: parent; text: "‹"; font.pixelSize: 14; color: Theme.textPrimary }
                    MouseArea { id: prevA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.monthOffset -= 1 }
                }
                Rectangle {
                    width: 22; height: 22; radius: 11
                    color: nextA.containsMouse ? Theme.chipHover : Theme.chipBg
                    Text { anchors.centerIn: parent; text: "›"; font.pixelSize: 14; color: Theme.textPrimary }
                    MouseArea { id: nextA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.monthOffset += 1 }
                }
            }

            // Weekday headers
            GridLayout {
                Layout.fillWidth: true
                columns: 7
                columnSpacing: 2
                Repeater {
                    model: ["M", "T", "W", "T", "F", "S", "S"]
                    delegate: Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        font.family: Theme.fontSans
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        color: Theme.textMuted
                    }
                }
            }

            // Calendar Days
            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 7
                columnSpacing: 2
                rowSpacing: 2

                Repeater {
                    model: root.calData.cells
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 22
                        radius: 11
                        color: modelData.today ? Theme.accent : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.weight: modelData.today ? Font.Bold : Font.Normal
                            color: modelData.today ? "#FFFFFF" : Theme.textPrimary
                            opacity: modelData.today ? 1.0 : 0.82
                        }
                    }
                }
            }
        }

        // RIGHT: Live Quick Controls + Theme & Layout Switchers
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1.0
            spacing: 8

            // Wi-Fi + Bluetooth live toggles
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: 12
                    color: SystemStats.wifiConnected ? Theme.accent : Theme.chipBg
                    scale: wBtn.pressed ? 0.94 : 1.0
                    Behavior on color { ColorAnimation { duration: 160 } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Wi-Fi"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: SystemStats.wifiConnected ? "#FFFFFF" : Theme.textPrimary
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: SystemStats.wifiConnected ? (SystemStats.wifiSsid || "On") : "Off"
                            font.family: Theme.fontSans
                            font.pixelSize: 9
                            color: SystemStats.wifiConnected ? "#E5F0FF" : Theme.textMuted
                        }
                    }

                    MouseArea {
                        id: wBtn
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemStats.toggleWifi()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: 12
                    color: SystemStats.bluetoothEnabled ? Theme.accent : Theme.chipBg
                    scale: bBtn.pressed ? 0.94 : 1.0
                    Behavior on color { ColorAnimation { duration: 160 } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Bluetooth"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: SystemStats.bluetoothEnabled ? "#FFFFFF" : Theme.textPrimary
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: SystemStats.bluetoothEnabled ? "On" : "Off"
                            font.family: Theme.fontSans
                            font.pixelSize: 9
                            color: SystemStats.bluetoothEnabled ? "#E5F0FF" : Theme.textMuted
                        }
                    }

                    MouseArea {
                        id: bBtn
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemStats.toggleBluetooth()
                    }
                }
            }

            // Theme Switcher
            Text {
                text: "Theme"
                font.family: Theme.fontSans
                font.pixelSize: 10
                font.weight: Font.DemiBold
                color: Theme.textMuted
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 5
                rowSpacing: 5

                Repeater {
                    model: [
                        { id: "apple", label: "Apple" },
                        { id: "glass", label: "Glass" },
                        { id: "paper", label: "Paper" },
                        { id: "oled",  label: "OLED" }
                    ]
                    delegate: Rectangle {
                        readonly property bool active: Config.theme === modelData.id
                        Layout.fillWidth: true
                        height: 26
                        radius: 9
                        color: active ? Theme.accent : (thA.containsMouse ? Theme.chipHover : Theme.chipBg)
                        scale: thA.pressed ? 0.94 : 1.0
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.weight: active ? Font.DemiBold : Font.Medium
                            color: active ? (Theme.isLight ? "#FFFFFF" : "#000000") : Theme.textPrimary
                        }
                        MouseArea {
                            id: thA
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.setTheme(modelData.id)
                        }
                    }
                }
            }

            // Layout Switcher
            Text {
                text: "Layout"
                font.family: Theme.fontSans
                font.pixelSize: 10
                font.weight: Font.DemiBold
                color: Theme.textMuted
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: [
                        { id: "open", label: "Open" },
                        { id: "continuous", label: "Bar" },
                        { id: "magnetic", label: "Split" }
                    ]
                    delegate: Rectangle {
                        readonly property bool active: Config.layout === modelData.id
                        Layout.fillWidth: true
                        height: 26
                        radius: 9
                        color: active ? Theme.accent : (lyA.containsMouse ? Theme.chipHover : Theme.chipBg)
                        scale: lyA.pressed ? 0.94 : 1.0
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.weight: active ? Font.DemiBold : Font.Medium
                            color: active ? (Theme.isLight ? "#FFFFFF" : "#000000") : Theme.textPrimary
                        }
                        MouseArea {
                            id: lyA
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.setLayout(modelData.id)
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
