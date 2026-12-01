import QtQuick
import "../core"
import "."

// One line of text whose CAP HEIGHT is centred in a box of fixed height, so it lines up with icons and with other text
// (not the line box). Position is always a whole pixel.
Item {
    id: t
    property string text: ""
    property color color: Pal.text
    property int px: 13
    property bool bold: false
    property int boxH: 20
    property int maxW: 100000
    property alias elide: tx.elide
    property int hAlign: Text.AlignLeft
    readonly property real tw: Math.min(maxW, Math.ceil(tx.implicitWidth))
    implicitWidth: tw
    width: tw
    height: boxH
    FontMetrics { id: fm; font: tx.font }
    Text {
        id: tx
        x: 0
        y: Math.round(t.boxH / 2 - (fm.ascent - fm.tightBoundingRect("H").height / 2))
        width: t.hAlign !== Text.AlignLeft ? t.width : (t.maxW < 100000 ? t.tw : implicitWidth)
        text: t.text; color: t.color
        textFormat: Text.PlainText
        font.pixelSize: t.px; font.weight: t.bold ? Font.DemiBold : Font.Normal
        font.family: "Inter"
        elide: Text.ElideRight
        horizontalAlignment: t.hAlign
        renderType: Text.NativeRendering
    }
}
