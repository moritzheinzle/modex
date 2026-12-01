import QtQuick
import "../core"
import "../services"
import "../ui"

// Left edge: live workspaces of this output with their windows. Click focuses, middle click closes, scrolling switches.
Item {
    id: p
    property var field; property var slot; property int idx
    readonly property var wss: Niri.wsFor(field ? field.name : "")
    Head { x: 16; y: 14; text: "WORKSPACES" }
    Flickable {
        id: fl
        x: 8; y: 40; width: parent.width - 16; height: parent.height - 52
        contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column { id: col; width: fl.width; spacing: 2
            Repeater { model: p.wss
                Column { id: wsCol; required property var modelData; width: col.width; spacing: 1
                    readonly property var wins: Niri.winsFor(modelData.id)
                    Item { width: parent.width; height: 34
                        Rectangle { anchors.fill: parent; radius: 8; color: Pal.chipHover; visible: wsCol.modelData.is_active }
                        Rectangle { id: ws0; x: 8; y: 7; width: 20; height: 20; radius: 10; color: wsCol.modelData.is_active ? Pal.accent : "transparent"; border.width: 1; border.color: wsCol.modelData.is_active ? Pal.accent : Pal.muted
                            CText { anchors.centerIn: parent; x: 0; boxH: 20; width: 20; hAlign: Text.AlignHCenter; text: String(wsCol.modelData.idx); px: 11; bold: true; color: wsCol.modelData.is_active ? Pal.accentText : Pal.text; maxW: 20 } }
                        CText { x: 38; y: 7; text: wsCol.modelData.name || ("Workspace " + wsCol.modelData.idx); maxW: parent.width - 100; bold: wsCol.modelData.is_active }
                        CText { x: parent.width - width - 10; y: 7; text: wsCol.wins.length > 0 ? String(wsCol.wins.length) : ""; px: 12; color: Pal.muted }
                        MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Niri.focusWorkspace(wsCol.modelData.idx) }
                    }
                    Repeater { model: wsCol.wins
                        Item { id: wr; required property var modelData; width: wsCol.width; height: 32
                            Rectangle { anchors.fill: parent; radius: 8; color: Pal.chip; opacity: wm.containsMouse ? 1 : 0; Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 120 } } }
                            Rectangle { x: 38; y: 6; width: 20; height: 20; radius: 5; color: Pal.chip; clip: true
                                Image { anchors.fill: parent; anchors.margins: 1; source: Niri.iconFor(wr.modelData.app_id); sourceSize.width: 40; sourceSize.height: 40; fillMode: Image.PreserveAspectFit; asynchronous: true } }
                            CText { x: 68; y: 6; boxH: 20; text: wr.modelData.title || wr.modelData.app_id || "Window"; maxW: wr.width - 68 - 36; px: 13; color: wr.modelData.is_focused ? Pal.text : Pal.muted; bold: wr.modelData.is_focused }
                            Icon { visible: wm.containsMouse; x: wr.width - 28; y: 7; size: 18; name: "close"; color: Pal.muted }
                            MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.MiddleButton; cursorShape: Qt.PointingHandCursor
                                onClicked: m => { if (m.button === Qt.MiddleButton) Niri.closeWindow(wr.modelData.id); else Niri.focusWindow(wr.modelData.id); } }
                        } }
                } }
            CText { visible: p.wss.length === 0; text: Niri.ready ? "No workspaces" : Niri.reason; color: Pal.muted; x: 8 }
        }
        WheelHandler { onWheel: e => { if (fl.contentHeight <= fl.height) Niri.step(e.angleDelta.y < 0 ? 1 : -1); }
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad }
    }
}
