import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../config"
import "../services"

PanelWindow {
    id: win

    required property var screenObj
    screen: screenObj

    readonly property string outputName: screenObj ? screenObj.name : ""
    readonly property bool isOpen: Config.controlCenterOpen && (Config.controlCenterOutput === "" || Config.controlCenterOutput === outputName)

    property int monthOffset: 0

    readonly property var calData: {
        const now = new Date();
        const view = new Date(now.getFullYear(), now.getMonth() + monthOffset, 1);
        const year = view.getFullYear();
        const month = view.getMonth();
        const firstDay = (view.getDay() + 6) % 7;
        const daysInMonth = new Date(year, month + 1, 0).getDate();
        const isCurrentMonth = (year === now.getFullYear() && month === now.getMonth());
        const todayDate = now.getDate();
        const cells = [];
        for (let i = 0; i < firstDay; i++) cells.push({ label: "", today: false });
        for (let d = 1; d <= daysInMonth; d++) {
            cells.push({ label: String(d), today: isCurrentMonth && d === todayDate });
        }
        return { title: Qt.formatDate(view, "MMMM yyyy"), cells: cells };
    }

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.stripHeight + 6
        right: 12
    }

    implicitWidth: 356
    implicitHeight: 540
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "modex-control-center"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        item: panelCard
    }

    Item {
        id: panelCard
        anchors.top: parent.top
        anchors.right: parent.right
        width: 344
        height: 524
        opacity: win.isOpen ? 1.0 : 0.0
        scale: win.isOpen ? 1.0 : 0.96
        transformOrigin: Item.TopRight
        visible: opacity > 0.01

        transform: Translate {
            y: win.isOpen ? 0 : -10
            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        LiquidGlassSurface {
            anchors.fill: parent
            radius: 22
            glowRadius: 160
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            // Header: Title + Dark/Light SF Icon Pill + Close SF Icon
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Control Center"
                    font.family: Theme.fontSans
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                }
                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: dmRow.implicitWidth + 16
                    height: 24; radius: 12
                    color: dmA.containsMouse ? Theme.chipHover : Theme.chipBg
                    scale: dmA.pressed ? 0.94 : 1.0
                    Row {
                        id: dmRow
                        anchors.centerIn: parent
                        spacing: 5
                        SfIcon { anchors.verticalCenter: parent.verticalCenter; name: Theme.isLight ? "sun" : "moon"; size: 12; color: Theme.textPrimary }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: Theme.isLight ? "Light" : "Dark"; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.Medium; color: Theme.textPrimary }
                    }
                    MouseArea { id: dmA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Config.toggleDarkLight() }
                }

                Rectangle {
                    width: 24; height: 24; radius: 12
                    color: clA.containsMouse ? Theme.chipHover : Theme.chipBg
                    SfIcon { anchors.centerIn: parent; name: "close"; size: 11; color: Theme.textMuted }
                    MouseArea { id: clA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Config.closeControlCenter() }
                }
            }

            // 1. Zero-Lag GPU Performance Telemetry Cards (CPU, RAM, Battery)
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: [
                        { label: "CPU", val: SystemStats.cpuPercent, col: SystemStats.cpuPercent > 80 ? Theme.red : Theme.textPrimary },
                        { label: "RAM", val: SystemStats.ramPercent, col: Theme.textMuted },
                        { label: SystemStats.batteryCharging ? "CHG" : "BAT", val: SystemStats.batteryPercent, col: Theme.green }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 54
                        radius: 14
                        color: Theme.chipBg

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: modelData.label; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.Medium; color: Theme.textMuted }
                                Item { Layout.fillWidth: true }
                                Text { text: modelData.val + "%"; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.textPrimary }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 5; radius: 2.5
                                color: Theme.pillBg
                                Rectangle {
                                    height: parent.height
                                    width: Math.max(5, parent.width * (modelData.val / 100.0))
                                    radius: 2.5
                                    color: modelData.col
                                    Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                }
                            }
                        }
                    }
                }
            }

            // 2. Connectivity + Focus Timer (Pomodoro) + Niri Overview (Pure SF Icons!)
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true; height: 48; radius: 14
                    color: SystemStats.wifiConnected ? Theme.textPrimary : Theme.chipBg
                    scale: wfA.pressed ? 0.94 : 1.0
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Column {
                        anchors.centerIn: parent; spacing: 3
                        SfIcon { anchors.horizontalCenter: parent.horizontalCenter; name: SystemStats.wifiConnected ? "wifi" : "wifi-off"; size: 15; color: SystemStats.wifiConnected ? (Theme.isLight ? "#FFFFFF" : "#000000") : Theme.textPrimary }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: SystemStats.wifiConnected ? (SystemStats.wifiSsid || "Wi-Fi") : "Off"; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Medium; color: SystemStats.wifiConnected ? (Theme.isLight ? "#E5E5E5" : "#333333") : Theme.textMuted }
                    }
                    MouseArea { id: wfA; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemStats.toggleWifi() }
                }

                Rectangle {
                    Layout.fillWidth: true; height: 48; radius: 14
                    color: SystemStats.bluetoothEnabled ? Theme.textPrimary : Theme.chipBg
                    scale: btA.pressed ? 0.94 : 1.0
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Column {
                        anchors.centerIn: parent; spacing: 3
                        SfIcon { anchors.horizontalCenter: parent.horizontalCenter; name: "bluetooth"; size: 15; color: SystemStats.bluetoothEnabled ? (Theme.isLight ? "#FFFFFF" : "#000000") : Theme.textPrimary }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: SystemStats.bluetoothEnabled ? "On" : "Off"; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Medium; color: SystemStats.bluetoothEnabled ? (Theme.isLight ? "#E5E5E5" : "#333333") : Theme.textMuted }
                    }
                    MouseArea { id: btA; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemStats.toggleBluetooth() }
                }

                Rectangle {
                    Layout.fillWidth: true; height: 48; radius: 14
                    color: Config.focusRunning ? Theme.textPrimary : Theme.chipBg
                    scale: tmA.pressed ? 0.94 : 1.0
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Column {
                        anchors.centerIn: parent; spacing: 3
                        SfIcon { anchors.horizontalCenter: parent.horizontalCenter; name: "timer"; size: 15; color: Config.focusRunning ? (Theme.isLight ? "#FFFFFF" : "#000000") : Theme.textPrimary }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.focusRunning ? Config.focusTimeStr : "Focus"; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Medium; color: Config.focusRunning ? (Theme.isLight ? "#E5E5E5" : "#333333") : Theme.textMuted }
                    }
                    MouseArea {
                        id: tmA; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => { if (mouse.button === Qt.RightButton) Config.resetFocusTimer(); else Config.toggleFocusTimer(); }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; height: 48; radius: 14
                    color: ovA.containsMouse ? Theme.chipHover : Theme.chipBg
                    scale: ovA.pressed ? 0.94 : 1.0
                    Column {
                        anchors.centerIn: parent; spacing: 3
                        SfIcon { anchors.horizontalCenter: parent.horizontalCenter; name: "grid"; size: 15; color: Theme.textPrimary }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Niri"; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Medium; color: Theme.textMuted }
                    }
                    MouseArea { id: ovA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Config.closeControlCenter(); NiriService.toggleOverview(); } }
                }
            }

            // 3. Thick Apple Pill Volume Slider with SF Speaker Vector
            Rectangle {
                Layout.fillWidth: true
                height: 34
                radius: 17
                color: Theme.chipBg
                clip: true

                Rectangle {
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                    width: Math.max(34, parent.width * (SystemStats.volumePercent / 100.0))
                    radius: 17
                    color: SystemStats.volumeMuted ? Theme.textMuted : Theme.textPrimary
                    opacity: SystemStats.volumeMuted ? 0.25 : 0.92
                    Behavior on width { NumberAnimation { duration: 70 } }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 13
                    SfIcon {
                        name: SystemStats.volumeMuted ? "volume-mute" : "volume"
                        size: 14
                        color: Theme.isLight ? "#FFFFFF" : "#000000"
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: SystemStats.volumePercent + "%"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: Theme.textMuted
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function setVol(mx) { SystemStats.setVolume((mx / width) * 100); }
                    onPressed: mouse => setVol(mouse.x)
                    onPositionChanged: mouse => { if (pressed) setVol(mouse.x); }
                }
            }

            // 4. 6 Curated Themes (Live-synced with Niri!)
            GridLayout {
                Layout.fillWidth: true
                columns: 3
                columnSpacing: 6
                rowSpacing: 6

                Repeater {
                    model: [
                        { id: "obsidian", label: "Obsidian", dot: "#050506" },
                        { id: "glass",    label: "Glass",    dot: "#2C3038" },
                        { id: "graphite", label: "Graphite", dot: "#3A3C42" },
                        { id: "midnight", label: "Midnight", dot: "#000000" },
                        { id: "paper",    label: "Paper",    dot: "#F4F1EA" },
                        { id: "sand",     label: "Sand",     dot: "#E4DCCD" }
                    ]
                    delegate: Rectangle {
                        readonly property bool active: Config.theme === modelData.id
                        Layout.fillWidth: true; height: 28; radius: 10
                        color: active ? Theme.textPrimary : (thBtn.containsMouse ? Theme.chipHover : Theme.chipBg)
                        scale: thBtn.pressed ? 0.94 : 1.0
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Row {
                            anchors.centerIn: parent; spacing: 5
                            Rectangle {
                                width: 8; height: 8; radius: 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: modelData.dot
                                border.width: 1; border.color: Qt.rgba(0.5, 0.5, 0.5, 0.45)
                            }
                            Text {
                                text: modelData.label
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                font.weight: active ? Font.DemiBold : Font.Medium
                                color: active ? (Theme.isLight ? "#FFFFFF" : "#000000") : Theme.textPrimary
                            }
                        }
                        MouseArea { id: thBtn; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Config.setTheme(modelData.id) }
                    }
                }
            }

            // 5. 4 Clean Bar Styles
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [
                        { id: "capsules", label: "Capsules" },
                        { id: "edge",     label: "Edge" },
                        { id: "menubar",  label: "Menu Bar" },
                        { id: "rings",    label: "Minimal" }
                    ]
                    delegate: Rectangle {
                        readonly property bool active: Config.barStyle === modelData.id
                        Layout.fillWidth: true; height: 26; radius: 10
                        color: active ? Theme.textPrimary : (lyBtn.containsMouse ? Theme.chipHover : Theme.chipBg)
                        scale: lyBtn.pressed ? 0.94 : 1.0
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: Theme.fontSans
                            font.pixelSize: 10
                            font.weight: active ? Font.DemiBold : Font.Medium
                            color: active ? (Theme.isLight ? "#FFFFFF" : "#000000") : Theme.textPrimary
                        }
                        MouseArea { id: lyBtn; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Config.setBarStyle(modelData.id) }
                    }
                }
            }

            // 6. Compact Interactive Calendar
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 15
                color: Theme.chipBg

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: win.calData.title
                            font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.textPrimary
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.monthOffset = 0 }
                        }
                        Item { Layout.fillWidth: true }
                        Text { text: "‹"; font.pixelSize: 14; color: Theme.textMuted; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: win.monthOffset -= 1 } }
                        Text { text: "›"; font.pixelSize: 14; color: Theme.textMuted; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: win.monthOffset += 1 } }
                    }

                    GridLayout {
                        Layout.fillWidth: true; columns: 7; columnSpacing: 2
                        Repeater {
                            model: ["M", "T", "W", "T", "F", "S", "S"]
                            delegate: Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: modelData; font.family: Theme.fontSans; font.pixelSize: 9; color: Theme.textMuted }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true; Layout.fillHeight: true; columns: 7; columnSpacing: 2; rowSpacing: 1
                        Repeater {
                            model: win.calData.cells
                            delegate: Rectangle {
                                Layout.fillWidth: true; implicitHeight: 19; radius: 9.5
                                color: modelData.today ? Theme.textPrimary : "transparent"
                                Text {
                                    anchors.centerIn: parent; text: modelData.label
                                    font.family: Theme.fontSans; font.pixelSize: 10
                                    font.weight: modelData.today ? Font.Bold : Font.Normal
                                    color: modelData.today ? (Theme.isLight ? "#FFFFFF" : "#000000") : Theme.textPrimary
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
