import QtQuick
import Quickshell
import Quickshell.Io
import "core"
import "services"

Item {
    id: root
    property var probe: null
    readonly property bool test: Quickshell.env("MODEX_TEST") === "1"
    function scr() { return Island.focusScreen; }
    function sw(name) { for (const s of Quickshell.screens) if (s.name === name) return s.width; return 1000; }
    function toggleOn(id) {
        const s = scr();
        if (Ui.isOpen(id, s) && Ui.pinned && Island.userState === "") { Ui.dismiss(); return "closed"; }
        Island.reset();
        Ui.pin(id, s, sw(s) / 2); return "open";
    }
    IpcHandler {
        target: "modex"
        function setTheme(id: string): string { Settings.setTheme(id); return "theme=" + Settings.theme; }
        function cycleTheme(): string { Settings.cycleTheme(); return "theme=" + Settings.theme; }
        function setBarStyle(id: string): string { Settings.setBarStyle(id); return "barStyle=" + Settings.layout; }
        function setPreset(id: string): string { return Settings.applyPreset(id) ? "preset=" + id : "unknown preset"; }
        function cyclePreset(): string { Settings.cyclePreset(); return "preset=" + (Settings.activePreset ? Settings.activePreset.id : "custom"); }
        function cycleBarStyle(): string { Settings.cycleBarStyle(); return "barStyle=" + Settings.layout; }
        function setLayout(id: string): string { Settings.setBarStyle(id); return "barStyle=" + Settings.layout; }
        function cycleLayout(): string { Settings.cycleBarStyle(); return "barStyle=" + Settings.layout; }
        function toggleCalendar(): string { return "calendar=" + root.toggleOn("clock"); }
        function toggleHub(): string { const s = root.scr(); if (Ui.isOpen("hub", s) && Ui.pinned) { Ui.dismiss(); return "hub=closed"; } Island.reset(); Ui.pin("hub", s, root.sw(s) / 2); return "hub=open"; }
        // control center on the right island, optionally on a detail page: wifi | bt | sound | display | focus | power
        function toggleControlCenter(page: string): string {
            const s = root.scr();
            if (Ui.isOpen("network", s) && Ui.pinned && Ui.openSide === "right" && Island.ccPage === (page === "main" ? "" : page)) { Ui.dismiss(); return "controlCenter=closed"; }
            Island.reset();
            const id = Settings.right.indexOf("network") >= 0 ? "network" : (Settings.right.length > 0 ? Settings.right[0] : "");
            if (id === "") return "no status modules";
            Ui.pin(id, s, 0, "right"); Island.ccPage = (page === "main" || page === "") ? "" : page; return "controlCenter=open";
        }
        function settingsPage(id: string): string { if (!root.test) return "test mode off"; Island.settingsPage = id; return "page=" + id; }
        function toggleMedia(): string { return "media=" + root.toggleOn("media"); }
        function toggleSettings(): string { return "settings=" + root.toggleOn("settings"); }
        function toggleLauncher(): string {
            const s = root.scr();
            Ui.closePanels();
            return "launcher=" + (Island.toggleLauncher(s) ? "open" : "closed");
        }
        function toggleSpotlight(): string { return toggleLauncher(); }
        function toggleAssistant(prompt: string): string {
            const s = root.scr();
            if (prompt !== "") { Island.openAi(s, prompt, true); return "assistant=asking"; }
            Ui.closePanels();
            return "assistant=" + (Island.toggleAi(s) ? "open" : "closed");
        }
        function openAssistant(prompt: string): string { return toggleAssistant(prompt); }
        function toggleFocus(): string { Focus.toggle(); return "focus=" + (Focus.running ? Focus.text : "paused"); }
        function dismiss(): string { Ui.dismiss(); return "dismissed"; }
        function showCustom(title: string, subtitle: string, icon: string, ms: int): string {
            Island.osd("custom", icon, title, -1, ms > 0 ? ms : 3000, subtitle);
            return "shown";
        }
        // kind: volume | brightness | mic | power | network | bluetooth | workspace | theme | focus; value 0..1 (negative: text only)
        function showOsd(kind: string, value: real): string {
            const k = kind.toLowerCase();
            const labels = { volume: "Volume", brightness: "Brightness", mic: "Microphone", power: "Battery", network: "Wi-Fi", bluetooth: "Bluetooth", workspace: "Workspace", theme: "Theme", focus: "Focus" };
            const v = isFinite(value) ? Math.max(-1, Math.min(1, value)) : -1;
            Island.osd(k, "", labels[k] || kind, v);
            return "osd=" + k;
        }
        // "state|output|kbd" of the island that currently reacts to events (for tests)
        function islandState(): string { return Island.describe(); }
        // "l:x,w,level|c:x,w|r:x,w,level|W" of the focused output (content rects of the three islands)
        function layoutState(): string { return Island.layouts[root.scr()] || "none"; }
        // test-only (MODEX_TEST=1)
        function hoverModule(id: string): string {
            if (!root.test) return "test mode off";
            const s = root.scr();
            if (id === "") { Ui.closePanels(); return "hover=none"; }
            Ui.hover(id, s, 0, Settings.left.indexOf(id) >= 0 ? "left" : "right"); return "hover=" + id;
        }
        function backdropState(): string { return root.test ? (Island.bdStates[root.scr()] || "none") : "test mode off"; }
        // test-only: push a canned widget (weather|timer|math|system|card) or a raw JSON event through the same validation path as the backend
        function testWidget(kind: string): string { if (!root.test) return "test mode off"; const d = AiService.testSet(kind); if (!d) return "unknown kind"; AiService.testEvent({ type: "widget", kind: kind, data: d }); return "widgets=" + AiService.widgets.length; }
        function testEvent(json: string): string { if (!root.test) return "test mode off"; AiService.handle(json); return "widgets=" + AiService.widgets.length + " timers=" + AiService.timers.length; }
        function testClearWidgets(): string { if (!root.test) return "test mode off"; AiService.widgets = []; AiService.timers = []; return "cleared"; }
        function spotFill(text: string): string { if (!root.test) return "test mode off"; Island.reset(); Island.openLauncher(root.scr()); Island.spotPrefill = text; return "filled"; }
        function spotEnter(): string { if (!root.test) return "test mode off"; Island.spotEnter(); return "mode=" + Island.spotModeText; }
        function spotMode(): string { return root.test ? Island.spotModeText + "|" + Island.spotView + "|" + AiService.prompt : "test mode off"; }
        function ccEdit(on: bool): string { if (!root.test) return "test mode off"; Island.ccEditing = on; return "edit=" + on; }
        function ccTiles(): string { return root.test ? JSON.stringify(Settings.ccList) : "test mode off"; }
        function ccAction(what: string, id: string): string {
            if (!root.test) return "test mode off";
            if (what === "remove") Settings.ccRemove(id); else if (what === "add") Settings.ccAdd(id); else if (what === "wide") Settings.ccToggleWide(id); else if (what === "reset") Settings.ccReset();
            else if (what === "expand") Settings.set("ccExpanded", id === "1"); else if (what === "move") Settings.ccMove(id.split(",")[0], id.split(",")[1] || "");
            else if (what === "focus") Connect.setFocusMode(id); else if (what === "mode") Connect.applyMode("SAMPLE-1", id); else if (what === "pos") Connect.applyPosition("SAMPLE-2", parseInt(id), 0);
            else if (what === "keep") Connect.keepChanges(); else if (what === "revert") Connect.revertChanges(); else return "unknown";
            return "ok";
        }
        function focusState(): string { return root.test ? Connect.focusMode + "|dnd=" + Notifs.dnd + "|theme=" + Settings.theme + "|timer=" + Focus.running + "|pending=" + Connect.pendingOut + ":" + Connect.countdown : "test mode off"; }
        function layoutCheck(): string { return root.test ? Island.layoutCheck() : "test mode off"; }
        function perfStart(): string { if (!root.test) return "test mode off"; root.probe.start(); return "perf started"; }
        function perfStop(): string { return root.test ? root.probe.stop() : "test mode off"; }
    }
}
