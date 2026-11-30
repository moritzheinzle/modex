import QtQuick
import "../core"
Text {
    color: Theme.text
    font.family: Theme.font
    font.pixelSize: Theme.fs
    textFormat: Text.PlainText
    elide: Text.ElideRight
    renderType: Text.NativeRendering
}
