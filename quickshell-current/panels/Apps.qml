import QtQuick
import Quickshell
import "../core"
import "../services"
import "../ui"

// Bottom edge: the dock (pinned and running apps) and the pocket (files held for later).
Item {
    id: p
    property var field; property var slot; property int idx
    readonly property var running: {
        const seen = {}, out = [];
        for (const w of Niri.windows) { if (w.app_id && !seen[w.app_id]) { seen[w.app_id] = w; out.push(w.app_id); } }
        return out;
    }
    readonly property var items: Cfg.pinned.concat(running.filter(a => Cfg.pinned.indexOf(a) < 0))
    function entryOf(id) { return DesktopEntries.heuristicLookup(id); }
    function winOf(id) { for (const w of Niri.windows) if (w.app_id === id) return w; return null; }
    Head { x: 16; y: 12; text: "APPS" }
    Flickable { id: df; x: 8; y: 34; width: parent.width * 0.62 - 12; height: parent.height - 44; contentWidth: dr.width; clip: true; boundsBehavior: Flickable.StopAtBounds
        Row { id: dr; spacing: 6; y: 2
            Repeater { model: p.items
                Item { id: ai; required property string modelData; width: 52; height: 64
                    readonly property var e: p.entryOf(modelData)
                    readonly property var w: p.winOf(modelData)
                    Rectangle { anchors.fill: parent; radius: 12; color: Pal.chip; opacity: am.containsMouse ? 1 : 0; Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 120 } } }
                    Image { x: 8; y: 6; width: 36; height: 36; source: Quickshell.iconPath(ai.e && ai.e.icon ? ai.e.icon : ai.modelData.toLowerCase(), true); sourceSize.width: 72; sourceSize.height: 72; fillMode: Image.PreserveAspectFit; asynchronous: true
                        scale: am.containsMouse ? 1.1 : 1; Behavior on scale { enabled: Cfg.motion; SpringAnimation { spring: 5; damping: 0.4 } } }
                    Rectangle { x: 22; y: 52; width: 8; height: 3; radius: 1.5; color: Pal.accent; visible: ai.w !== null }
                    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
                        onClicked: m => {
                            if (m.button === Qt.RightButton) { if (Cfg.pinned.indexOf(ai.modelData) >= 0) Cfg.unpin(ai.modelData); else Cfg.pin(ai.modelData); }
                            else if (ai.w) Niri.focusWindow(ai.w.id); else if (ai.e) ai.e.execute(); } }
                } }
            CText { visible: p.items.length === 0; text: "Open an app and right-click it here to pin it"; px: 12; color: Pal.muted; y: 20 }
        }
    }
    Rectangle { x: parent.width * 0.62; y: 14; width: 1; height: parent.height - 28; color: Pal.hair }
    Head { x: parent.width * 0.62 + 14; y: 12; text: "POCKET" }
    Flickable { x: parent.width * 0.62 + 6; y: 34; width: parent.width * 0.38 - 14; height: parent.height - 44; contentHeight: pc.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column { id: pc; width: parent.width; spacing: 2
            Repeater { model: Pocket.items.slice(0, 6)
                Row1 { required property string modelData; width: pc.width; icon: "file"; label: Pocket.name(modelData); onClicked: Pocket.open(modelData); onMiddleClicked: Pocket.remove(modelData) } }
            CText { x: 8; visible: Pocket.items.length === 0; text: "Drop files on the bottom edge"; px: 12; color: Pal.muted; maxW: pc.width - 16 }
        } }
    DropArea { anchors.fill: parent; keys: ["text/uri-list"]; onDropped: d => { if (d.hasUrls) { d.acceptProposedAction(); Pocket.add(d.urls); } } }
}
