import QtQuick
import "../core"
Text {
    color: Theme.text
    font.family: Theme.iconFont
    font.pixelSize: Theme.sp(14)
    width: Math.max(implicitWidth, font.pixelSize * 1.35)
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
}
