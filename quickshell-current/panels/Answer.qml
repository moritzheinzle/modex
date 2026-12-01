import QtQuick
import "../core"
import "../services"
import "../ui"

// What the assistant returned: tool pills, widgets, streamed text, errors, the confirm card, command output.
// All text is plain; nothing is interpreted and no URL is loaded.
Flickable {
    id: a
    property real maxH: 400
    property var field: null
    implicitHeight: Math.min(maxH, col.implicitHeight + 8)
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    onContentHeightChanged: if (AiService.busy && contentHeight > height) contentY = contentHeight - height
    Column { id: col; x: 6; width: a.width - 12; spacing: 8
        Flow { width: col.width; spacing: 6; visible: AiService.tools.length > 0
            Repeater { model: AiService.tools
                Rectangle { required property var modelData; height: 22; width: tl.width + 18; radius: 11; color: Pal.chip
                    CText { id: tl; x: 9; y: 1; boxH: 20; text: modelData.label; px: 11; color: Pal.muted; maxW: 220 } } } }
        Repeater { model: AiService.widgets
            Item { id: wi; required property var modelData; width: col.width; height: wc.implicitHeight + 16
                readonly property var d: modelData.data
                Rectangle { anchors.fill: parent; radius: 12; color: Pal.chip }
                Column { id: wc; x: 12; y: 8; width: parent.width - 24; spacing: 2
                    CText { text: wi.modelData.kind === "weather" ? wi.d.location + "  " + Math.round(wi.d.tempC) + "°  " + wi.d.condition
                        : wi.modelData.kind === "timer" ? "Timer" : wi.modelData.kind === "math" ? wi.d.input : wi.modelData.kind === "system" ? "System"
                        : (wi.d.title || wi.modelData.kind); bold: true; maxW: wc.width }
                    CText { visible: wi.modelData.kind === "weather"; text: wi.d.forecast ? wi.d.forecast.slice(0, 4).map(f => f.date.slice(5) + " " + Math.round(f.lowC) + "/" + Math.round(f.highC) + "°").join("   ") : ""; px: 12; color: Pal.muted; maxW: wc.width }
                    CText { visible: wi.modelData.kind === "weather"; text: "Feels " + Math.round(wi.d.feelsLikeC || 0) + "°, wind " + Math.round(wi.d.windKmh || 0) + " km/h, humidity " + Math.round(wi.d.humidityPct || 0) + " %"; px: 12; color: Pal.muted; maxW: wc.width }
                    Repeater { model: wi.modelData.kind === "timer" ? (wi.d.timers || []) : []
                        CText { required property var modelData; text: (modelData.label !== "" ? modelData.label + "  " : "") + AiService.fmtLeft(AiService.timerLeft(modelData)); maxW: wc.width } }
                    CText { visible: wi.modelData.kind === "math"; text: "= " + (wi.d.result || "") + (wi.d.numeric && wi.d.numeric !== wi.d.result ? "  (" + wi.d.numeric + ")" : ""); maxW: wc.width }
                    CText { visible: wi.modelData.kind === "system"; text: "CPU load " + (wi.d.load1 || 0) + "   RAM " + (wi.d.ramPct || 0) + " %   Disk " + (wi.d.diskPct || 0) + " %"; px: 12; color: Pal.muted; maxW: wc.width }
                    Repeater { model: (wi.modelData.kind === "card" || wi.modelData.kind === "list" || wi.modelData.kind === "files") ? (wi.d.items || []).slice(0, 8) : []
                        Item { required property var modelData; width: wc.width; height: 24
                            CText { text: modelData.label || modelData.text || modelData.name || ""; maxW: wc.width * 0.6; px: 13 }
                            CText { x: wc.width - width; text: modelData.value || modelData.sub || ""; px: 12; color: Pal.muted; maxW: wc.width * 0.4 }
                            MouseArea { anchors.fill: parent; enabled: modelData.path !== undefined; cursorShape: Qt.PointingHandCursor; onClicked: AiService.openFile(modelData.path) } } }
                } } }
        CText { visible: AiService.busy && AiService.status !== ""; text: AiService.status; px: 12; color: Pal.muted; maxW: col.width }
        Text { visible: AiService.response !== ""; width: col.width; text: AiService.response; wrapMode: Text.Wrap; color: Pal.text; font.pixelSize: 15; font.family: "Inter"; lineHeight: 1.15; textFormat: Text.PlainText }
        Row { visible: AiService.error !== ""; spacing: 10
            CText { text: AiService.error; color: Pal.bad; maxW: col.width - 80; px: 13 }
            Item { visible: !AiService.busy && AiService.lastPrompt !== ""; width: 50; height: 24
                CText { text: "Retry"; color: Pal.accent; px: 13; boxH: 24 } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AiService.retry() } } }
        // confirm: the full command, plain; Run arms 700 ms after it appears
        Item { id: cc; visible: AiService.attention; width: col.width; height: visible ? cb.implicitHeight + 20 : 0
            property bool armed: false
            property string cmd: AiService.confirmCmd
            onCmdChanged: { armed = false; if (cmd !== "") armT.restart(); }
            Timer { id: armT; interval: 700; onTriggered: cc.armed = true }
            Rectangle { anchors.fill: parent; radius: 12; color: Pal.chip; border.width: 1; border.color: Pal.warn }
            Column { id: cb; x: 12; y: 10; width: parent.width - 24; spacing: 6
                CText { text: "Run this command?"; color: Pal.warn; bold: true }
                CText { visible: AiService.confirmReason !== ""; text: AiService.confirmReason; px: 12; color: Pal.muted; maxW: cb.width }
                Rectangle { width: cb.width; height: ct.implicitHeight + 12; radius: 6; color: Qt.rgba(0, 0, 0, 0.25)
                    TextEdit { id: ct; x: 6; y: 6; width: parent.width - 12; readOnly: true; selectByMouse: true; text: AiService.confirmCmd; textFormat: TextEdit.PlainText; wrapMode: TextEdit.WrapAnywhere; color: Pal.text; font.family: "monospace"; font.pixelSize: 12 } }
                Row { spacing: 8
                    Item { width: 74; height: 30; opacity: cc.armed ? 1 : 0.45
                        Rectangle { anchors.fill: parent; radius: 15; color: cc.armed ? Pal.accent : Pal.chipHover }
                        CText { anchors.centerIn: parent; width: 74; hAlign: Text.AlignHCenter; maxW: 74; boxH: 30; text: cc.armed ? "Run" : "Wait"; color: cc.armed ? Pal.accentText : Pal.text; bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (cc.armed) AiService.runConfirmed() } }
                    Item { width: 74; height: 30
                        Rectangle { anchors.fill: parent; radius: 15; color: Pal.chip }
                        CText { anchors.centerIn: parent; width: 74; hAlign: Text.AlignHCenter; maxW: 74; boxH: 30; text: "Cancel" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AiService.declineConfirm() } } } } }
        CText { visible: AiService.runOutput !== ""; text: AiService.runOutput; px: 12; color: Pal.muted; maxW: col.width }
        Row { spacing: 14; visible: AiService.busy || AiService.response !== ""
            Item { visible: AiService.busy; width: 44; height: 22; CText { text: "Stop"; color: Pal.bad; px: 12; boxH: 22 } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AiService.cancel() } }
            Item { visible: !AiService.busy && AiService.response !== ""; width: 44; height: 22; CText { text: "Copy"; color: Pal.muted; px: 12; boxH: 22 } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Pocket.copyText(AiService.response) } }
            Item { visible: !AiService.busy; width: 70; height: 22; CText { text: "New chat"; color: Pal.muted; px: 12; boxH: 22 } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AiService.newChat() } } }
    }
}
