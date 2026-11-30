import QtQuick
import Quickshell
import Quickshell.Io
import "core"
import "services"

Item {
    id: root
    function scr() { return Niri.focusedOutput !== "" ? Niri.focusedOutput : (Quickshell.screens.length ? Quickshell.screens[0].name : ""); }
    function sw(name) { for (const s of Quickshell.screens) if (s.name === name) return s.width; return 1000; }
    function toggleOn(id) {
        const s = scr();
        if (Ui.isOpen(id, s) && Ui.pinned) { Ui.dismiss(); return "closed"; }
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
        function toggleMedia(): string { return "media=" + root.toggleOn("media"); }
        function toggleSettings(): string { return "settings=" + root.toggleOn("settings"); }
        function toggleLauncher(): string {
            if (Ui.launcherOpen) { Ui.dismiss(); return "launcher=closed"; }
            Ui.dismiss(); Ui.launcherScreen = root.scr(); Ui.launcherOpen = true; Ui.kbd = true; return "launcher=open";
        }
        function toggleSpotlight(): string { return toggleLauncher(); }
        function toggleAssistant(prompt: string): string {
            const s = root.scr();
            if (prompt !== "") { AiService.ask(prompt); Ui.pin("hub", s, root.sw(s) / 2); return "assistant=asking"; }
            if (Ui.isOpen("hub", s) && Ui.pinned) { Ui.dismiss(); return "assistant=closed"; }
            Ui.pin("hub", s, root.sw(s) / 2); Ui.kbd = true; return "assistant=open";
        }
        function openAssistant(prompt: string): string { return toggleAssistant(prompt); }
        function toggleFocus(): string { Focus.toggle(); return "focus=" + (Focus.running ? Focus.text : "paused"); }
        function dismiss(): string { Ui.dismiss(); return "dismissed"; }
        function showCustom(title: string, subtitle: string, icon: string, ms: int): string {
            Ui.flash(icon !== "" ? icon : "", subtitle !== "" ? title + " " + subtitle : title, -1);
            return "shown";
        }
    }
}
