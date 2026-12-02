import QtQuick
import "../core"
import "../services"
import "widgets"
import "."

// Full multi-turn Agent workspace (toggled via the Agent button, Ctrl+Shift+A, or `modex-ctl agent`).
// Keeps the compact single-turn UI intact as the default while offering a scrollable conversation thread,
// live tool timelines, color-coded model tier badge, quick-action chips, and live feed pulse.
Item {
    id: ag
    signal closeAgent()
    function focusInput() { promptField.focusEntry(); }
    readonly property int padX: Theme.sp(22)
    readonly property int padY: Theme.sp(18)

    Column {
        id: rootCol
        x: ag.padX; y: ag.padY
        width: ag.width - 2 * ag.padX
        height: ag.height - 2 * ag.padY
        spacing: Theme.sp(12)

        // ---- Top Agent Header ----
        Item {
            id: hdr
            width: parent.width; height: Theme.sp(30)

            Row {
                spacing: Theme.sp(8)
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    width: Theme.sp(8); height: width; radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: AiService.busy ? Theme.accent : (AiService.error !== "" ? Theme.bad : Theme.ok)
                }
                Text {
                    text: "Agent"
                    color: Theme.text
                    font.family: Theme.font; font.pixelSize: Theme.sp(15); font.weight: Font.DemiBold
                    textFormat: Text.PlainText; renderType: Text.NativeRendering
                    anchors.verticalCenter: parent.verticalCenter
                }
                Rectangle {
                    visible: AiService.tier !== ""
                    width: tierL.implicitWidth + Theme.sp(14); height: Theme.sp(20); radius: height / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.alpha(AiService.tier === "Local" ? Theme.ok : (AiService.tier === "Balanced" ? Theme.accent : Theme.text), 0.14)
                    Text {
                        id: tierL; anchors.centerIn: parent
                        text: AiService.tier === "Balanced" ? "Deep" : AiService.tier
                        color: AiService.tier === "Local" ? Theme.ok : (AiService.tier === "Balanced" ? Theme.accent : Theme.muted)
                        font.family: Theme.font; font.pixelSize: Theme.sp(10); font.weight: Font.DemiBold
                        textFormat: Text.PlainText
                    }
                }
                Text {
                    visible: AiService.history.length > 0
                    text: (AiService.history.length + (AiService.prompt !== "" ? 1 : 0)) + " turns"
                    color: Theme.muted
                    font.family: Theme.font; font.pixelSize: Theme.sp(11)
                    textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.sp(6)
                Btn {
                    width: newL.implicitWidth + Theme.sp(18); height: Theme.sp(26); radius: height / 2
                    onClicked: { AiService.newChat(); promptField.text = ""; promptField.focusEntry(); }
                    Text { id: newL; anchors.centerIn: parent; text: "New"; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(11); font.weight: Font.Medium; textFormat: Text.PlainText }
                }
                Btn {
                    width: cmpL.implicitWidth + Theme.sp(20); height: Theme.sp(26); radius: height / 2
                    onClicked: ag.closeAgent()
                    Text { id: cmpL; anchors.centerIn: parent; text: "Compact"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(11); font.weight: Font.Medium; textFormat: Text.PlainText }
                }
            }
        }

        // ---- Scrollable Multi-Turn Conversation Thread ----
        Flickable {
            id: threadFlick
            width: parent.width
            height: Math.max(Theme.sp(160), rootCol.height - hdr.height - quickBar.height - inputBar.height - 3 * rootCol.spacing)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: threadCol.implicitHeight + Theme.sp(12)
            onContentHeightChanged: if (contentHeight > height) contentY = contentHeight - height

            Column {
                id: threadCol
                width: threadFlick.width
                spacing: Theme.sp(16)

                // Empty state
                Column {
                    width: parent.width; spacing: Theme.sp(6)
                    visible: AiService.history.length === 0 && AiService.prompt === "" && !AiService.busy
                    Item { width: parent.width; height: Theme.sp(18) }
                    Text {
                        width: parent.width
                        text: "Ready for multi-step tasks, desktop control, memory & live feeds."
                        color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(15); font.weight: Font.Medium
                        wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering
                    }
                    Text {
                        width: parent.width
                        text: "Use Ctrl+Shift+A anytime to switch between Agent workspace and Compact mode."
                        color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12)
                        wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering
                    }
                }

                // Past turns from AiService.history
                Repeater {
                    model: AiService.history
                    Column {
                        required property var modelData
                        width: threadCol.width
                        spacing: Theme.sp(8)

                        // User bubble
                        Rectangle {
                            anchors.right: parent.right
                            width: Math.min(parent.width * 0.82, histQ.implicitWidth + Theme.sp(24))
                            height: histQ.implicitHeight + Theme.sp(14)
                            radius: Theme.sp(14)
                            color: Theme.alpha(Theme.accent, 0.14)
                            Text {
                                id: histQ; x: Theme.sp(12); y: Theme.sp(7)
                                width: Math.min(implicitWidth, threadCol.width * 0.82 - Theme.sp(24))
                                text: String(parent.parent.modelData.prompt || "")
                                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(13); font.weight: Font.Medium
                                wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering
                            }
                        }

                        // Compact tool badges for past turn
                        Flow {
                            width: parent.width; spacing: Theme.sp(6)
                            visible: Array.isArray(modelData.tools) && modelData.tools.length > 0
                            Repeater {
                                model: Array.isArray(modelData.tools) ? modelData.tools : []
                                Rectangle {
                                    required property var modelData
                                    width: tlTxt.implicitWidth + Theme.sp(14); height: Theme.sp(20); radius: height / 2
                                    color: Theme.alpha(Theme.text, 0.06)
                                    Text {
                                        id: tlTxt; anchors.centerIn: parent
                                        text: String(parent.modelData.label || "")
                                        color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(10)
                                        textFormat: Text.PlainText
                                    }
                                }
                            }
                        }

                        // Assistant answer for past turn
                        Text {
                            visible: text !== ""
                            width: parent.width
                            text: String(modelData.response || modelData.error || "")
                            color: modelData.error ? Theme.bad : Theme.text
                            font.family: Theme.font; font.pixelSize: Theme.sp(14); lineHeight: 1.45
                            wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering
                        }
                    }
                }

                // ---- Active Current Turn ----
                Column {
                    width: threadCol.width
                    spacing: Theme.sp(10)
                    visible: AiService.prompt !== "" || AiService.busy || AiService.response !== "" || AiService.error !== ""

                    Rectangle {
                        visible: AiService.prompt !== ""
                        anchors.right: parent.right
                        width: Math.min(parent.width * 0.82, curQ.implicitWidth + Theme.sp(24))
                        height: curQ.implicitHeight + Theme.sp(14)
                        radius: Theme.sp(14)
                        color: Theme.alpha(Theme.accent, 0.18)
                        Text {
                            id: curQ; x: Theme.sp(12); y: Theme.sp(7)
                            width: Math.min(implicitWidth, threadCol.width * 0.82 - Theme.sp(24))
                            text: AiService.prompt
                            color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(13); font.weight: Font.Medium
                            wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering
                        }
                    }

                    // Live thinking / step status row
                    Row {
                        width: parent.width; spacing: Theme.sp(10)
                        visible: AiService.busy
                        AiThread {
                            anchors.verticalCenter: parent.verticalCenter
                            amp: Theme.sp(6); maxLen: Theme.sp(90); readyLen: Theme.sp(40)
                            state: AiService.attention ? "confirm" : "thinking"
                            stream: Math.min(1, AiService.response.length / 220)
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - Theme.sp(160)
                            text: AiService.status !== "" ? AiService.status : "Working…"
                            color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12)
                            elide: Text.ElideRight; textFormat: Text.PlainText
                        }
                        Btn {
                            width: stpT.implicitWidth + Theme.sp(18); height: Theme.sp(24); radius: height / 2
                            onClicked: AiService.cancel()
                            Text { id: stpT; anchors.centerIn: parent; text: "Stop"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(11); font.weight: Font.Medium; textFormat: Text.PlainText }
                        }
                    }

                    // Active turn tool steps timeline
                    Column {
                        width: parent.width; spacing: Theme.sp(4)
                        visible: AiService.tools.length > 0
                        Repeater {
                            model: AiService.tools
                            Row {
                                required property var modelData
                                required property int index
                                readonly property bool running: AiService.busy && index === AiService.tools.length - 1
                                spacing: Theme.sp(8)
                                Rectangle { width: Theme.sp(6); height: width; radius: width / 2; color: parent.running ? Theme.accent : Theme.ok; anchors.verticalCenter: parent.verticalCenter }
                                Text {
                                    width: Math.min(implicitWidth, threadCol.width - Theme.sp(16))
                                    text: String(parent.modelData.label || "")
                                    color: parent.running ? Theme.text : Theme.muted
                                    font.family: Theme.font; font.pixelSize: Theme.sp(12)
                                    elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering
                                }
                            }
                        }
                    }

                    WidgetStack { width: parent.width; visible: AiService.widgets.length > 0 }

                    Text {
                        visible: AiService.response !== ""
                        width: parent.width
                        text: AiService.response
                        color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(14); lineHeight: 1.48
                        wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering
                    }

                    Text {
                        visible: AiService.error !== ""
                        width: parent.width
                        text: AiService.error
                        color: Theme.bad; font.family: Theme.font; font.pixelSize: Theme.sp(13)
                        wrapMode: Text.Wrap; textFormat: Text.PlainText; renderType: Text.NativeRendering
                    }

                    Repeater {
                        model: AiService.remembered
                        Item {
                            required property var modelData
                            required property int index
                            width: threadCol.width; height: Theme.sp(26)
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - undoB.width - Theme.sp(10)
                                text: (parent.modelData.state === "undone" ? "Removed: " : "Remembered: ") + parent.modelData.text
                                color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(11)
                                elide: Text.ElideRight; textFormat: Text.PlainText
                            }
                            Btn {
                                id: undoB; anchors.right: parent.right; visible: parent.modelData.state === ""
                                width: visible ? ul.implicitWidth + Theme.sp(18) : 0; height: Theme.sp(24); radius: height / 2
                                onClicked: AiService.undoRemember(parent.index)
                                Text { id: ul; anchors.centerIn: parent; text: "Undo"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(11); textFormat: Text.PlainText }
                            }
                        }
                    }

                    ConfirmCard { visible: AiService.attention; width: parent.width }
                }
            }
        }

        // ---- Quick-Action Chips & Live Feeds Pulse ----
        Column {
            id: quickBar
            width: parent.width; spacing: Theme.sp(6)
            Flow {
                width: parent.width; spacing: Theme.sp(6)
                Repeater {
                    model: [
                        { label: "Briefing", prompt: "Give me a concise briefing from my weather, transit, calendar, news, and arch_pulse feeds" },
                        { label: "Weather", prompt: "weather" },
                        { label: "Transit", prompt: "check my transit departures feed" },
                        { label: "Spotify", prompt: "spotify status" },
                        { label: "News", prompt: "summarize my news feed" },
                        { label: "Updates", prompt: "check my arch_pulse feed" }
                    ]
                    Btn {
                        required property var modelData
                        width: chipT.implicitWidth + Theme.sp(18); height: Theme.sp(24); radius: height / 2
                        onClicked: AiService.ask(modelData.prompt)
                        Text { id: chipT; anchors.centerIn: parent; text: parent.modelData.label; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(11); font.weight: Font.Medium; textFormat: Text.PlainText }
                    }
                }
            }
            Text {
                visible: Feeds.glanceLine !== ""
                width: parent.width
                text: Feeds.glanceLine
                color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(11)
                elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering
            }
        }

        // ---- Bottom Prompt Input Bar ----
        Rectangle {
            id: inputBar
            width: parent.width; height: Theme.sp(42); radius: Theme.sp(14)
            color: Theme.alpha(Theme.text, 0.06)
            Field {
                id: promptField
                x: Theme.sp(12); anchors.verticalCenter: parent.verticalCenter
                width: parent.width - Theme.sp(24) - (agShot.visible ? agShot.width + Theme.sp(8) : 0)
                plain: true
                placeholder: AiService.busy ? "Working…" : "Message Agent…  (Ctrl+Shift+A for Compact)"
                onAccepted: t => {
                    if (!AiService.busy && t.trim() !== "") {
                        AiService.ask(t.trim());
                        text = "";
                    }
                }
            }
            ScreenButton { id: agShot; visible: !AiService.busy; anchors.right: parent.right; anchors.rightMargin: Theme.sp(8); anchors.verticalCenter: parent.verticalCenter }
        }
    }
}
