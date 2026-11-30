import QtQuick
import "../core"
// A row of bar modules at one compaction level. widths[l] is what the row needs at level l.
Row {
    id: r
    property var ids: []
    property var screenObj
    property bool compact: false
    property bool plain: false
    property string side: "left"
    property int level: 0
    property int rev: 0
    height: Theme.bar
    spacing: Theme.spacing
    function widthFor(l) {
        let w = 0, n = 0;
        for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (!it) continue; const x = it.widthAt(l); if (x > 0) { w += x; n++; } }
        return n > 0 ? w + (n - 1) * Theme.spacing : 0;
    }
    readonly property var widths: { r.rev; r.ids; Theme.spacing; return [0, 1, 2, 3, 4].map(l => widthFor(l)); }
    Repeater { id: rep; model: r.ids
        ModuleItem { required property string modelData; modId: modelData; screenObj: r.screenObj; compact: r.compact; plain: r.plain; side: r.side; level: r.level }
        onItemAdded: r.rev++
        onItemRemoved: r.rev++ }
}
