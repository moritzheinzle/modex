import QtQuick
import "../core"
// Compatibility wrapper: old call sites keep `Glyph { text; font.pixelSize; color }` (text = icon name or an old
// private-use character). It draws an Icon in a fixed square box, so nothing shows a font glyph any more.
Item {
    id: g
    property string text: ""
    property color color: Theme.text
    property bool filled: false
    property font font: Qt.font({ pixelSize: Theme.sp(14) })
    // glyph pixel size -> icon box (whole even pixels): 13 -> 16, 18 -> 20, 22 -> 26
    readonly property int boxSize: { const p = font.pixelSize / Math.max(0.5, Theme.sp(100) / 100); return Theme.sp(p <= 9.5 ? 10 : p <= 11.5 ? 12 : p <= 12.5 ? 14 : p <= 14.5 ? 16 : p <= 16.5 ? 18 : p <= 19 ? 20 : p <= 21 ? 24 : Math.round(p * 1.2 / 2) * 2); }
    property alias icon: ic
    implicitWidth: boxSize
    implicitHeight: boxSize
    Icon { id: ic; anchors.centerIn: parent; name: g.text; size: g.boxSize; color: g.color; filled: g.filled; opacity: 1 }
}
