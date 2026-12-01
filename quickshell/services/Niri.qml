pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// niri state kept from the event stream itself; no per-event process spawns.
Singleton {
    id: root

    property var workspaces: []
    property var windows: []
    property string focusedOutput: ""
    property bool overview: false
    readonly property var focusedWindow: { for (const w of windows) if (w.is_focused) return w; return null; }
    readonly property string windowTitle: focusedWindow ? (focusedWindow.title || focusedWindow.app_id || "") : ""
    signal workspaceChanged(var ws)
    onWorkspaceChanged: ws => { if (ws.is_focused) Island.osd("workspace", "", String(ws.idx), -1); }

    function wsFor(output) {
        return workspaces.filter(w => w.output === output).sort((a, b) => a.idx - b.idx);
    }
    function activeWs(output) { for (const w of workspaces) if (w.output === output && w.is_active) return w; return null; }
    function winsFor(wsId) { return windows.filter(w => w.workspace_id === wsId); }

    function handle(e) {
        const k = Object.keys(e)[0]; if (!k) return;
        const p = e[k];
        switch (k) {
        case "WorkspacesChanged": workspaces = p.workspaces; syncOutput(); break;
        case "WorkspaceActivated": {
            const t = workspaces.find(w => w.id === p.id); if (!t) break;
            workspaces = workspaces.map(w => w.output !== t.output ? (p.focused ? Object.assign({}, w, { is_focused: false }) : w)
                : Object.assign({}, w, { is_active: w.id === p.id, is_focused: p.focused ? w.id === p.id : w.is_focused }));
            syncOutput(); workspaceChanged(t); break;
        }
        case "WindowsChanged": windows = p.windows; break;
        case "WindowOpenedOrChanged": {
            const w = p.window; let found = false;
            let a = windows.map(x => { if (x.id === w.id) { found = true; return w; } return w.is_focused ? Object.assign({}, x, { is_focused: false }) : x; });
            if (!found) a.push(w);
            windows = a; break;
        }
        case "WindowClosed": windows = windows.filter(w => w.id !== p.id); break;
        case "WindowFocusChanged": windows = windows.map(w => Object.assign({}, w, { is_focused: w.id === p.id })); break;
        case "WindowUrgencyChanged": windows = windows.map(w => w.id === p.id ? Object.assign({}, w, { is_urgent: p.urgent }) : w); break;
        case "OverviewOpenedOrClosed": overview = !!p.is_open; break;
        }
    }
    function syncOutput() { for (const w of workspaces) if (w.is_focused && w.output) focusedOutput = w.output; }

    // The event stream restarts with a growing delay (1 s .. 30 s) when niri or the tool goes away, and stops with the shell.
    property int backoff: 1000
    Process {
        id: stream
        command: ["niri", "msg", "-j", "event-stream"]
        running: true
        stdout: SplitParser { onRead: l => { root.backoff = 1000; try { root.handle(JSON.parse(l)); } catch (e) {} } }
        onExited: { restart.interval = root.backoff; root.backoff = Math.min(30000, root.backoff * 2); restart.start(); }
    }
    Timer { id: restart; onTriggered: stream.running = true }
    Process { id: act }
    function run(args) { act.command = ["niri", "msg", "action"].concat(args); act.running = true; }
    function focusWindow(id) { run(["focus-window", "--id", String(id)]); }
    function closeWindow(id) { run(["close-window", "--id", String(id)]); }
    function focusWorkspace(idx) { run(["focus-workspace", String(idx)]); }
    function wsStep(dir) { run([dir > 0 ? "focus-workspace-down" : "focus-workspace-up"]); }

    function iconFor(appId) {
        if (!appId) return "";
        const e = DesktopEntries.heuristicLookup(appId);
        const n = e && e.icon ? e.icon : appId.toLowerCase();
        return Quickshell.iconPath(n, true);
    }
}
