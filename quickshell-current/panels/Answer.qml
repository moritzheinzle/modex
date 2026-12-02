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
    signal newChat()
    property bool copied: false
    Timer { id: copiedT; interval: 1200; onTriggered: a.copied = false }
    implicitHeight: Math.min(maxH, col.implicitHeight + 8)
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    onContentHeightChanged: if (AiService.busy && contentHeight > height) contentY = contentHeight - height
    Column {
        id: col; x: 6; width: Math.max(40, a.width - 12); spacing: 14

        // Prompt header
        Item {
            visible: AiService.prompt !== ""
            width: col.width; height: Math.max(20, pq.implicitHeight)
            Text { id: pq; width: col.width - (pm.visible ? pm.width + 10 : 0); text: AiService.prompt; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                color: Pal.text; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold; textFormat: Text.PlainText; renderType: Text.NativeRendering }
            CText { id: pm; visible: AiService.model !== "" || AiService.tier !== ""; x: col.width - width; y: 0; text: (AiService.tier !== "" ? (AiService.tier === "Balanced" ? "Deep" : AiService.tier) + " · " : "") + AiService.model; px: 12; color: AiService.tier === "Local" ? Pal.ok : Pal.muted; maxW: 200 }
        }

        // the steps: one line per tool action, the running one last
        Column {
            width: col.width; spacing: 3; visible: AiService.tools.length > 0
            Repeater {
                model: AiService.tools
                Row {
                    required property var modelData
                    required property int index
                    readonly property bool running: AiService.busy && index === AiService.tools.length - 1
                    spacing: 8; height: 18
                    Rectangle { y: 7; width: 5; height: 5; radius: 3; color: parent.running ? Pal.accent : Pal.muted }
                    CText { boxH: 18; text: parent.modelData.label || ""; px: 12; color: parent.running ? Pal.text : Pal.muted; maxW: Math.max(40, col.width - 14) }
                }
            }
        }

        // Structured widgets (card, weather, timer, math, system, list, files)
        Repeater {
            model: AiService.widgets
            Item {
                id: wi
                required property var modelData
                width: col.width; height: wc.implicitHeight + 6
                readonly property var d: modelData.data || ({})
                readonly property string k: modelData.kind || ""
                Column {
                    id: wc; x: 0; y: 2; width: parent.width; spacing: 6

                    // Header line
                    Item {
                        width: wc.width; height: Math.max(20, hdrTitle.implicitHeight)
                        Row {
                            spacing: 6; width: wc.width
                            CText { visible: wi.k === "card" && (wi.d.icon || "") !== ""; text: wi.d.icon || ""; px: 14; color: Pal.accent; maxW: 24 }
                            Text {
                                id: hdrTitle
                                width: wc.width - (wi.k === "card" && (wi.d.icon || "") !== "" ? 26 : 0) - (subPill.visible ? subPill.width + 8 : 0)
                                text: wi.k === "weather" ? ((wi.d.location || "Weather") + (wi.d.assumed ? " · assumed" : "") + "   " + Math.round(wi.d.tempC || 0) + "°  " + (wi.d.condition || ""))
                                    : wi.k === "timer" ? "Timer"
                                    : wi.k === "math" ? (wi.d.input || "Result")
                                    : wi.k === "system" ? "System"
                                    : wi.k === "files" ? ("Files" + (wi.d.count > 0 ? " (" + wi.d.count + (wi.d.truncated ? "+" : "") + ")" : ""))
                                    : wi.k === "sources" ? "Sources"
                                    : wi.k === "feed" ? String(wi.d.provider || "Feed").replace(/_/g, " ").toUpperCase()
                                    : wi.k === "spotify" ? (wi.d.title ? (wi.d.title + (wi.d.artist ? " — " + wi.d.artist : "")) : "Spotify")
                                    : (wi.d.title || wi.k)
                                color: Pal.text; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold
                                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering
                            }
                        }
                        CText { id: subPill; visible: wi.k === "card" && (wi.d.subtitle || "") !== ""; x: wc.width - width; y: 0; text: wi.d.subtitle || ""; px: 12; color: Pal.muted; maxW: wc.width * 0.48 }
                    }

                    // Weather body
                    CText { visible: wi.k === "weather"; text: "H " + Math.round(wi.d.highC || 0) + "°  L " + Math.round(wi.d.lowC || 0) + "°  ·  Feels " + Math.round(wi.d.feelsLikeC || 0) + "°, wind " + Math.round(wi.d.windKmh || 0) + " km/h, humidity " + Math.round(wi.d.humidityPct || 0) + "%"; px: 12; color: Pal.muted; maxW: wc.width }
                    CText { visible: wi.k === "weather" && Array.isArray(wi.d.forecast) && wi.d.forecast.length > 0
                        text: (wi.d.forecast || []).slice(0, 4).map(f => (f.date || "").slice(5) + " " + Math.round(f.lowC || 0) + "/" + Math.round(f.highC || 0) + "°").join("   "); px: 12; color: Pal.muted; maxW: wc.width }

                    // Live feed body
                    CText { visible: wi.k === "feed" && (wi.d.summary || "") !== ""; text: wi.d.summary || ""; px: 12; color: Pal.muted; maxW: wc.width }
                    Repeater {
                        model: wi.k === "feed" && Array.isArray(wi.d.items) ? wi.d.items : []
                        CText { required property var modelData; text: (modelData.label ? modelData.label + "  ·  " : "") + (modelData.value || ""); px: 12; color: Pal.text; maxW: wc.width }
                    }

                    // Spotify body
                    CText { visible: wi.k === "spotify" && ((wi.d.album || "") !== "" || (wi.d.device || "") !== "")
                        text: [wi.d.album || "", wi.d.device || ""].filter(x => x !== "").join("  ·  "); px: 12; color: Pal.muted; maxW: wc.width }
                    Repeater {
                        model: wi.k === "spotify" && Array.isArray(wi.d.tracks) ? wi.d.tracks : []
                        CText { required property var modelData; text: "♫  " + (modelData.name || "") + " — " + (modelData.artist || ""); px: 12; color: Pal.text; maxW: wc.width }
                    }

                    // Timer body
                    Repeater {
                        model: wi.k === "timer" ? (wi.d.timers || []) : []
                        Item {
                            id: tr; required property var modelData
                            width: wc.width; height: 24
                            readonly property int secs: { const _ = AiService.nowSec; return AiService.timerLeft(modelData); }
                            readonly property bool done: modelData.status === "done" || secs <= 0
                            CText { text: (modelData.label !== "" ? modelData.label + "  " : "") + (tr.done ? "Time is up" : AiService.fmtLeft(tr.secs)); color: tr.done ? Pal.good : Pal.text; bold: true; maxW: wc.width - 28; boxH: 24 }
                            Item { x: wc.width - 22; y: 1; width: 22; height: 22
                                Icon { anchors.centerIn: parent; size: 13; name: "close"; color: Pal.muted }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AiService.removeTimer(tr.modelData.id) } }
                        }
                    }

                    // Math body
                    Item {
                        visible: wi.k === "math"; width: wc.width; height: 26
                        CText { text: "= " + (wi.d.result || "") + (wi.d.numeric && wi.d.numeric !== wi.d.result ? "  (≈ " + wi.d.numeric + ")" : ""); px: 14; bold: true; maxW: wc.width - 30; boxH: 26 }
                        Item { x: wc.width - 24; y: 1; width: 24; height: 24
                            Icon { anchors.centerIn: parent; size: 14; name: "copy"; color: Pal.muted }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Pocket.copyText(wi.d.result || "") } }
                    }

                    // System body
                    CText { visible: wi.k === "system"
                        text: "CPU load " + Number(wi.d.load1 || 0).toFixed(2) + "   RAM " + Math.round(wi.d.ramPct || 0) + "%   Disk " + Math.round(wi.d.diskPct || 0) + "%" + (wi.d.hasBattery ? "   Battery " + Math.round(wi.d.batteryPct || 0) + "%" : "")
                        px: 12; color: Pal.muted; maxW: wc.width }

                    // Card key-value items (WhatsApp, email, calendar, conversions, world clock)
                    Repeater {
                        model: wi.k === "card" ? (wi.d.items || []).slice(0, 12) : []
                        Item {
                            id: ci; required property var modelData
                            readonly property string lbl: modelData.label || ""
                            readonly property string val: modelData.value || ""
                            readonly property real lw: lbl !== "" && val !== "" ? Math.min(130, Math.round(wc.width * 0.34)) : 0
                            width: wc.width; height: Math.max(20, cv.implicitHeight + 2)
                            CText { visible: ci.lbl !== ""; width: ci.lw > 0 ? ci.lw : wc.width; maxW: ci.lw > 0 ? ci.lw : wc.width; text: ci.lbl; px: 12; color: Pal.muted; boxH: 20 }
                            Text {
                                id: cv
                                x: ci.lw > 0 ? ci.lw + 10 : 0
                                y: 2
                                width: Math.max(40, wc.width - x)
                                text: ci.val
                                color: Pal.text; font.family: "Inter"; font.pixelSize: 14
                                wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering
                            }
                        }
                    }

                    // Checklist / to-do items
                    Repeater {
                        model: wi.k === "list" ? (wi.d.items || []).slice(0, 12) : []
                        Item {
                            id: li; required property var modelData
                            width: wc.width; height: Math.max(22, lt.implicitHeight + 4)
                            Icon { x: 0; y: 3; size: 15; name: li.modelData.done ? "check" : "circle"; color: li.modelData.done ? Pal.good : Pal.muted }
                            Text {
                                id: lt; x: 22; y: 2; width: Math.max(40, wc.width - 22)
                                text: (li.modelData.text || "") + (li.modelData.sub ? " — " + li.modelData.sub : "")
                                color: li.modelData.done ? Pal.muted : Pal.text
                                font.family: "Inter"; font.pixelSize: 14; font.strikeout: li.modelData.done === true
                                wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering
                            }
                        }
                    }

                    // Files items (clickable -> AiService.openFile)
                    Repeater {
                        model: wi.k === "files" ? (wi.d.items || []).slice(0, 8) : []
                        Item {
                            id: fi; required property var modelData
                            width: wc.width; height: 26
                            Rectangle { anchors.fill: parent; radius: 6; color: Pal.chipHover; opacity: fm.containsMouse ? 1 : 0 }
                            Icon { x: 4; y: 5; size: 16; name: (fi.modelData.kind === "dir" || fi.modelData.kind === "folder") ? "folder" : "file"; color: Pal.muted }
                            CText { x: 26; y: 3; boxH: 20; text: fi.modelData.name || ""; maxW: Math.max(40, wc.width * 0.48); px: 14 }
                            CText { x: wc.width - width - 4; y: 3; boxH: 20; text: fi.modelData.dir || fi.modelData.path || ""; px: 12; color: Pal.muted; maxW: Math.max(40, wc.width * 0.42); elide: Text.ElideMiddle }
                            MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; enabled: !!fi.modelData.path; cursorShape: Qt.PointingHandCursor; onClicked: AiService.openFile(fi.modelData.path) }
                        }
                    }

                    // Web sources (clickable -> AiService.openUrl)
                    Repeater {
                        model: wi.k === "sources" ? (wi.d.items || []) : []
                        Item {
                            id: so; required property var modelData
                            width: wc.width; height: 26
                            Rectangle { anchors.fill: parent; radius: 6; color: Pal.chipHover; opacity: sm.containsMouse ? 1 : 0 }
                            CText { x: 4; y: 3; boxH: 20; text: so.modelData.title || so.modelData.host || ""; maxW: Math.max(40, wc.width * 0.55); px: 14 }
                            CText { x: wc.width - width - 4; y: 3; boxH: 20; text: so.modelData.host || ""; px: 12; color: Pal.muted; maxW: Math.max(40, wc.width * 0.4) }
                            MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: AiService.openUrl(so.modelData.url) }
                        }
                    }

                    // Card / List footer
                    CText { visible: (wi.k === "card" || wi.k === "list") && (wi.d.footer || "") !== ""; text: wi.d.footer || ""; px: 12; color: Pal.muted; maxW: wc.width }
                }
            }
        }

        // Busy status
        CText { visible: AiService.busy && AiService.status !== ""; text: AiService.status; px: 12; color: Pal.muted; maxW: col.width }

        // Streamed deltas & final response
        Text {
            visible: AiService.response !== ""
            width: col.width; text: AiService.response
            wrapMode: Text.Wrap; color: Pal.text; font.pixelSize: 14; font.family: "Inter"; lineHeight: 1.25
            textFormat: Text.PlainText; renderType: Text.NativeRendering
        }

        // a rewritten or translated text is there to be taken along
        Rectangle {
            visible: AiService.copyable && AiService.response !== "" && !AiService.busy
            width: cpTx.width + 28; height: 30; radius: 15; color: cpMa.containsMouse ? Pal.chipHover : Pal.accent
            CText { id: cpTx; anchors.centerIn: parent; boxH: 20; text: a.copied ? "Copied" : "Copy"; bold: true; color: cpMa.containsMouse ? Pal.text : Pal.accentText }
            MouseArea { id: cpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Pocket.copyText(AiService.response); a.copied = true; copiedT.restart(); } }
        }

        // Error + Retry
        Item {
            visible: AiService.error !== ""
            width: col.width; height: Math.max(24, errTx.implicitHeight)
            Text { id: errTx; width: col.width - (retBtn.visible ? 64 : 0); text: AiService.error; color: Pal.bad; font.family: "Inter"; font.pixelSize: 14; wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering }
            Item { id: retBtn; visible: !AiService.busy && AiService.lastPrompt !== ""; x: col.width - width; y: 0; width: 54; height: 24
                Rectangle { anchors.fill: parent; radius: 12; color: Pal.chip }
                CText { anchors.centerIn: parent; width: 54; hAlign: Text.AlignHCenter; maxW: 54; text: "Retry"; color: Pal.accent; px: 12; boxH: 24 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AiService.retry() } }
        }

        Repeater {
            model: AiService.remembered
            Item {
                id: mem
                required property var modelData
                required property int index
                width: col.width; height: 28
                CText { y: 4; text: (mem.modelData.state === "undone" ? "Removed from memory: " : mem.modelData.state === "kept" ? "Still in memory: " : "Saved to memory: ") + mem.modelData.text; px: 12; color: Pal.muted; maxW: col.width - 76 }
                Rectangle { visible: mem.modelData.state === ""; anchors.right: parent.right; width: 62; height: 28; radius: 14; color: um.containsMouse ? Pal.chipHover : Pal.chip
                    CText { anchors.centerIn: parent; text: "Undo"; px: 12 }
                    MouseArea { id: um; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: AiService.undoRemember(mem.index) } }
            }
        }

        // Confirm prompt: full command plain, Run arms 700 ms after appearing
        Item {
            id: cc; visible: AiService.attention; width: col.width; height: visible ? cb.implicitHeight + 20 : 0
            property bool armed: false
            property string cmd: AiService.confirmCmd
            onCmdChanged: { armed = false; if (cmd !== "") armT.restart(); }
            Component.onCompleted: if (cmd !== "") armT.restart()
            Timer { id: armT; interval: 700; onTriggered: cc.armed = true }
            Column {
                id: cb; x: 12; y: 10; width: Math.max(40, parent.width - 24); spacing: 6
                CText { text: AiService.confirmTool ? "Allow this action?" : "Run this command?"; color: Pal.warn; bold: true }
                Text { visible: AiService.confirmReason !== ""; width: cb.width; text: AiService.confirmReason; color: Pal.muted; font.family: "Inter"; font.pixelSize: 12; wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering }
                Rectangle {
                    width: cb.width; height: ct.implicitHeight + 12; radius: 6; color: Qt.rgba(0, 0, 0, 0.25)
                    TextEdit { id: ct; x: 6; y: 6; width: parent.width - 12; readOnly: true; selectByMouse: true; text: AiService.confirmCmd; textFormat: TextEdit.PlainText; wrapMode: TextEdit.WrapAnywhere; color: Pal.text; font.family: "monospace"; font.pixelSize: 12 }
                }
                Row {
                    spacing: 8
                    Item {
                        width: 74; height: 30; opacity: cc.armed ? 1 : 0.45
                        Rectangle { anchors.fill: parent; radius: 15; color: cc.armed ? Pal.accent : Pal.chipHover }
                        CText { anchors.centerIn: parent; width: 74; hAlign: Text.AlignHCenter; maxW: 74; boxH: 30; text: cc.armed ? (AiService.confirmTool ? "Allow" : "Run") : "Wait"; color: cc.armed ? Pal.accentText : Pal.text; bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: cc.armed ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (cc.armed) AiService.runConfirmed() }
                    }
                    Item {
                        width: 74; height: 30
                        Rectangle { anchors.fill: parent; radius: 15; color: Pal.chip; }
                        CText { anchors.centerIn: parent; width: 74; hAlign: Text.AlignHCenter; maxW: 74; boxH: 30; text: "Cancel" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AiService.declineConfirm() }
                    }
                }
            }
        }

        // Command output
        Text {
            visible: AiService.runOutput !== ""; width: col.width; text: AiService.runOutput
            color: Pal.muted; font.family: "monospace"; font.pixelSize: 12
            wrapMode: Text.WrapAnywhere; maximumLineCount: 8; elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering
        }

        // Actions
        Row {
            spacing: 14; visible: !AiService.busy && (AiService.response !== "" || AiService.widgets.length > 0 || AiService.error !== "")
            Item { visible: !AiService.busy && AiService.response !== "" && !AiService.copyable; width: 52; height: 22; CText { text: a.copied ? "Copied" : "Copy"; color: a.copied ? Pal.accent : Pal.muted; px: 12; boxH: 22 } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Pocket.copyText(AiService.response); a.copied = true; copiedT.restart(); } } }
            Item { visible: !AiService.busy && AiService.lastPrompt !== ""; width: 44; height: 22; CText { text: "Retry"; color: Pal.muted; px: 12; boxH: 22 } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AiService.retry() } }
            Item { visible: !AiService.busy; width: 70; height: 22; CText { text: "New chat"; color: Pal.muted; px: 12; boxH: 22 } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: a.newChat() } }
        }
    }
}
