import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../config"
import "../../services"

Item {
    id: root

    property real wavePhase: 0.0
    property real energy: Config.assistantMode === "listening" ? 1.0
        : (Config.assistantMode === "thinking" ? 0.90
        : (Config.assistantMode === "confirm" ? 0.65
        : (Config.assistantMode === "responding" ? 0.50 : 0.30)))

    Behavior on energy { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

    Timer {
        interval: 16
        running: Config.notchState === "gemini"
        repeat: true
        onTriggered: {
            root.wavePhase += (0.06 + root.energy * 0.09);
            siriOrb.requestPaint();
            siriRibbon.requestPaint();
        }
    }

    // Python uv Gemini AI Harness Process (streams newline-delimited JSON events!)
    Process {
        id: aiProc
        stdout: SplitParser {
            onRead: line => {
                const trimmed = line.trim();
                if (!trimmed) return;
                try {
                    const ev = JSON.parse(trimmed);
                    if (ev.type === "route") {
                        Config.assistantModel = ev.model || "gemini-3.5-flash-lite";
                        Config.assistantTier = ev.tier || "Fast";
                    } else if (ev.type === "tool") {
                        const list = Config.assistantTools.slice();
                        list.push({ icon: ev.icon || "⚡", label: ev.label || "Action" });
                        if (list.length > 4) list.shift();
                        Config.assistantTools = list;
                    } else if (ev.type === "confirm") {
                        Config.pendingShellCmd = ev.command || "";
                        Config.assistantResponse = ev.reason || "Confirm shell command";
                        Config.assistantMode = "confirm";
                    } else if (ev.type === "response") {
                        Config.assistantResponse = ev.text || "";
                        Config.assistantMode = "responding";
                    } else if (ev.type === "error") {
                        Config.assistantResponse = ev.text || "AI error";
                        Config.assistantMode = "ready";
                    }
                } catch (e) {
                    Config.assistantResponse = trimmed;
                    Config.assistantMode = "responding";
                }
            }
        }
    }

    // Confirmed shell command runner
    Process {
        id: confirmedShellProc
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim();
                Config.assistantResponse = out.length > 0 ? out.slice(0, 260) : "Command completed.";
                Config.assistantMode = "responding";
            }
        }
    }

    Connections {
        target: Config
        function onPendingAiQueryChanged() {
            if (Config.pendingAiQuery && Config.pendingAiQuery.length > 0) {
                const q = Config.pendingAiQuery;
                Config.pendingAiQuery = "";
                root.submitPrompt(q);
            }
        }
    }

    function submitPrompt(promptText) {
        const q = promptText.trim();
        if (q.length === 0) return;
        Config.assistantPrompt = q;
        Config.assistantMode = "thinking";
        Config.assistantTools = [];
        Config.pendingShellCmd = "";
        Config.assistantResponse = "Routing...";
        aiProc.running = false;
        aiProc.command = ["/home/mo/.local/bin/uv", "run", "--project", "/home/mo/modex/ai", "python", "/home/mo/modex/ai/modex_ai.py", q];
        aiProc.running = true;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 13
        anchors.bottomMargin: 12
        spacing: 9

        // Top Row: Siri Liquid-Light Orb + Title/Router Badge + Live Siri Waveform
        RowLayout {
            Layout.fillWidth: true
            spacing: 11

            Canvas {
                id: siriOrb
                width: 36; height: 36
                antialiasing: true
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const cx = width / 2, cy = height / 2;
                    const p = root.wavePhase, e = root.energy;

                    const aura = ctx.createRadialGradient(cx, cy, 3, cx, cy, 18);
                    aura.addColorStop(0, "rgba(138, 180, 248, 0.50)");
                    aura.addColorStop(0.6, "rgba(191, 90, 242, 0.22)");
                    aura.addColorStop(1, "rgba(191, 90, 242, 0.0)");
                    ctx.fillStyle = aura;
                    ctx.beginPath(); ctx.arc(cx, cy, 18, 0, Math.PI * 2); ctx.fill();

                    ctx.save();
                    ctx.beginPath(); ctx.arc(cx, cy, 13, 0, Math.PI * 2); ctx.clip();
                    ctx.fillStyle = "#080A12";
                    ctx.fillRect(0, 0, width, height);

                    const blobs = [
                        { a: p * 1.1, r: 5 * e + 2, col: "rgba(66, 133, 244, 0.92)", rad: 11 },
                        { a: p * 1.45 + 2.1, r: 4.5 * e + 2, col: "rgba(255, 45, 85, 0.86)", rad: 10 },
                        { a: -p * 1.25 + 4.2, r: 4.8 * e + 2, col: "rgba(90, 200, 250, 0.88)", rad: 10 },
                        { a: p * 0.8 + 1.0, r: 3.8 * e + 1, col: "rgba(191, 90, 242, 0.85)", rad: 9 }
                    ];
                    ctx.globalCompositeOperation = "lighter";
                    for (let i = 0; i < blobs.length; i++) {
                        const b = blobs[i];
                        const bx = cx + Math.cos(b.a) * b.r;
                        const by = cy + Math.sin(b.a * 1.2) * b.r;
                        const g = ctx.createRadialGradient(bx, by, 0, bx, by, b.rad);
                        g.addColorStop(0, b.col); g.addColorStop(1, "rgba(0,0,0,0)");
                        ctx.fillStyle = g;
                        ctx.beginPath(); ctx.arc(bx, by, b.rad, 0, Math.PI * 2); ctx.fill();
                    }
                    ctx.restore();

                    ctx.beginPath(); ctx.arc(cx, cy, 13, 0, Math.PI * 2);
                    ctx.strokeStyle = "rgba(255,255,255,0.34)"; ctx.lineWidth = 1; ctx.stroke();
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Config.assistantMode = (Config.assistantMode === "listening" ? "ready" : "listening")
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    spacing: 6
                    Text {
                        text: "Modex AI"
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: Theme.textPrimary
                    }
                    // Live Model Router Tier Pill
                    Rectangle {
                        implicitWidth: tierTxt.implicitWidth + 12
                        height: 18; radius: 9
                        color: Theme.chipBg
                        Text {
                            id: tierTxt
                            anchors.centerIn: parent
                            text: (Config.assistantTier === "Pro" ? "◆ " : (Config.assistantTier === "Balanced" ? "✦ " : "⚡ ")) + Config.assistantModel
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textMuted
                        }
                    }
                }

                // Live Niri Context Subtitle
                Text {
                    text: "Context: " + NiriService.activeWorkspaceName + (NiriService.activeWindowTitle ? (" · " + NiriService.activeWindowTitle) : "")
                    font.family: Theme.fontSans
                    font.pixelSize: 10
                    color: Theme.textMuted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Live Siri Multi-Wave Ribbon
            Canvas {
                id: siriRibbon
                width: 82; height: 26
                antialiasing: true
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const mid = height / 2, p = root.wavePhase;
                    const amp = 4.0 + root.energy * 7.5;
                    const waves = [
                        { color: "rgba(66, 133, 244, 0.85)", freq: 0.09, phase: p, scale: 1.0 },
                        { color: "rgba(191, 90, 242, 0.78)", freq: 0.12, phase: p * 1.3 + 1.4, scale: 0.82 },
                        { color: "rgba(90, 200, 250, 0.80)", freq: 0.075, phase: -p * 1.1 + 2.6, scale: 0.68 }
                    ];
                    ctx.globalCompositeOperation = "lighter";
                    for (let w = 0; w < waves.length; w++) {
                        const wave = waves[w];
                        ctx.beginPath();
                        for (let x = 0; x <= width; x += 2) {
                            const env = Math.sin((x / width) * Math.PI);
                            const y = mid + Math.sin(x * wave.freq + wave.phase) * amp * wave.scale * env * env;
                            if (x === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                        }
                        ctx.strokeStyle = wave.color; ctx.lineWidth = 1.8; ctx.lineCap = "round"; ctx.stroke();
                    }
                }
            }
        }

        // Live Animated Tool-Execution Pills (shown whenever AI executes Niri/System tools)
        Flow {
            Layout.fillWidth: true
            spacing: 6
            visible: Config.assistantTools.length > 0
            Repeater {
                model: Config.assistantTools
                delegate: Rectangle {
                    implicitWidth: tpTxt.implicitWidth + 14
                    height: 22; radius: 11
                    color: Theme.chipBg
                    Text {
                        id: tpTxt
                        anchors.centerIn: parent
                        text: modelData.icon + " " + modelData.label
                        font.family: Theme.fontSans
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        color: Theme.textPrimary
                    }
                }
            }
        }

        // Safe Shell Confirmation Banner (only shown when AI proposes an arbitrary shell command)
        Rectangle {
            Layout.fillWidth: true
            height: 36
            radius: 11
            color: Theme.chipBg
            visible: Config.assistantMode === "confirm" && Config.pendingShellCmd.length > 0

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "$ " + Config.pendingShellCmd
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    color: Theme.amber
                    elide: Text.ElideRight
                }

                Rectangle {
                    width: 48; height: 22; radius: 11
                    color: Theme.green
                    Text { anchors.centerIn: parent; text: "Run"; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.DemiBold; color: "#000000" }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const cmd = Config.pendingShellCmd;
                            Config.pendingShellCmd = "";
                            Config.assistantMode = "thinking";
                            confirmedShellProc.command = ["sh", "-c", cmd];
                            confirmedShellProc.running = true;
                        }
                    }
                }

                Rectangle {
                    width: 54; height: 22; radius: 11
                    color: Theme.pillBg
                    Text { anchors.centerIn: parent; text: "Cancel"; font.family: Theme.fontSans; font.pixelSize: 10; color: Theme.textMuted }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Config.pendingShellCmd = "";
                            Config.assistantMode = "ready";
                            Config.assistantResponse = "Cancelled.";
                        }
                    }
                }
            }
        }

        // Expandable Multi-Line AI Response Area
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: Theme.chipBg
            visible: Config.assistantResponse.length > 0 && Config.assistantMode !== "confirm"

            Flickable {
                anchors.fill: parent
                anchors.margins: 10
                contentHeight: respTxt.implicitHeight
                clip: true

                Text {
                    id: respTxt
                    width: parent.width
                    text: Config.assistantResponse
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    color: Theme.textPrimary
                    wrapMode: Text.Wrap
                }
            }
        }

        // Interactive Prompt Input
        Rectangle {
            Layout.fillWidth: true
            height: 36
            radius: 12
            color: Theme.chipBg

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 8

                TextInput {
                    id: inputField
                    Layout.fillWidth: true
                    color: Theme.textPrimary
                    font.family: Theme.fontSans
                    font.pixelSize: 13
                    focus: Config.notchState === "gemini"
                    selectByMouse: true
                    clip: true

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Ask Gemini, switch theme, focus/launch apps..."
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        color: Theme.textMuted
                        visible: inputField.text.length === 0
                    }

                    onVisibleChanged: if (visible && Config.notchState === "gemini") forceActiveFocus()
                    Keys.onEscapePressed: Config.dismissNotch()
                    Keys.onReturnPressed: {
                        root.submitPrompt(inputField.text);
                        inputField.text = "";
                    }
                }

                Text {
                    text: "↵"
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    color: Theme.textPrimary
                }

                Rectangle {
                    width: 22; height: 22; radius: 11
                    color: closeA.containsMouse ? Theme.chipHover : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: 11
                        color: Theme.textPrimary
                    }
                    MouseArea {
                        id: closeA
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Config.dismissNotch()
                    }
                }
            }
        }
    }
}
