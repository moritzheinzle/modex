import QtQuick
import "../core"
Row {
    id: r
    property var ids: []
    property var screenObj
    property bool compact: false
    property bool plain: false
    height: Theme.bar
    spacing: Theme.sp(Settings.barStyle === "islands" ? 6 : 2)
    Repeater { model: r.ids; ModuleItem { required property string modelData; modId: modelData; screenObj: r.screenObj; compact: r.compact; plain: r.plain } }
}
