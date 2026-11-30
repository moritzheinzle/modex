import QtQuick
import QtQuick.Layouts
import "../core"
import "../components"

// Drag and drop placement: pick up a chip and drop it on a lane (append) or on another chip (insert
// before it). The arrow and button controls below the lanes do the same without a pointer drag.
Item {
    id: r
    property string kind: "mod"            // "mod" bar modules, "hub" hub cards
    property string ghostId: ""
    readonly property var lanes: kind === "mod"
        ? [{ id: "left", label: "Left" }, { id: "center", label: "Island" }, { id: "right", label: "Right" }, { id: "", label: "Hidden" }]
        : [{ id: "hub", label: "Shown" }, { id: "", label: "Hidden" }]
    function itemsOf(lane) {
        if (kind === "mod") return lane === "" ? Settings.allModules.filter(i => !Settings.has(i)) : Settings[lane];
        return lane === "" ? Settings.allHub.filter(i => !Settings.hubHas(i)) : Settings.hub;
    }
    function nameOf(id) { return (kind === "mod" ? Settings.moduleNames[id] : Settings.hubNames[id]) || ""; }
    function place(id, lane, before) {
        if (kind === "mod") Settings.moveModule(id, lane, before);
        else if (lane === "") Settings.hubHide(id);
        else Settings.moveHub(id, before);
    }
    implicitHeight: col.implicitHeight
    implicitWidth: 300

    Column {
        id: col; width: parent.width; spacing: Theme.sp(6)
        Repeater {
            model: r.lanes
            Rectangle {
                id: lane
                required property var modelData
                width: col.width; height: Math.max(Theme.sp(40), flow.implicitHeight + Theme.sp(12)); radius: Theme.radius * 0.7
                color: laneDrop.containsDrag ? Theme.chipHover : "transparent"; border.width: 1; border.color: laneDrop.containsDrag ? Theme.accent : Theme.rim
                DropArea { id: laneDrop; anchors.fill: parent; keys: ["modex-" + r.kind]
                    onDropped: d => { r.place(d.source.cid, lane.modelData.id, ""); d.acceptProposedAction(); } }
                Label { id: ll; x: Theme.sp(10); y: Theme.sp(10); width: Theme.sp(46); text: lane.modelData.label; color: Theme.muted; font.pixelSize: Theme.fsSmall }
                Flow {
                    id: flow; x: Theme.sp(58); y: Theme.sp(6); width: parent.width - Theme.sp(66); spacing: Theme.sp(5)
                    Repeater {
                        model: r.itemsOf(lane.modelData.id)
                        Rectangle {
                            id: chip
                            required property string modelData
                            readonly property string cid: modelData
                            width: tx.implicitWidth + Theme.sp(20); height: Theme.sp(26); radius: height / 2
                            color: r.ghostId === cid ? "transparent" : (chipDrop.containsDrag ? Theme.accent : Theme.chip)
                            border.width: 1; border.color: chipDrop.containsDrag ? Theme.accent : Theme.rim
                            opacity: r.ghostId === cid ? 0.4 : 1
                            Label { id: tx; anchors.centerIn: parent; text: r.nameOf(chip.cid); font.pixelSize: Theme.fsSmall; color: chipDrop.containsDrag ? Theme.accentText : Theme.text }
                            DropArea { id: chipDrop; anchors.fill: parent; keys: ["modex-" + r.kind]
                                onDropped: d => { r.place(d.source.cid, lane.modelData.id, chip.cid); d.acceptProposedAction(); } }
                            HoverHandler { cursorShape: Qt.OpenHandCursor }
                            DragHandler {
                                id: dh; target: null; cursorShape: Qt.ClosedHandCursor
                                onActiveChanged: {
                                    if (active) { r.ghostId = chip.cid; ghost.cid = chip.cid; }
                                    else { ghost.Drag.drop(); r.ghostId = ""; }
                                }
                                onCentroidChanged: if (active) {
                                    const p = r.mapFromItem(null, centroid.scenePosition.x, centroid.scenePosition.y);
                                    ghost.x = p.x - ghost.width / 2; ghost.y = p.y - ghost.height / 2;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Rectangle {
        id: ghost
        property string cid: ""
        visible: r.ghostId !== ""
        z: 10
        width: gl.implicitWidth + Theme.sp(24); height: Theme.sp(28); radius: height / 2
        color: Theme.accent; scale: 1.06
        Drag.active: r.ghostId !== ""; Drag.source: ghost; Drag.keys: ["modex-" + r.kind]; Drag.hotSpot.x: width / 2; Drag.hotSpot.y: height / 2
        Label { id: gl; anchors.centerIn: parent; text: r.nameOf(ghost.cid); color: Theme.accentText; font.pixelSize: Theme.fsSmall; font.weight: Font.DemiBold }
    }
}
