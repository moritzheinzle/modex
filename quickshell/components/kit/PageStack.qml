import QtQuick
import "../../core"
// Shows the child whose `pageId` equals `current`; the others fade out. Children keep their own size.
Item {
    id: p
    property string current: ""
    default property alias pages: holder.data
    readonly property Item active: { for (let i = 0; i < holder.children.length; i++) if (holder.children[i].pageId === p.current) return holder.children[i]; return null; }
    implicitWidth: active ? active.implicitWidth : 0
    implicitHeight: active ? active.implicitHeight : 0
    Item { id: holder; anchors.fill: parent
        onChildrenChanged: { for (let i = 0; i < children.length; i++) children[i].width = Qt.binding(() => p.width); } }
    onCurrentChanged: { for (let i = 0; i < holder.children.length; i++) { const c = holder.children[i]; const on = c.pageId === current; c.visible = on; c.opacity = on ? 1 : 0; } }
    Component.onCompleted: currentChanged()
}
