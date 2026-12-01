import QtQuick
import "../core"
Item { property var field: null; property var slot: null; property int idx: 0
    Text { anchors.centerIn: parent; text: (slot && slot.kind) ? slot.kind : ""; color: Pal.text; textFormat: Text.PlainText } }
