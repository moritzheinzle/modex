import QtQuick
import "../core"
import "../services"

// Pick a region of the screen to ask about.
Btn {
    width: row.implicitWidth + Theme.sp(22); height: Theme.sp(28); radius: height / 2
    onClicked: AiInput.pickScreen()
    Accessible.name: "Ask about a screen region"
    Row { id: row; anchors.centerIn: parent; height: Theme.sp(16); spacing: Theme.sp(6)
        Icon { anchors.verticalCenter: parent.verticalCenter; name: "camera"; size: Theme.sp(14); color: Theme.muted }
        Text { anchors.verticalCenter: parent.verticalCenter; text: "Screen"; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); textFormat: Text.PlainText; renderType: Text.NativeRendering } }
}
