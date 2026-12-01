pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../services"
import "../ui"

// Left edge: workspace pill tabs across the top + elevated window rows with app icons, active accent indicator, and hover close button.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0
    readonly property var wss: Niri.wsFor(field ? field.name : "")
    readonly property var nonEmptyWss: wss.filter(w => w && Niri.winsFor(w.id).length > 0)
    readonly property int totalWins: {
        let n = 0;
        for (const w of wss) if (w) n += Niri.winsFor(w.id).length;
        return n;
    }
    property double lastStepMs: 0

    component Card: Rectangle {
        radius: 14
        color: Pal.card
        border.width: 1
        border.color: Pal.cardBorder
    }

    // Header row
    Item {
        x: 14
        y: 10
        width: Math.max(40, p.width - 28)
        height: 18

        Head {
            anchors.verticalCenter: parent.verticalCenter
            text: "WORKSPACES"
        }

        CText {
            visible: p.totalWins > 0
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            boxH: 18
            px: 11
            color: Pal.muted
            text: p.totalWins + (p.totalWins === 1 ? " window" : " windows")
        }
    }

    // Elevated workspace pill tabs bar across the top
    Card {
        id: tabsCard
        x: 10
        y: 34
        width: Math.max(40, p.width - 20)
        height: 48
        visible: p.wss.length > 0

        Flickable {
            id: tabFlick
            x: 8
            y: 8
            width: Math.max(20, parent.width - 16)
            height: 32
            contentWidth: tabRow.implicitWidth
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Row {
                id: tabRow
                spacing: 6
                height: 32

                Repeater {
                    model: p.wss
                    Item {
                        id: wsTab
                        required property var modelData
                        readonly property bool active: !!(wsTab.modelData && wsTab.modelData.is_active)
                        readonly property int winCount: wsTab.modelData ? Niri.winsFor(wsTab.modelData.id).length : 0
                        readonly property string labelTxt: wsTab.modelData ? String(wsTab.modelData.idx) : ""
                        width: Math.max(34, tabLbl.width + (winCount > 0 ? 22 : 16))
                        height: 32

                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: wsTab.active ? Pal.accent : (tabMa.containsMouse ? Pal.chipHover : Pal.chip)
                            border.width: 1
                            border.color: wsTab.active ? Pal.accent : (tabMa.containsMouse ? Pal.cardBorder : Pal.hair)
                            Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 5

                            CText {
                                id: tabLbl
                                anchors.verticalCenter: parent.verticalCenter
                                boxH: 18
                                text: wsTab.labelTxt
                                px: 12
                                bold: wsTab.active
                                color: wsTab.active ? Pal.accentText : Pal.text
                            }

                            Rectangle {
                                visible: wsTab.winCount > 0
                                anchors.verticalCenter: parent.verticalCenter
                                width: 5
                                height: 5
                                radius: 2.5
                                color: wsTab.active ? Pal.accentText : Pal.accent
                                opacity: wsTab.active ? 0.9 : 0.85
                            }
                        }

                        MouseArea {
                            id: tabMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (wsTab.modelData) Niri.focusWorkspace(wsTab.modelData.idx)
                        }
                    }
                }
            }
        }
    }

    // Window rows grouped in elevated workspace cards
    Flickable {
        id: fl
        x: 10
        y: p.wss.length > 0 ? 92 : 34
        width: Math.max(40, p.width - 20)
        height: Math.max(40, p.height - y - 10)
        contentHeight: col.implicitHeight + 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 10

            Repeater {
                model: p.nonEmptyWss
                Card {
                    id: wsCard
                    required property var modelData
                    readonly property var wins: wsCard.modelData ? Niri.winsFor(wsCard.modelData.id) : []
                    readonly property bool wsActive: !!(wsCard.modelData && wsCard.modelData.is_active)
                    width: col.width
                    implicitHeight: wsInner.implicitHeight + 22
                    height: implicitHeight
                    border.color: wsCard.wsActive ? Pal.accent : Pal.cardBorder

                    Column {
                        id: wsInner
                        x: 11
                        y: 11
                        width: Math.max(40, parent.width - 22)
                        spacing: 6

                        Item {
                            width: wsInner.width
                            height: 18
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: wsCard.wsActive ? Pal.accent : Pal.muted
                                }
                                CText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    boxH: 18
                                    px: 11
                                    bold: true
                                    color: wsCard.wsActive ? Pal.text : Pal.muted
                                    text: wsCard.modelData ? (wsCard.modelData.name ? ("WS " + wsCard.modelData.idx + " · " + wsCard.modelData.name) : ("WORKSPACE " + wsCard.modelData.idx)) : ""
                                    maxW: Math.max(40, wsInner.width - 42)
                                }
                            }
                            CText {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                boxH: 18
                                px: 11
                                color: Pal.muted
                                text: String(wsCard.wins.length)
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (wsCard.modelData) Niri.focusWorkspace(wsCard.modelData.idx)
                            }
                        }

                        Repeater {
                            model: wsCard.wins
                            Item {
                                id: wr
                                required property var modelData
                                width: wsInner.width
                                height: 36
                                readonly property bool focused: !!(wr.modelData && wr.modelData.is_focused)
                                readonly property bool urgent: !!(wr.modelData && wr.modelData.is_urgent)
                                readonly property bool hot: wm.containsMouse || xMa.containsMouse

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 10
                                    color: wr.focused ? Pal.chipHover : (wr.hot ? Pal.chipHover : Pal.chip)
                                    border.width: 1
                                    border.color: wr.focused ? Pal.accent : (wr.hot ? Pal.cardBorder : Pal.hair)
                                    Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
                                }

                                // Active accent indicator
                                Rectangle {
                                    visible: wr.focused || wr.urgent
                                    x: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 3
                                    height: 18
                                    radius: 1.5
                                    color: wr.urgent ? Pal.warn : Pal.accent
                                }

                                // App icon
                                Rectangle {
                                    x: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22
                                    height: 22
                                    radius: 6
                                    color: Pal.card
                                    border.width: 1
                                    border.color: Pal.hair
                                    clip: true

                                    Image {
                                        id: winIcon
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        source: wr.modelData ? Niri.iconFor(wr.modelData.app_id) : ""
                                        sourceSize.width: 40
                                        sourceSize.height: 40
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        visible: status === Image.Ready
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        size: 13
                                        name: "grid"
                                        color: Pal.muted
                                        visible: winIcon.status !== Image.Ready
                                    }
                                }

                                // Window title
                                CText {
                                    x: 42
                                    anchors.verticalCenter: parent.verticalCenter
                                    boxH: 20
                                    text: wr.modelData ? (wr.modelData.title || wr.modelData.app_id || "Window") : "Window"
                                    maxW: Math.max(40, wr.width - 42 - (wr.hot ? 34 : 10))
                                    px: 12
                                    color: (wr.focused || wr.hot) ? Pal.text : Pal.muted
                                    bold: wr.focused
                                }

                                MouseArea {
                                    id: wm
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: m => {
                                        if (!wr.modelData) return;
                                        if (m.button === Qt.MiddleButton) Niri.closeWindow(wr.modelData.id);
                                        else Niri.focusWindow(wr.modelData.id);
                                    }
                                }

                                // Hover close button
                                Item {
                                    x: wr.width - 28
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22
                                    height: 22
                                    visible: wr.hot

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 11
                                        color: xMa.containsMouse ? Pal.chipHover : Pal.chip
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        size: 12
                                        name: "close"
                                        color: xMa.containsMouse ? Pal.bad : Pal.muted
                                    }

                                    MouseArea {
                                        id: xMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (wr.modelData) Niri.closeWindow(wr.modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Empty state card when no windows or niri unavailable
            Card {
                visible: p.wss.length === 0 || p.nonEmptyWss.length === 0
                width: col.width
                implicitHeight: emptyCol.implicitHeight + 28
                height: implicitHeight

                Column {
                    id: emptyCol
                    x: 14
                    y: 14
                    width: Math.max(40, parent.width - 28)
                    spacing: 4

                    CText {
                        text: p.wss.length === 0 ? (Niri.ready ? "No workspaces" : Niri.reason) : "No open windows"
                        px: 13
                        bold: true
                        color: Pal.text
                        maxW: emptyCol.width
                    }

                    CText {
                        visible: p.wss.length > 0
                        text: "Click a workspace pill above or scroll to switch"
                        px: 11
                        color: Pal.muted
                        maxW: emptyCol.width
                    }
                }
            }
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => {
                if (fl.contentHeight <= fl.height) {
                    const now = Date.now();
                    if (now - p.lastStepMs >= 120 && Math.abs(e.angleDelta.y) > 0) {
                        p.lastStepMs = now;
                        Niri.step(e.angleDelta.y < 0 ? 1 : -1);
                    }
                }
            }
        }
    }
}
