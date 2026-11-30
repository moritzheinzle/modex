import QtQuick
import Quickshell
import Quickshell.Io
import "core"
import "services"

Item {
    id: root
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
        function setBarStyle(id: string): string { Settings.setBarStyle(id); return "barStyle=" + Settings.barStyle; }
        function cycleBarStyle(): string { Settings.cycleBarStyle(); return "barStyle=" + Settings.barStyle; }
        function setLayout(id: string): string { Settings.setBarStyle(id); return "barStyle=" + Settings.barStyle; }
        function cycleLayout(): string { Settings.cycleBarStyle(); return "barStyle=" + Settings.barStyle; }
        function toggleCalendar(): string { return "calendar=" + root.toggleOn("clock"); }
        function toggleHub(): string { const s = root.scr(); if (Ui.isOpen("hub", s) && Ui.pinned) { Ui.dismiss(); return "hub=closed"; } Island.reset(); Ui.pin("hub", s, root.sw(s) / 2); return "hub=open"; }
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
    }
}
