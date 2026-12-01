import QtQuick
import "../core"
// A row of bar modules at one compaction level. widths[l] is what the row needs at level l.
// The right island uses a tight pitch (about 22 px per icon); hotId marks the icon the sliding highlight sits under.
Row {
    id: r
    property var ids: []
    // Settings hands out a new array on every change; only a different list may rebuild the modules.
    readonly property string idKey: ids.join(",")
    readonly property var stableIds: idKey === "" ? [] : idKey.split(",")
    property var screenObj
    property bool compact: false
    property bool plain: false
    property string side: "left"
    property int level: 0
    property int rev: 0
    property string hotId: ""
    height: Theme.bar
    spacing: side === "right" ? Theme.sp(Settings.density === "roomy" ? 3 : 1) : Theme.spacing
    function widthFor(l) {
        let w = 0, n = 0;
        for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (!it || typeof it.widthAt !== "function") continue; const x = it.widthAt(l); if (x > 0) { w += x; n++; } }
        return n > 0 ? w + (n - 1) * spacing : 0;
    }
    readonly property var widths: { r.rev; r.idKey; r.spacing; return [0, 1, 2, 3, 4].map(l => widthFor(l)); }
    // the visible item whose module is hotId (reactive to the id and to modules appearing or changing size)
    readonly property Item hotItem: {
        r.rev; r.width;
        if (r.hotId === "") return null;
        for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (it && it.visible && it.popKey === r.hotId) return it; }
        return null;
    }
    Repeater { id: rep; model: r.stableIds
        ModuleItem { required property string modelData; modId: modelData; screenObj: r.screenObj; compact: r.compact; plain: r.plain; side: r.side; level: r.level }
        onItemAdded: r.rev++
        onItemRemoved: r.rev++ }
}
