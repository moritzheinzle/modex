pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// niri state from its event stream. Restarts with a growing delay if niri or the tool goes away.
Singleton {
    id: root
    property var workspaces: []
    property var windows: []
    property string focusedOutput: ""
    property bool ready: false
    property string reason: "Waiting for niri"
    readonly property var focusedWindow: { for (const w of (windows || [])) if (w && w.is_focused) return w; return null; }
    signal workspaceChanged(var ws)
    function wsFor(output) {
        if (!output || !Array.isArray(workspaces)) return [];
        return workspaces.filter(w => w && w.output === output).sort((a, b) => (a.idx || 0) - (b.idx || 0));
    }
    function winsFor(wsId) {
        if (!Array.isArray(windows)) return [];
        return windows.filter(w => w && w.workspace_id === wsId);
    }
    function handle(e) {
        if (!e || typeof e !== "object") return;
        const k = Object.keys(e)[0]; if (!k) return;
        const p = e[k];
        if (!p || typeof p !== "object") return;
        switch (k) {
        case "WorkspacesChanged":
            workspaces = Array.isArray(p.workspaces) ? p.workspaces : [];
            sync(); ready = true; reason = ""; break;
        case "WorkspaceActivated": {
            const t = (workspaces || []).find(w => w && w.id === p.id); if (!t) break;
            workspaces = (workspaces || []).map(w => !w ? w : (w.output !== t.output ? (p.focused ? Object.assign({}, w, { is_focused: false }) : w)
                : Object.assign({}, w, { is_active: w.id === p.id, is_focused: p.focused ? w.id === p.id : w.is_focused })));
            sync(); workspaceChanged(t); break;
        }
        case "WindowsChanged":
            windows = Array.isArray(p.windows) ? p.windows : [];
            break;
        case "WindowOpenedOrChanged": {
            const w = p.window; if (!w) break;
            let found = false;
            const a = (windows || []).map(x => { if (!x) return x; if (x.id === w.id) { found = true; return w; } return w.is_focused ? Object.assign({}, x, { is_focused: false }) : x; });
            if (!found) a.push(w);
            windows = a; break;
        }
        case "WindowClosed": windows = (windows || []).filter(w => w && w.id !== p.id); break;
        case "WindowFocusChanged": windows = (windows || []).map(w => w ? Object.assign({}, w, { is_focused: w.id === p.id }) : w); break;
        case "WindowUrgencyChanged": windows = (windows || []).map(w => (w && w.id === p.id) ? Object.assign({}, w, { is_urgent: !!p.urgent }) : w); break;
        case "WindowLayoutsChanged": {
            if (!Array.isArray(p.changes)) break;
            const byId = {};
            let any = false;
            for (const c of p.changes) {
                if (Array.isArray(c) && c.length >= 2 && c[1] && typeof c[1] === "object") {
                    byId[String(c[0])] = c[1];
                    any = true;
                }
            }
            if (!any) break;
            windows = (windows || []).map(w => {
                if (!w) return w;
                const kId = String(w.id);
                return Object.prototype.hasOwnProperty.call(byId, kId) ? Object.assign({}, w, { layout: byId[kId] }) : w;
            });
            break;
        }
        }
    }
    function sync() { for (const w of (workspaces || [])) if (w && w.is_focused && w.output) focusedOutput = w.output; }
    property int backoff: 1000
    Process {
        id: stream
        command: ["niri", "msg", "-j", "event-stream"]
        running: true
        stdout: SplitParser { onRead: l => { root.backoff = 1000; try { root.handle(JSON.parse(l)); } catch (e) {} } }
        onExited: { root.ready = false; root.reason = "niri is not answering"; restart.interval = root.backoff; root.backoff = Math.min(30000, root.backoff * 2); restart.start(); }
    }
    Timer { id: restart; onTriggered: stream.running = true }
    function run(args) { Quickshell.execDetached(["niri", "msg", "action"].concat(args)); }
    function focusWindow(id) { if (id !== undefined && id !== null) run(["focus-window", "--id", String(id)]); }
    function closeWindow(id) { if (id !== undefined && id !== null) run(["close-window", "--id", String(id)]); }
    function focusWorkspace(idx) { if (idx !== undefined && idx !== null) run(["focus-workspace", String(idx)]); }
    function step(dir) { run([dir > 0 ? "focus-workspace-down" : "focus-workspace-up"]); }
    function iconFor(appId) { if (typeof appId !== "string" || appId === "") return ""; const e = DesktopEntries.heuristicLookup(appId); return Quickshell.iconPath(e && e.icon ? e.icon : appId.toLowerCase(), true); }
}
