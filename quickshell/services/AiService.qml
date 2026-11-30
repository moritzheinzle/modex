pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// The only AI process owner. argv lists only; nothing runs without a click.
Singleton {
    id: root
    property bool busy: false
    property string prompt: ""
    property string response: ""
    property string error: ""
    property string model: ""
    property var tools: []            // {icon,label}
    property string confirmCmd: ""
    property string confirmReason: ""
    property int minuteLeft: -1
    property int dayLeft: -1
    property string runOutput: ""
    readonly property bool attention: confirmCmd !== ""

    readonly property var env: ({ MODEX_CONFIG_DIR: Settings.configDir, MODEX_STATE_DIR: Settings.stateDir })
    readonly property string script: Settings.aiDir + "/modex_ai.py"

    function handle(line) {
        let e; try { e = JSON.parse(line); } catch (x) { return; }
        switch (e.type) {
        case "route": model = e.model || ""; break;
        case "tool": tools = tools.concat([{ icon: e.icon || "", label: e.label || "" }]); break;
        case "confirm": confirmCmd = String(e.command || ""); confirmReason = String(e.reason || ""); break;
        case "response": response = String(e.text || ""); Island.answerReady(); break;
        case "error": error = String(e.text || ""); break;
        case "quota": minuteLeft = e.minuteLeft; dayLeft = e.dayLeft; break;
        }
    }
    function ask(text) {
        const t = text.trim();
        if (t === "" || busy) return;
        prompt = t; response = ""; error = ""; tools = []; confirmCmd = ""; runOutput = ""; model = "";
        busy = true;
        proc.command = [Settings.uvPath, "run", "--project", Settings.aiDir, script, t];
        proc.running = true;
    }
    function cancel() { if (proc.running) proc.running = false; busy = false; }
    function refreshQuota() { if (!busy && !qproc.running) qproc.running = true; }
    function runConfirmed() {
        if (confirmCmd === "") return;
        runner.command = ["sh", "-c", confirmCmd];
        runOutput = "";
        confirmCmd = "";
        runner.running = true;
    }
    function declineConfirm() { confirmCmd = ""; runOutput = "Cancelled"; }

    Process {
        id: proc
        environment: root.env
        stdout: SplitParser { onRead: l => root.handle(l) }
        onExited: (code, status) => {
            if (root.busy && code !== 0 && root.response === "" && root.error === "") root.error = "The assistant stopped unexpectedly (exit " + code + ").";
            root.busy = false;
        }
    }
    Process {
        id: qproc
        command: [Settings.uvPath, "run", "--project", Settings.aiDir, root.script, "--quota"]
        environment: root.env
        stdout: SplitParser { onRead: l => root.handle(l) }
    }
    Process {
        id: runner
        stdout: StdioCollector { onStreamFinished: root.runOutput = (root.runOutput + text).slice(-2000) }
        stderr: StdioCollector { onStreamFinished: if (text) root.runOutput = (root.runOutput + text).slice(-2000) }
    }
}
