import QtQuick
import Quickshell
import "../core"
import "../services"
import "../ui"

// Bottom edge: the dock (pinned and running apps) and the pocket (files held for later).
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0
    property string hoveredName: ""
    readonly property var running: {
        const seen = {}, out = [];
        for (const w of (Niri.windows || [])) {
            if (w && w.app_id && !seen[w.app_id]) { seen[w.app_id] = w; out.push(w.app_id); }
        }
        return out;
    }
    readonly property var items: (Cfg.pinned || []).concat(running.filter(a => (Cfg.pinned || []).indexOf(a) < 0))
    function entryOf(id) { return id ? DesktopEntries.heuristicLookup(id) : null; }
    function winOf(id) {
        if (!id) return null;
        const e = entryOf(id);
        for (const w of (Niri.windows || [])) {
            if (!w || !w.app_id) continue;
            if (w.app_id === id || w.app_id.toLowerCase() === id.toLowerCase() || (e && DesktopEntries.heuristicLookup(w.app_id) === e)) return w;
        }
        return null;
    }

    Head { x: 16; y: 12; text: p.hoveredName !== "" ? p.hoveredName.toUpperCase() : "APPS"; maxW: Math.max(60, parent.width * 0.62 - 28) }
    Flickable {
        id: df; x: 8; y: 34; width: Math.max(60, parent.width * 0.62 - 12); height: Math.max(20, parent.height - 42)
        contentWidth: dr.implicitWidth; clip: true; boundsBehavior: Flickable.StopAtBounds
        Row {
            id: dr; spacing: 6; y: 2
            Repeater {
                model: p.items
                Item {
                    id: ai; required property string modelData; width: 52; height: 64
                    readonly property var e: p.entryOf(modelData)
                    readonly property var w: p.winOf(modelData)
                    readonly property bool pinned: (Cfg.pinned || []).indexOf(modelData) >= 0
                    readonly property string title: (ai.e && ai.e.name) ? ai.e.name : ai.modelData
                    Rectangle { anchors.fill: parent; radius: 12; color: Pal.chip; opacity: am.containsMouse ? 1 : 0
                        Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 120 } } }
                    Item {
                        x: 8; y: 6; width: 36; height: 36
                        scale: am.containsMouse ? 1.1 : 1
                        Behavior on scale { enabled: Cfg.motion; SpringAnimation { spring: 5; damping: 0.4 } }
                        Image {
                            id: appImg; anchors.fill: parent
                            source: Quickshell.iconPath(ai.e && ai.e.icon ? ai.e.icon : ai.modelData.toLowerCase(), true)
                            sourceSize.width: 72; sourceSize.height: 72; fillMode: Image.PreserveAspectFit; asynchronous: true
                            visible: status === Image.Ready
                        }
                        Icon { anchors.centerIn: parent; size: 22; name: "grid"; color: Pal.muted; visible: appImg.status !== Image.Ready }
                    }
                    Rectangle { x: 22; y: 50; width: 8; height: 3; radius: 1.5; color: Pal.accent; visible: ai.w !== null }
                    Rectangle { x: 32; y: 50; width: 3; height: 3; radius: 1.5; color: Pal.muted; visible: ai.pinned && ai.w === null }
                    MouseArea {
                        id: am; anchors.fill: parent; hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onEntered: p.hoveredName = ai.title
                        onExited: if (p.hoveredName === ai.title) p.hoveredName = ""
                        onClicked: m => {
                            if (m.button === Qt.RightButton) {
                                if (ai.pinned) Cfg.unpin(ai.modelData); else Cfg.pin(ai.modelData);
                            } else if (m.button === Qt.MiddleButton) {
                                if (ai.e) ai.e.execute();
                            } else if (ai.w) {
                                Niri.focusWindow(ai.w.id);
                            } else if (ai.e) {
                                ai.e.execute();
                            }
                        }
                    }
                }
            }
            CText { visible: p.items.length === 0; text: "Open an app and right-click it here to pin it"; px: 12; color: Pal.muted; y: 20 }
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => {
                if (df.contentWidth > df.width) {
                    df.contentX = Math.max(0, Math.min(df.contentWidth - df.width, df.contentX - (e.angleDelta.y + e.angleDelta.x) * 0.5));
                }
            }
        }
    }

    Rectangle { x: parent.width * 0.62; y: 14; width: 1; height: parent.height - 28; color: Pal.hair }
    Item {
        x: parent.width * 0.62 + 14; y: 12; width: Math.max(40, parent.width * 0.38 - 26); height: 18
        Head { text: "POCKET" }
        CText {
            visible: Pocket.items.length > 0; x: parent.width - width; text: "Clear"; px: 11; color: Pal.muted; boxH: 18
            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Pocket.clear() }
        }
    }
    Flickable {
        x: parent.width * 0.62 + 6; y: 34; width: Math.max(40, parent.width * 0.38 - 14); height: Math.max(20, parent.height - 42)
        contentHeight: pc.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: pc; width: parent.width; spacing: 2
            Repeater {
                model: (Pocket.items || []).slice(0, 6)
                Row1 { required property string modelData; width: pc.width; icon: "file"; label: Pocket.name(modelData); onClicked: Pocket.open(modelData); onRightClicked: Pocket.copyPath(modelData); onMiddleClicked: Pocket.remove(modelData) }
            }
            CText { x: 8; visible: Pocket.items.length === 0; text: "Drop files on the bottom edge"; px: 12; color: Pal.muted; maxW: Math.max(20, pc.width - 16) }
        }
    }
    DropArea { anchors.fill: parent; keys: ["text/uri-list"]; onDropped: d => { if (d.hasUrls) { d.acceptProposedAction(); Pocket.add(d.urls); } } }
}
