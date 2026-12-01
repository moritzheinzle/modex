pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../services"
import "../ui"

// Right edge: elevated sound & brightness card, quick-toggle tiles & battery card, Wi-Fi & Bluetooth cards, and jump to System & Power.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0

    Component.onCompleted: { Bus.wantBrightness = true; Bus.wantNetwork = true; Bus.wantBluetooth = true; }
    Component.onDestruction: { Bus.wantBrightness = false; Bus.wantNetwork = false; Bus.wantBluetooth = false; }

    component Card: Rectangle {
        radius: 14
        color: Pal.card
        border.width: 1
        border.color: Pal.cardBorder
    }

    component QuickTile: Item {
        id: tile
        property string icon: ""
        property string label: ""
        property string sub: ""
        property bool active: false
        property bool dim: false
        signal clicked()
        implicitHeight: 44
        height: 44

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: tile.active ? Pal.accent : (qma.containsMouse ? Pal.chipHover : Pal.chip)
            border.width: 1
            border.color: tile.active ? Pal.accent : (qma.containsMouse ? Pal.cardBorder : Pal.hair)
            Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
        }

        Icon {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            size: 16
            name: tile.icon
            color: tile.active ? Pal.accentText : (tile.dim ? Pal.muted : Pal.text)
        }

        CText {
            x: 33
            y: 6
            boxH: 16
            text: tile.label
            px: 12
            bold: true
            color: tile.active ? Pal.accentText : (tile.dim ? Pal.muted : Pal.text)
            maxW: Math.max(24, tile.width - 40)
        }

        CText {
            x: 33
            y: 23
            boxH: 14
            text: tile.sub
            px: 10
            color: tile.active ? Pal.accentText : Pal.muted
            opacity: tile.active ? 0.85 : 1
            maxW: Math.max(24, tile.width - 40)
        }

        MouseArea {
            id: qma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: tile.dim ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: tile.clicked()
        }
    }

    Flickable {
        id: fl
        x: 10
        y: 10
        width: Math.max(40, p.width - 20)
        height: Math.max(40, p.height - 20)
        contentHeight: col.implicitHeight + 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 10

            // Top bar with compact jump to System & Power
            Item {
                width: col.width
                height: 26

                Head {
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CONTROL"
                }

                Item {
                    id: sysBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: sysRow.implicitWidth + 18
                    height: 26

                    Rectangle {
                        anchors.fill: parent
                        radius: 13
                        color: sysMa.containsMouse ? Pal.chipHover : Pal.card
                        border.width: 1
                        border.color: sysMa.containsMouse ? Pal.accent : Pal.cardBorder
                        Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
                        Behavior on border.color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
                    }

                    Row {
                        id: sysRow
                        anchors.centerIn: parent
                        spacing: 5
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 13
                            name: "layers"
                            color: sysMa.containsMouse ? Pal.accent : Pal.text
                        }
                        CText {
                            anchors.verticalCenter: parent.verticalCenter
                            boxH: 18
                            text: "System & Power"
                            px: 11
                            bold: true
                            color: sysMa.containsMouse ? Pal.accent : Pal.text
                            maxW: 130
                        }
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 12
                            name: "chevron"
                            color: sysMa.containsMouse ? Pal.accent : Pal.muted
                        }
                    }

                    MouseArea {
                        id: sysMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Cur.toggleEdge("system")
                    }
                }
            }

            // Card 1: Volume & Brightness sliders
            Card {
                width: col.width
                implicitHeight: sliderCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: sliderCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 6

                    Item {
                        width: sliderCol.width
                        height: 20
                        Head { anchors.verticalCenter: parent.verticalCenter; text: "SOUND" }
                        Item {
                            visible: Audio.ready
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: volPct.width + 12
                            height: 20
                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: volBadgeMa.containsMouse ? Pal.chipHover : Pal.chip
                            }
                            CText {
                                id: volPct
                                anchors.centerIn: parent
                                text: Audio.muted ? "Muted" : Math.round(Audio.volume * 100) + "%"
                                px: 11
                                bold: true
                                color: Audio.muted ? Pal.muted : Pal.accent
                                boxH: 18
                            }
                            MouseArea {
                                id: volBadgeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Audio.toggleMute()
                            }
                        }
                    }

                    CSlider {
                        width: sliderCol.width
                        field: p.field
                        visible: Audio.ready
                        icon: Audio.muted || Audio.volume <= 0 ? "volume-mute" : "volume"
                        iconClickable: true
                        iconColor: Audio.muted ? Pal.muted : Pal.text
                        tone: Audio.muted ? Pal.muted : Pal.accent
                        value: Audio.muted ? 0 : Math.min(1, Audio.volume)
                        onIconClicked: Audio.toggleMute()
                        onMoved: v => Audio.setVolume(v)
                    }

                    CText {
                        visible: !Audio.ready
                        text: Audio.reason
                        color: Pal.muted
                        px: 12
                        maxW: sliderCol.width
                    }

                    CText {
                        visible: Audio.ready && Audio.name !== ""
                        text: Audio.name
                        px: 11
                        color: Pal.muted
                        maxW: sliderCol.width
                        boxH: 16
                    }

                    Rectangle {
                        width: sliderCol.width
                        height: 1
                        color: Pal.hair
                    }

                    Item {
                        width: sliderCol.width
                        height: 20
                        Head { anchors.verticalCenter: parent.verticalCenter; text: "BRIGHTNESS" }
                        CText {
                            visible: Bright.ready
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: Math.round(Bright.value * 100) + "%"
                            px: 11
                            bold: true
                            color: Pal.text
                            boxH: 18
                        }
                    }

                    CSlider {
                        width: sliderCol.width
                        field: p.field
                        icon: "sun"
                        value: Bright.value
                        visible: Bright.ready
                        onMoved: v => Bright.set(v)
                    }

                    CText {
                        visible: !Bright.ready
                        text: Bright.reason
                        color: Pal.muted
                        px: 12
                        maxW: sliderCol.width
                    }
                }
            }

            // Card 2: Wi-Fi / Bluetooth / Mic / Quiet quick tiles + Battery status
            Card {
                width: col.width
                implicitHeight: quickCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: quickCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 10

                    Grid {
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8
                        width: quickCol.width
                        readonly property real cellW: Math.floor((width - 8) / 2)

                        QuickTile {
                            width: parent.cellW
                            icon: Net.wifiOn ? "wifi" : "wifi-off"
                            label: "Wi-Fi"
                            sub: !Net.ready ? "Unavailable" : (Net.up && Net.name !== "" ? Net.name : (Net.wifiOn ? "On" : "Off"))
                            active: Net.wifiOn && Net.ready
                            dim: !Net.ready
                            onClicked: if (Net.ready) Net.setWifi(!Net.wifiOn)
                        }

                        QuickTile {
                            width: parent.cellW
                            icon: "bluetooth"
                            label: "Bluetooth"
                            sub: !Bt.ready ? "Unavailable" : (Bt.on ? (Bt.connected > 0 ? Bt.connected + " active" : "On") : "Off")
                            active: Bt.on && Bt.ready
                            dim: !Bt.ready
                            onClicked: if (Bt.ready) Bt.setOn(!Bt.on)
                        }

                        QuickTile {
                            width: parent.cellW
                            icon: Audio.micMuted ? "mic-off" : "mic"
                            label: "Mic"
                            sub: !Audio.micReady ? "Unavailable" : (Audio.micMuted ? "Muted" : "Live")
                            active: Audio.micReady && !Audio.micMuted
                            dim: !Audio.micReady
                            onClicked: Audio.toggleMic()
                        }

                        QuickTile {
                            width: parent.cellW
                            icon: "bell"
                            label: "Quiet"
                            sub: Notifs.dnd ? "DND on" : "Alerts on"
                            active: Notifs.dnd
                            onClicked: Notifs.dnd = !Notifs.dnd
                        }
                    }

                    Rectangle {
                        visible: Power.ready
                        width: quickCol.width
                        height: 1
                        color: Pal.hair
                    }

                    Item {
                        visible: Power.ready
                        width: quickCol.width
                        height: 32

                        Rectangle {
                            anchors.fill: parent
                            radius: 9
                            color: batMa.containsMouse ? Pal.chipHover : Pal.chip
                            Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
                        }

                        Icon {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            size: 16
                            name: Power.charging ? "bolt" : "battery"
                            color: Power.charging ? Pal.good : (Power.pct <= 15 ? Pal.bad : Pal.accent)
                        }

                        CText {
                            x: 34
                            anchors.verticalCenter: parent.verticalCenter
                            boxH: 18
                            text: Power.text()
                            px: 12
                            color: Power.pct <= 15 && !Power.charging ? Pal.bad : Pal.text
                            maxW: Math.max(40, parent.width - 82)
                        }

                        CText {
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            boxH: 18
                            text: Power.pct + "%"
                            px: 11
                            bold: true
                            color: Power.charging ? Pal.good : (Power.pct <= 15 ? Pal.bad : Pal.muted)
                        }

                        MouseArea {
                            id: batMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Bus.gauge("battery", Power.pct / 100)
                        }
                    }
                }
            }

            // Card 3: Wi-Fi networks
            Card {
                width: col.width
                implicitHeight: wifiCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: wifiCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 6

                    Item {
                        width: wifiCol.width
                        height: 20
                        Head {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Net.up && Net.name !== "" ? "WI-FI  ·  " + Net.name.toUpperCase() : "WI-FI"
                            maxW: Math.max(40, wifiCol.width - 72)
                        }
                        Item {
                            visible: Net.ready && Net.wifiOn
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: scanLbl.width + 14
                            height: 20
                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: scanMa.containsMouse ? Pal.chipHover : Pal.chip
                            }
                            CText {
                                id: scanLbl
                                anchors.centerIn: parent
                                text: Net.scanning ? "Scanning" : "Scan"
                                px: 11
                                color: Net.scanning ? Pal.accent : Pal.muted
                                boxH: 18
                            }
                            MouseArea {
                                id: scanMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Net.scan()
                            }
                        }
                    }

                    CText { visible: !Net.ready; text: Net.reason; color: Pal.muted; px: 12; maxW: wifiCol.width }
                    CText { visible: Net.ready && !Net.wifiOn; text: "Wi-Fi is off"; color: Pal.muted; px: 12; maxW: wifiCol.width }
                    CText {
                        visible: Net.ready && Net.wifiOn && (Net.networks || []).length === 0 && !Net.scanning
                        text: "No networks found"
                        color: Pal.muted
                        px: 12
                        maxW: wifiCol.width
                    }

                    Repeater {
                        model: Net.wifiOn ? (Net.networks || []).slice(0, 4) : []
                        Row1 {
                            id: netRow
                            required property var modelData
                            width: wifiCol.width
                            icon: "wifi"
                            label: netRow.modelData.ssid || ""
                            sub: netRow.modelData.active ? "connected" : (netRow.modelData.signal + "% · " + (netRow.modelData.secure ? "saved" : "open"))
                            active: !!netRow.modelData.active
                            dim: !!netRow.modelData.secure && !netRow.modelData.active
                            onClicked: if (!netRow.modelData.active && netRow.modelData.ssid) Net.connect(netRow.modelData.ssid)
                        }
                    }

                    CText { visible: Net.error !== ""; text: Net.error; color: Pal.bad; px: 12; maxW: wifiCol.width }
                }
            }

            // Card 4: Bluetooth devices
            Card {
                visible: Bt.ready
                width: col.width
                implicitHeight: btCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: btCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 6

                    Item {
                        width: btCol.width
                        height: 20
                        Head { anchors.verticalCenter: parent.verticalCenter; text: "BLUETOOTH" }
                        CText {
                            visible: Bt.on && Bt.connected > 0
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: Bt.connected + " connected"
                            px: 11
                            color: Pal.accent
                            boxH: 18
                        }
                    }

                    CText { visible: Bt.ready && !Bt.on; text: "Bluetooth is off"; color: Pal.muted; px: 12; maxW: btCol.width }
                    CText { visible: Bt.ready && Bt.on && (Bt.devices || []).length === 0; text: "No paired devices"; color: Pal.muted; px: 12; maxW: btCol.width }

                    Repeater {
                        model: Bt.on ? (Bt.devices || []).slice(0, 3) : []
                        Row1 {
                            id: btRow
                            required property var modelData
                            width: btCol.width
                            icon: "bluetooth"
                            label: btRow.modelData.name || "Device"
                            sub: btRow.modelData.connected ? (btRow.modelData.battery >= 0 ? btRow.modelData.battery + " %" : "connected") : "paired"
                            active: !!btRow.modelData.connected
                            onClicked: Bt.toggle(btRow.modelData)
                        }
                    }
                }
            }
        }
    }
}
