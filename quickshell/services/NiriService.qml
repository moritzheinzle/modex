pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string focusedOutput: "eDP-1"
    property var workspaces: []
    property var windows: []
    property bool overviewOpen: false
    property int revision: 0

    readonly property string activeWorkspaceName: {
        const _r = revision;
        for (let i = 0; i < workspaces.length; i++) {
            if (workspaces[i].is_focused) {
                return workspaces[i].name ? workspaces[i].name : ("Workspace " + workspaces[i].idx);
            }
        }
        return "Workspace 1";
    }

    readonly property string activeWindowTitle: {
        const _r = revision;
        for (let i = 0; i < windows.length; i++) {
            if (windows[i].is_focused) {
                return windows[i].title || windows[i].app_id || "";
            }
        }
        return "";
    }

    Component.onCompleted: {
        refreshAll();
    }

    Process {
        id: eventProc
        command: ["niri", "msg", "-j", "event-stream"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (!line || line.trim() === "") return;
                try {
                    const event = JSON.parse(line);
                    root.handleEvent(event);
                } catch (e) {
                    // ignore parse errors or non-json lines
                }
            }
        }
    }

    Process {
        id: wsProc
        command: ["niri", "msg", "-j", "workspaces"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (Array.isArray(data)) {
                        root.workspaces = data;
                        root.updateFocusedOutputFromWorkspaces();
                        root.revision++;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: winProc
        command: ["niri", "msg", "-j", "windows"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (Array.isArray(data)) {
                        root.windows = data;
                        root.revision++;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
    }

    function refreshAll() {
        wsProc.running = true;
        winProc.running = true;
    }

    function handleEvent(event) {
        let needsRefresh = false;
        // niri event-stream outputs events like {"WorkspacesChanged": {...}} or "OverviewOpened", etc.
        const keys = Object.keys(event);
        if (keys.length > 0) {
            const evName = keys[0];
            if (evName === "WorkspacesChanged" || evName === "WorkspaceActivated" || 
                evName === "WindowsChanged" || evName === "WindowOpenedOrChanged" || 
                evName === "WindowClosed" || evName === "WindowFocusChanged" || 
                evName === "WindowLayoutsChanged") {
                needsRefresh = true;
            } else if (evName === "OverviewOpenedOrClosed") {
                if (event[evName] && typeof event[evName].is_open === "boolean") {
                    root.overviewOpen = event[evName].is_open;
                }
                needsRefresh = true;
            }
        } else {
            // fallback if event is string or different format
            needsRefresh = true;
        }

        if (needsRefresh) {
            refreshAll();
        }
    }

    function updateFocusedOutputFromWorkspaces() {
        for (let i = 0; i < workspaces.length; i++) {
            const ws = workspaces[i];
            if (ws.is_focused && ws.output) {
                focusedOutput = ws.output;
                break;
            }
        }
    }

    function workspacesForOutput(outputName) {
        let list = [];
        for (let i = 0; i < workspaces.length; i++) {
            const w = workspaces[i];
            if (w.output === outputName) {
                list.push(w);
            }
        }
        list.sort((a, b) => (a.idx || 0) - (b.idx || 0));
        return list;
    }

    function columnsForOutput(outputName) {
        // find active workspace for outputName
        let activeWs = null;
        for (let i = 0; i < workspaces.length; i++) {
            const w = workspaces[i];
            if (w.output === outputName && w.is_active) {
                activeWs = w;
                break;
            }
        }
        if (!activeWs) {
            // fallback to first workspace on output
            const wsList = workspacesForOutput(outputName);
            if (wsList.length > 0) activeWs = wsList[0];
        }
        if (!activeWs) return [];

        let outputWins = [];
        for (let i = 0; i < windows.length; i++) {
            const win = windows[i];
            if (win.workspace_id === activeWs.id) {
                outputWins.push(win);
            }
        }

        outputWins.sort((a, b) => {
            let posA = (a.layout && a.layout.pos_in_scrolling_layout) ? a.layout.pos_in_scrolling_layout[0] : 999;
            let posB = (b.layout && b.layout.pos_in_scrolling_layout) ? b.layout.pos_in_scrolling_layout[0] : 999;
            return posA - posB;
        });

        let result = [];
        for (let i = 0; i < outputWins.length; i++) {
            const win = outputWins[i];
            const tileW = (win.layout && win.layout.tile_size && win.layout.tile_size.length > 0) ? win.layout.tile_size[0] : 960;
            const widthRatio = Math.min(1.0, Math.max(0.35, tileW / 1440.0));
            result.push({
                id: win.id,
                appId: win.app_id || "",
                title: win.title || "",
                isFocused: win.is_focused || false,
                isUrgent: win.is_urgent || false,
                colIndex: i,
                widthRatio: widthRatio
            });
        }
        return result;
    }

    function focusWindow(winId) {
        actionProc.command = ["niri", "msg", "action", "focus-window", "--id", String(winId)];
        actionProc.running = true;
    }

    function closeWindow(winId) {
        actionProc.command = ["niri", "msg", "action", "close-window", "--id", String(winId)];
        actionProc.running = true;
    }

    function focusWorkspace(idx) {
        actionProc.command = ["niri", "msg", "action", "focus-workspace", String(idx)];
        actionProc.running = true;
    }

    function focusColumnLeft() {
        actionProc.command = ["niri", "msg", "action", "focus-column-left"];
        actionProc.running = true;
    }

    function focusColumnRight() {
        actionProc.command = ["niri", "msg", "action", "focus-column-right"];
        actionProc.running = true;
    }

    function toggleOverview() {
        actionProc.command = ["niri", "msg", "action", "toggle-overview"];
        actionProc.running = true;
    }

    function screenshot() {
        actionProc.command = ["niri", "msg", "action", "screenshot"];
        actionProc.running = true;
    }

    function appIcon(appId) {
        if (!appId) return "󰣆";
        const lower = appId.toLowerCase();
        if (lower.indexOf("firefox") !== -1) return "󰈹";
        if (lower.indexOf("alacritty") !== -1) return "󰞷";
        if (lower.indexOf("ghostty") !== -1) return "󰊠";
        if (lower.indexOf("kitty") !== -1) return "󰄛";
        if (lower.indexOf("nvim") !== -1 || lower.indexOf("neovim") !== -1) return "󰕷";
        if (lower.indexOf("code") !== -1 || lower.indexOf("vscode") !== -1) return "󰨞";
        if (lower.indexOf("spotify") !== -1) return "󰓇";
        if (lower.indexOf("discord") !== -1) return "󰙯";
        if (lower.indexOf("nautilus") !== -1 || lower.indexOf("thunar") !== -1 || lower.indexOf("file") !== -1) return "󰉋";
        if (lower.indexOf("terminal") !== -1 || lower.indexOf("console") !== -1) return "󰆍";
        if (lower.indexOf("browser") !== -1 || lower.indexOf("chrome") !== -1 || lower.indexOf("chromium") !== -1) return "󰖟";
        return "󰣆";
    }
}
