pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "../core"
import "../services"
import "../ui"

// Live system telemetry (polled only while visible) and quick-power actions in elevated cards.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0

    Component.onCompleted: SysStats.pollActive = p.visible
    onVisibleChanged: SysStats.pollActive = p.visible
    Component.onDestruction: SysStats.pollActive = false

    component Card: Rectangle {
        radius: 14
        color: Pal.card
        border.width: 1
        border.color: Pal.cardBorder
    }

    component Meter: Item {
        id: m
        property string label: ""
        property string extra: ""
        property int pct: 0
        property color tone: pct >= 90 ? Pal.bad : (pct >= 75 ? Pal.warn : Pal.accent)
        implicitWidth: 200
        implicitHeight: 32
        height: 32

        CText { x: 0; y: 0; text: m.label; px: 12; color: Pal.muted; boxH: 18 }
        CText { x: m.width - width; y: 0; text: m.extra !== "" ? m.extra : (m.pct + "%"); px: 12; bold: true; color: m.tone; boxH: 18 }
        Rectangle {
            id: track
            x: 0; y: 21; width: Math.max(20, m.width); height: 6; radius: 3
            color: Pal.chipHover
            Rectangle {
                width: Math.max(0, Math.min(1, m.pct / 100)) * track.width
                height: 6; radius: 3
                color: m.tone
                Behavior on width { enabled: Cfg.motion; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
        }
    }

    component PowerPill: Item {
        id: pill
        property string iconName: ""
        property string label: ""
        property bool danger: false
        signal clicked()
        implicitWidth: 110
        implicitHeight: 38
        height: 38

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: pma.containsMouse ? Pal.chipHover : Pal.chip
            border.width: 1
            border.color: pma.containsMouse ? (pill.danger ? Pal.bad : Pal.accent) : Pal.hair
            Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
            Behavior on border.color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
        }

        Item {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            readonly property color icColor: (pill.danger && pma.containsMouse) ? Pal.bad : Pal.text
            Icon { id: ic; anchors.centerIn: parent; size: 16; name: pill.iconName; color: parent.icColor }
            Shape {
                visible: !ic.visible && (pill.iconName === "lock" || pill.iconName === "power")
                width: 24; height: 24; scale: 16 / 24; x: 1; y: 1; transformOrigin: Item.TopLeft
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: (pill.danger && pma.containsMouse) ? Pal.bad : Pal.text
                    strokeWidth: 1.8; fillColor: "transparent"
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: pill.iconName === "lock"
                            ? "M6 11h12v9H6z M8.5 11V7.5a3.5 3.5 0 0 1 7 0V11"
                            : "M12 3v8 M6.6 6.6a8 8 0 1 0 10.8 0"
                    }
                }
            }
        }

        CText {
            x: 34
            anchors.verticalCenter: parent.verticalCenter
            boxH: 20
            text: pill.label
            px: 12
            bold: true
            color: (pill.danger && pma.containsMouse) ? Pal.bad : Pal.text
            maxW: Math.max(24, pill.width - 42)
        }

        MouseArea {
            id: pma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.clicked()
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

            // Card 1: Live system metrics
            Card {
                width: col.width
                implicitHeight: sysCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: sysCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 8

                    Item {
                        width: sysCol.width
                        height: 18
                        Head { anchors.verticalCenter: parent.verticalCenter; text: "SYSTEM" }
                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 6; height: 6; radius: 3
                                color: Pal.good
                            }
                            CText {
                                anchors.verticalCenter: parent.verticalCenter
                                boxH: 16; text: "LIVE"; px: 10; bold: true; color: Pal.muted
                            }
                        }
                    }

                    Meter {
                        width: sysCol.width
                        label: "CPU"
                        pct: SysStats.cpu
                        extra: SysStats.cpu + "%"
                    }

                    Meter {
                        width: sysCol.width
                        label: "Memory"
                        pct: SysStats.ram
                        extra: SysStats.ramTotalGb > 0
                            ? (SysStats.ramUsedGb.toFixed(1) + " / " + SysStats.ramTotalGb.toFixed(1) + " GB")
                            : (SysStats.ram + "%")
                    }

                    Meter {
                        visible: SysStats.hasTemp
                        width: sysCol.width
                        label: "Temperature"
                        pct: Math.max(0, Math.min(100, SysStats.temp))
                        extra: SysStats.temp + " \u00b0C"
                        tone: SysStats.temp >= 85 ? Pal.bad : (SysStats.temp >= 70 ? Pal.warn : Pal.accent)
                    }

                    Meter {
                        visible: Power.ready
                        width: sysCol.width
                        label: "Battery"
                        pct: Power.pct
                        extra: Power.pct + "%" + (Power.charging ? " \u00b7 charging" : "")
                        tone: Power.charging ? Pal.good : (Power.pct <= 15 ? Pal.bad : Pal.accent)
                    }
                }
            }

            // Card 2: Power actions
            Card {
                width: col.width
                implicitHeight: pwrCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: pwrCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 8

                    Head { text: "POWER" }

                    Grid {
                        width: pwrCol.width
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8

                        readonly property real cellW: Math.floor((width - 8) / 2)

                        PowerPill {
                            width: parent.cellW; iconName: "lock"; label: "Lock"
                            onClicked: { Cur.dismiss(); SysStats.lock(); }
                        }
                        PowerPill {
                            width: parent.cellW; iconName: "moon"; label: "Sleep"
                            onClicked: { Cur.dismiss(); SysStats.sleep(); }
                        }
                        PowerPill {
                            width: parent.cellW; iconName: "refresh"; label: "Reboot"
                            onClicked: { Cur.dismiss(); SysStats.reboot(); }
                        }
                        PowerPill {
                            width: parent.cellW; iconName: "power"; label: "Power off"; danger: true
                            onClicked: { Cur.dismiss(); SysStats.poweroff(); }
                        }
                    }
                }
            }
        }
    }
}
