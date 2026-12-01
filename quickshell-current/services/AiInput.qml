pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Input for the assistant that is not typed: a recording, the selected text, a region of the screen. All capturing is done by
// ai/capture.py; nothing is sent until the user stops the recording, picks a chip or presses Enter.
// This file is the same in both shells. Shell parts: `show` asks to open the assistant, `gone` to hide it for the screen picker,
// and the shell calls closed() when the user closes the assistant.
// A recording runs only while a wave is on screen (`indicators`); without one it is cancelled.
Singleton {
    id: root
    property bool recording: false
    property bool picking: false
    property real level: 0
    property var levels: []              // the latest loudness values 0..1, newest last
    property real seconds: 0
    property int indicators: 0           // visible recording indicators
    property var attach: null            // { kind: "selection", text, clipped } | { kind: "image", path }
    property string notice: ""           // why a capture did not work
    readonly property var chips: attach === null ? [] : (attach.kind === "image"
        ? [{ id: "describe", label: "Explain" }, { id: "text", label: "Read text" }, { id: "translate", label: "Translate" }]
        : [{ id: "explain", label: "Explain" }, { id: "translate", label: "Translate" }, { id: "rewrite", label: "Rewrite" }, { id: "summarize", label: "Summarize" }])
    readonly property var imageAsks: ({ describe: "Explain what this picture shows.", text: "Read out the text in this picture, exactly as written.",
        translate: "Translate the text in this picture into English; if it is English, into German." })
    signal show()
    signal gone()

    readonly property bool test: AiService.test
    readonly property string helper: AiService.script.replace(/modex_ai\.py$/, "capture.py")
    function command(args) { const b = AiService.base(); b[b.length - 1] = helper; return b.concat(args); }

    function describe() {
        return (recording ? "recording" : picking ? "picking" : attach !== null ? attach.kind : AiService.busy ? "busy" : "idle")
            + "|" + (notice !== "" ? notice : "-") + "|" + AiService.prompt;
    }

    // ---- voice: one press starts, the next one sends
    function toggleVoice() {
        if (recording) { stopVoice(); return "sending"; }
        if (AiService.busy) { show(); return "busy"; }
        if (!test && rec.running) return "busy";
        cancelPick(); clearAttach(); notice = ""; level = 0; levels = []; seconds = 0;
        recording = true;
        show();
        if (test) { fakeWave.start(); return "recording"; }
        rec.stdinEnabled = true;
        rec.command = command(["record"]);
        rec.running = true;
        return "recording";
    }
    function stopVoice() {
        if (!recording) return;
        if (test) { fakeWave.stop(); recording = false; AiService.askVoice(""); return; }
        rec.write("stop\n");
    }
    function cancelVoice() {
        if (!recording) return;
        recording = false; level = 0; levels = [];
        fakeWave.stop();
        if (rec.running) rec.running = false;
    }
    function push(v, sec) {
        level = v; seconds = sec;
        levels = levels.concat([v]).slice(-48);
    }
    function recLine(line) {
        let e; try { e = JSON.parse(line); } catch (x) { return; }
        if (!e || typeof e !== "object") return;
        if (e.type === "level" && recording) push(AiService.num(e.v, 0, 1, 0), AiService.num(e.sec, 0, 600, 0));
        else if (e.type === "recorded" && typeof e.path === "string") {
            if (recording) { recording = false; AiService.askVoice(e.path); } else drop(e.path);
        } else if (e.type === "error") { notice = AiService.str(e.text, 300); recording = false; }
    }
    onRecordingChanged: if (recording) guard.restart(); else guard.stop()
    onIndicatorsChanged: if (recording && indicators <= 0) guard.restart()
    Timer { id: guard; interval: 700; onTriggered: if (root.recording && root.indicators <= 0) root.cancelVoice() }
    Process {
        id: rec
        environment: AiService.env
        stdinEnabled: true
        stdout: SplitParser { onRead: l => root.recLine(l) }
        onExited: (code, st) => { if (root.recording) { root.recording = false; if (root.notice === "") root.notice = "Recording stopped unexpectedly."; } }
    }
    Timer { id: fakeWave; interval: 60; repeat: true
        onTriggered: { const n = root.seconds / 0.06; root.push(Math.abs(Math.sin(n * 0.37) * 0.7 + Math.sin(n * 0.91) * 0.3), root.seconds + 0.06); if (root.seconds >= 60) root.stopVoice(); } }

    // ---- selected text
    function takeSelection() {
        if (AiService.busy) { show(); return "busy"; }
        cancelVoice(); cancelPick(); clearAttach(); notice = "";
        if (test) { setSelection("The mitochondria is the powerhouse of the cell. It turn nutrients into energy that the cell can use, and it have its own DNA.", false); return "selection"; }
        if (!selProc.running) { selProc.command = command(["selection"]); selProc.running = true; }
        return "reading";
    }
    function setSelection(text, clipped) { attach = { kind: "selection", text: text, clipped: clipped }; show(); }
    Process {
        id: selProc
        environment: AiService.env
        stdout: SplitParser { onRead: l => {
            let e; try { e = JSON.parse(l); } catch (x) { return; }
            if (!e || typeof e !== "object") return;
            if (e.type === "selection" && typeof e.text === "string" && e.text !== "") root.setSelection(e.text.slice(0, 8000), e.clipped === true);
            else if (e.type === "error") { root.notice = AiService.str(e.text, 300); root.show(); }
        } }
    }

    // ---- a region of the screen, picked in niri's own screenshot tool
    function pickScreen() {
        if (picking) { cancelPick(); return "cancelled"; }
        if (AiService.busy) { show(); return "busy"; }
        cancelVoice(); clearAttach(); notice = "";
        picking = true;
        gone();                       // our surfaces must not be in the picture, and niri's tool needs the keyboard
        pickDelay.restart();
        return "picking";
    }
    function cancelPick() { if (!picking) return; picking = false; pickDelay.stop(); fakePick.stop(); if (pickProc.running) pickProc.running = false; }
    Timer { id: pickDelay; interval: 350; onTriggered: {
            if (root.test) { fakePick.restart(); return; }
            pickProc.stdinEnabled = true;
            pickProc.command = root.command(["region"]);
            pickProc.running = true;
        } }
    Timer { id: fakePick; interval: 900; onTriggered: root.setImage(Quickshell.env("MODEX_TEST_IMAGE") || "") }
    function setImage(path) { picking = false; attach = { kind: "image", path: path }; show(); }
    // only a file our helper made in the runtime folder is ever shown or handed on
    function okShot(p) {
        const base = Quickshell.env("XDG_RUNTIME_DIR") || "";
        return typeof p === "string" && base !== "" && p.indexOf(base + "/modex/shot-") === 0 && /\/shot-[0-9a-f]{16}\.png$/.test(p);
    }
    Process {
        id: pickProc
        environment: AiService.env
        stdinEnabled: true
        stdout: SplitParser { onRead: l => {
            let e; try { e = JSON.parse(l); } catch (x) { return; }
            if (!e || typeof e !== "object") return;
            if (e.type === "image" && root.okShot(e.path)) { if (root.picking) root.setImage(e.path); else root.drop(e.path); }
            else if (e.type === "error") { root.picking = false; root.notice = AiService.str(e.text, 300); root.show(); }
        } }
        onExited: (code, st) => root.picking = false
    }

    // ---- send or throw away
    function chip(id) {
        if (attach === null) return;
        if (attach.kind === "image") { if (imageAsks[id]) sendImage(imageAsks[id]); }
        else if (chips.some(c => c.id === id)) sendSelection(id, "");
    }
    // Enter: a question about what is attached. An empty one explains a picture and does nothing for text.
    function ask(question) {
        if (attach === null) return false;
        const q = question.trim();
        if (attach.kind === "image") sendImage(q !== "" ? q : imageAsks.describe);
        else if (q !== "") sendSelection("ask", q);
        return true;
    }
    function sendImage(q) { if (AiService.busy) return; const p = attach.path; attach = null; AiService.askImage(p, q); }
    function sendSelection(action, q) { if (AiService.busy) return; const t = attach.text; attach = null; AiService.askSelection(t, action, q); }
    function drop(path) { if (!test && okFile(path)) { Quickshell.execDetached({ command: command(["discard", path]) }); } }
    function okFile(p) { return typeof p === "string" && /\/modex\/(voice|shot)-[0-9a-f]{16}\.[a-z0-9]{3,4}$/.test(p); }
    function clearAttach() { if (attach !== null && attach.kind === "image") drop(attach.path); attach = null; }
    // the assistant was closed: nothing that was captured or is being captured survives it
    function closed() { cancelVoice(); cancelPick(); clearAttach(); notice = ""; }
}
