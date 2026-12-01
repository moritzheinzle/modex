import QtQuick
import "../core"
Item { property var field; property var slot; property int idx
    Text { anchors.centerIn: parent; text: slot ? slot.kind : ""; color: Pal.text; textFormat: Text.PlainText } }
