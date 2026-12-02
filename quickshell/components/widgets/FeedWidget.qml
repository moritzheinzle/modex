import QtQuick
import "../../core"

// Sanitized live API feed widget (Weather/AQ, Verbundlinie Transit, News, Finance, Arch Updates, GitHub, Email, Calendar).
Column {
    id: w
    property var wd: ({})
    spacing: Theme.sp(8)

    Row {
        width: parent.width
        spacing: Theme.sp(8)
        Rectangle {
            width: Theme.sp(8); height: width; radius: width / 2
            color: Theme.accent
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: String(w.wd.provider || "Feed").replace(/_/g, " ").toUpperCase()
            color: Theme.accent
            font.family: Theme.font; font.pixelSize: Theme.sp(11); font.weight: Font.DemiBold
            textFormat: Text.PlainText; renderType: Text.NativeRendering
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    Text {
        visible: text !== ""
        width: parent.width
        text: String(w.wd.summary || "")
        color: Theme.text
        font.family: Theme.font; font.pixelSize: Theme.sp(14); font.weight: Font.Medium
        wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
        textFormat: Text.PlainText; renderType: Text.NativeRendering
    }

    Column {
        width: parent.width
        spacing: Theme.sp(5)
        visible: Array.isArray(w.wd.items) && w.wd.items.length > 0
        Repeater {
            model: Array.isArray(w.wd.items) ? w.wd.items : []
            Item {
                required property var modelData
                width: w.width
                height: Math.max(Theme.sp(20), valTxt.implicitHeight)
                Text {
                    id: lblTxt
                    width: Math.min(implicitWidth, w.width * 0.42)
                    text: String(parent.modelData.label || "")
                    color: Theme.muted
                    font.family: Theme.font; font.pixelSize: Theme.sp(12); font.weight: Font.Medium
                    elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering
                }
                Text {
                    id: valTxt
                    x: lblTxt.width + Theme.sp(10)
                    width: Math.max(Theme.sp(40), w.width - x)
                    text: String(parent.modelData.value || "")
                    color: Theme.text
                    font.family: Theme.font; font.pixelSize: Theme.sp(12)
                    wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                    textFormat: Text.PlainText; renderType: Text.NativeRendering
                }
            }
        }
    }
}
