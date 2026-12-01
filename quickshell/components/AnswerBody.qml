import QtQuick
import "../core"
import "../services"
import "widgets"
import "."

// Everything the assistant returned for the current turn, as plain text on the surface: widgets, the answer, one calm error line, the
// confirmation and command output, with the steps the assistant took and what it saved to memory (with Undo). It scrolls with soft
// fading edges. A Stop button shows while busy; copy, retry and new chat fade in on hover (or when `showActs`). Everything is plain text.
Item {
    id: b
    property real maxH: Theme.sp(420)
    property bool showActs: false
    signal newChat()
    readonly property bool hasBody: AiService.widgets.length > 0 || AiService.response !== "" || AiService.error !== "" || AiService.attention || AiService.runOutput !== "" || AiService.tools.length > 0 || AiService.remembered.length > 0
    readonly property bool actsOn: (hh.hovered || showActs) && hasBody
    readonly property bool lowQuota: AiService.dayLeft >= 0 && (AiService.dayLeft < 10 || AiService.minuteLeft === 0)
    readonly property real barH: Theme.sp(32)
    readonly property bool barOn: hasBody || AiService.busy
    implicitHeight: fl.height + (barOn ? barH : 0)
    HoverHandler { id: hh }

    Flickable {
        id: fl
        width: parent.width
        clip: true; boundsBehavior: Flickable.StopAtBounds
        contentWidth: width; contentHeight: col.implicitHeight
        interactive: contentHeight > height + 1
        property real smooth: Math.min(Math.max(0, b.maxH - (b.barOn ? b.barH : 0)), col.implicitHeight)
        Behavior on smooth { enabled: Theme.motion && AiService.busy; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        height: smooth
        readonly property bool overflow: contentHeight > height + 1
        onContentHeightChanged: if (AiService.busy && overflow) contentY = contentHeight - height
        layer.enabled: overflow
        layer.effect: EdgeFade { feather: Qt.vector4d(Math.min(1, fl.contentY / 16) * Theme.sp(24), 0, Math.min(1, Math.max(0, fl.contentHeight - fl.height - fl.contentY) / 16) * Theme.sp(24), 0) }
        Column {
            id: col
            width: fl.width
            spacing: Theme.sp(16)
            // the steps: one line per tool action, the running one last
            Column { width: parent.width; spacing: Theme.sp(3); visible: AiService.tools.length > 0
                Repeater { model: AiService.tools
                    Row { required property var modelData; required property int index; spacing: Theme.sp(8)
                        readonly property bool running: AiService.busy && index === AiService.tools.length - 1
                        Rectangle { width: Theme.sp(5); height: width; radius: width / 2; color: parent.running ? Theme.accent : Theme.muted; anchors.verticalCenter: parent.verticalCenter }
                        Text { width: Math.min(implicitWidth, col.width - Theme.sp(13)); text: parent.modelData.label; color: parent.running ? Theme.text : Theme.muted; elide: Text.ElideRight
                            font.family: Theme.font; font.pixelSize: Theme.sp(12); textFormat: Text.PlainText; renderType: Text.NativeRendering } } } }
            WidgetStack { width: parent.width; visible: AiService.widgets.length > 0 }
            // the answer: 16 px, line height 1.5, at most 62 characters per line; under 60 characters it is 22 px medium. New text fades in per chunk.
            Item { id: ans; visible: AiService.response !== ""; width: parent.width; height: txt.implicitHeight
                readonly property bool shortAns: AiService.response.length < 60 && AiService.response.indexOf("\n") < 0
                readonly property int px: shortAns ? Theme.sp(22) : Theme.sp(16)
                FontMetrics { id: fm; font.family: Theme.font; font.pixelSize: ans.px; font.weight: ans.shortAns ? Font.Medium : Font.Normal }
                readonly property real colW: Math.min(width, Math.max(Theme.sp(200), Math.round(fm.averageCharacterWidth * 62)))
                property string stable: ""
                property string seen: ""
                property real fresh: 1
                NumberAnimation { id: fadeIn; target: ans; property: "fresh"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic; onFinished: ans.stable = AiService.response }
                Connections { target: AiService
                    function onResponseChanged() {
                        const r = AiService.response;
                        if (!Theme.motion || !AiService.busy || r === "" || r.length < ans.seen.length) { ans.stable = r; ans.fresh = 1; fadeIn.stop(); }
                        else { ans.stable = ans.seen; ans.fresh = 0; fadeIn.restart(); }
                        ans.seen = r;
                    }
                    function onBusyChanged() { if (!AiService.busy) { fadeIn.stop(); ans.stable = AiService.response; ans.fresh = 1; } } }
                Text { id: txt; width: ans.colW; text: AiService.response; opacity: ans.fresh
                    color: Theme.text; font.family: Theme.font; font.pixelSize: ans.px; font.weight: ans.shortAns ? Font.Medium : Font.Normal
                    lineHeight: ans.shortAns ? 1.2 : 1.5; wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering }
                Text { visible: ans.fresh < 1; width: ans.colW; text: ans.stable
                    color: Theme.text; font: txt.font; lineHeight: txt.lineHeight; wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering }
            }
            Btn { visible: AiService.copyable && AiService.response !== "" && !AiService.busy
                property bool done: false
                width: cpy.implicitWidth + Theme.sp(28); height: Theme.sp(30); radius: height / 2
                onClicked: { Island.copy(AiService.response); done = true; }
                Connections { target: AiService; function onResponseChanged() { copyBtn.done = false; } }
                id: copyBtn
                Text { id: cpy; anchors.centerIn: parent; text: copyBtn.done ? "Copied" : "Copy"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(13); font.weight: Font.Medium; textFormat: Text.PlainText; renderType: Text.NativeRendering } }
            Item { visible: AiService.error !== ""; width: parent.width; height: er.implicitHeight
                Text { id: er; width: parent.width - rt.implicitWidth - Theme.sp(16); text: AiService.error; color: Theme.bad; wrapMode: Text.Wrap; textFormat: Text.PlainText
                    font.family: Theme.font; font.pixelSize: Theme.sp(14); renderType: Text.NativeRendering }
                Text { id: rt; anchors.right: parent.right; text: "Retry"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(13); font.weight: Font.Medium
                    opacity: b.actsOn && !AiService.busy && AiService.lastPrompt !== "" ? 1 : 0; Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 140 } }
                    MouseArea { anchors.fill: parent; anchors.margins: -Theme.sp(6); enabled: parent.opacity > 0.5; cursorShape: Qt.PointingHandCursor; onClicked: AiService.retry() } } }
            Repeater { model: AiService.remembered
                Item { required property var modelData; required property int index; width: col.width; height: Theme.sp(28)
                    Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width - undo.width - Theme.sp(12); elide: Text.ElideRight; color: Theme.muted
                        text: (parent.modelData.state === "undone" ? "Removed from memory: " : parent.modelData.state === "kept" ? "Still in memory: " : "Saved to memory: ") + parent.modelData.text
                        font.family: Theme.font; font.pixelSize: Theme.sp(12); textFormat: Text.PlainText; renderType: Text.NativeRendering }
                    Btn { id: undo; anchors.right: parent.right; visible: parent.modelData.state === ""; width: visible ? ut.implicitWidth + Theme.sp(22) : 0; height: Theme.sp(26); radius: height / 2
                        onClicked: AiService.undoRemember(parent.index)
                        Text { id: ut; anchors.centerIn: parent; text: "Undo"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(12); textFormat: Text.PlainText } } } }
            ConfirmCard { visible: AiService.attention; width: parent.width }
            Text { visible: AiService.runOutput !== ""; width: parent.width; text: AiService.runOutput; color: Theme.muted; wrapMode: Text.Wrap; textFormat: Text.PlainText
                font.family: Theme.font; font.pixelSize: Theme.sp(12); maximumLineCount: 8; elide: Text.ElideRight; renderType: Text.NativeRendering }
        }
    }
    // quota only when it is nearly gone
    Text { visible: b.lowQuota && b.barOn; anchors.left: parent.left; anchors.verticalCenter: bar.verticalCenter
        text: AiService.minuteLeft === 0 ? "Rate limit reached, " + AiService.dayLeft + " left today" : AiService.dayLeft + " left today"
        color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(11); textFormat: Text.PlainText }
    Btn { visible: AiService.busy; anchors.right: parent.right; y: fl.height + Theme.sp(4); height: Theme.sp(28); width: stopRow.implicitWidth + Theme.sp(24); radius: height / 2
        onClicked: AiService.cancel(); Accessible.name: "stop"
        Row { id: stopRow; anchors.centerIn: parent; spacing: Theme.sp(6)
            Icon { name: "stop"; size: Theme.sp(12); anchors.verticalCenter: parent.verticalCenter }
            Text { text: "Stop"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(12); font.weight: Font.Medium; textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter } } }
    Row { id: bar; visible: b.barOn && !AiService.busy; anchors.right: parent.right; y: fl.height + Theme.sp(4); height: Theme.sp(28); spacing: Theme.sp(2)
        opacity: b.actsOn ? 1 : 0
        Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 160 } }
        Repeater {
            model: [{ i: "copy", a: "copy" }, { i: "retry", a: "retry" }, { i: "plus", a: "new" }]
            Item { required property var modelData; width: Theme.sp(28); height: width
                Rectangle { anchors.fill: parent; radius: Theme.sp(8); color: Theme.alpha(Theme.text, 0.06); opacity: am.containsMouse ? 1 : 0 }
                Icon { anchors.centerIn: parent; name: modelData.i; size: Theme.sp(16); color: am.containsMouse ? Theme.text : Theme.muted; check: "box" }
                MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: bar.opacity > 0.5
                    onClicked: {
                        if (modelData.a === "copy") Island.copy(AiService.response);
                        else if (modelData.a === "retry") AiService.retry();
                        else b.newChat();
                    } }
                Accessible.name: modelData.a } }
    }
}
