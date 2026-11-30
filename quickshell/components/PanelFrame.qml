import QtQuick
import "../core"
// Popout chrome: surface + hover tracking that keeps the popout open.
Surface {
    id: f
    default property alias content: inner.data
    property int pad: Theme.pad
    implicitHeight: inner.childrenRect.height + pad * 2
    HoverHandler { onHoveredChanged: if (hovered) Ui.keep(); else Ui.leave() }
    Item { id: inner; x: f.pad; y: f.pad; width: f.width - f.pad * 2; height: f.height - f.pad * 2 }
}
