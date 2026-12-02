import QtQuick
import Quickshell
import Quickshell.Io
import "core"
import "services"

// The same IPC target and command names as the islands shell, so every modex-ctl command reaches whichever runs.
Item {
    id: root
    readonly property bool test: Quickshell.env("MODEX_TEST") === "1"
    property var probe: null
    IpcHandler {
        target: "modex"
        function setTheme(id: string): string { return Cfg.setTheme(id) ? ("theme=" + Cfg.themeId) : ("unknown theme: " + id); }
        function cycleTheme(): string { Cfg.cycleTheme(); return "theme=" + Cfg.themeId; }
        function setMode(mode: string): string {
            if (mode !== "clean" && mode !== "liquid") return "unknown mode: " + mode;
            Cfg.set("mode", mode);
            return "mode=" + Cfg.mode;
        }
        function setRest(rest: string): string {
            if (Cfg.rests.indexOf(rest) < 0) return "unknown rest: " + rest;
            Cfg.set("rest", rest);
            return "rest=" + Cfg.rest;
        }
        function setMaterial(id: string): string {
            if (Cfg.materials.indexOf(id) < 0) return "unknown material: " + id;
            Cfg.set("material", id);
            return "material=" + Cfg.material;
        }
        function setBarStyle(id: string): string { return "barStyle=current"; }
        function cycleBarStyle(): string { return "barStyle=current"; }
        function setLayout(id: string): string { return "barStyle=current"; }
        function cycleLayout(): string { return "barStyle=current"; }
        function setPreset(id: string): string { return "preset: not in Current"; }
        function cyclePreset(): string { return "preset: not in Current"; }
        function toggleCalendar(): string { return Cur.toggleEdge("time"); }
        function toggleHub(): string { return Cur.toggleEdge("workspaces"); }
        function toggleMedia(): string { return Cur.toggleEdge("media"); }
        function toggleClipboard(): string { return Cur.toggleEdge("clipboard"); }
        function toggleNotes(): string { return Cur.toggleEdge("notes"); }
        function togglePower(): string { return Cur.toggleEdge("system"); }
        function toggleThemes(): string { return Cur.toggleEdge("themes"); }
        function toggleControlCenter(page: string): string { return Cur.toggleEdge("sound"); }
        function toggleSettings(): string { return Cur.toggleUser("settings", ""); }
        function toggleLauncher(): string { return Cur.toggleUser("ai", ""); }
        function toggleSpotlight(): string { return Cur.toggleUser("ai", ""); }
        function toggleAssistant(prompt: string): string { return Cur.toggleUser("ai", prompt, prompt !== ""); }
        function openAssistant(prompt: string): string { return Cur.toggleUser("ai", prompt, prompt !== ""); }
        function toggleAgent(): string {
            if (Cur.userOpen && Cur.userKind === "ai" && AiService.agentMode) {
                AiService.setAgentMode(false);
                return Cur.toggleUser("ai", "");
            }
            AiService.setAgentMode(true);
            if (!Cur.userOpen || Cur.userKind !== "ai") return Cur.toggleUser("ai", "");
            return "agent=open";
        }
        // voice: one press records, the next sends; selection and screen region open the assistant with chips
        function toggleVoice(): string { return "voice=" + AiInput.toggleVoice(); }
        function askSelection(): string { return "selection=" + AiInput.takeSelection(); }
        function askScreen(): string { return "screen=" + AiInput.pickScreen(); }
        function testInput(): string { return root.test ? AiInput.describe() : "test mode off"; }
        function testChip(id: string): string { if (!root.test) return "test mode off"; AiInput.chip(id); return AiInput.describe(); }
        function testAsk(question: string): string { if (!root.test) return "test mode off"; AiInput.ask(question); return AiInput.describe(); }
        function toggleFocus(): string { return "focus: not in Current"; }
        function dismiss(): string { Cur.dismiss(); return "dismissed"; }
        function showCustom(title: string, subtitle: string, icon: string, ms: int): string { Bus.notice(title, subtitle); return "shown"; }
        function showOsd(kind: string, value: real): string {
            const k = kind.toLowerCase(); const v = isFinite(value) ? Math.max(0, Math.min(1, value)) : 0;
            if (k === "volume" || k === "brightness" || k === "battery" || k === "power") Bus.gauge(k === "power" ? "battery" : k, v);
            return "osd=" + k;
        }
        function islandState(): string { return Cur.describe(); }
        function layoutState(): string { const f = Cur.focusField(); return f ? "line:" + Math.round(f.ow) + "x" + Math.round(f.oh) : "none"; }
        function layoutCheck(): string { return "ok current"; }
        // test only
        function testNotify(summary: string, body: string): string { if (!root.test) return "test mode off"; Notifs.queue = Notifs.queue.concat([{ id: ++Notifs.seq, app: "Test", summary: summary, body: body, urgent: false, time: "10:30", actions: [{ id: "ok", text: "Open" }], secs: 5 }]); Bus.notification({}); return "queued=" + Notifs.queue.length; }
        function testEvent(json: string): string { if (!root.test) return "test mode off"; AiService.handle(json); return "widgets=" + AiService.widgets.length; }
        function testWidget(kind: string): string { if (!root.test) return "test mode off"; const d = AiService.testSet(kind); if (!d) return "unknown kind"; AiService.testEvent({ type: "widget", kind: kind, data: d }); return "widgets=" + AiService.widgets.length; }
        function testClearWidgets(): string { if (!root.test) return "test mode off"; AiService.widgets = []; AiService.timers = []; return "cleared"; }
        function hoverEdge(edge: string): string { if (!root.test) return "test mode off"; const f = Cur.focusField(); const e = Cfg.edgeNames.indexOf(edge); if (!f || e < 0) return "bad edge"; f.hotMove(e, f.length(e) / 2, 1, true); return "hover=" + edge; }
        function leaveEdge(): string { if (!root.test) return "test mode off"; const f = Cur.focusField(); if (f) for (let e = 0; e < 4; e++) f.hotLeave(e, true); return "left"; }
        function dbg(): string { const f = Cur.focusField(); if (!f) return 'none'; return f.slots.map(a => [a.kind, a.edge, a.want, a.live, a.mapped, a.dep.toFixed(1), a.hw.toFixed(1), a.depthWant, JSON.stringify(a.rect)].join(',')).join(' | ') + ' pv=' + f.pV0 + ' W=' + f.ow; }
        function dbg2(): string { const f = Cur.focusField(); if (!f) return 'none'; return ['rim', f.rimA, 'wave', f.waveA, 'g', f.ga0, f.ga1, f.ga2, f.ga3, 'slots', f.slots.map(a => a.dep + '/' + a.hw).join(','), 'pal', Pal.fill, Pal.accent, 'tm', Clock.time].join(' '); }
        // test-only: force activities ("music,timer,ai,charging,files") and open or close the split drops
        function splitTest(kinds: string, open: bool): string { if (!root.test) return "test mode off"; const f = Cur.focusField(); if (!f) return "no output"; f.splitTest = kinds === "" ? [] : kinds.split(",");
            if (open) { f.splitOpen = true; f.splitPinned = true; } else f.splitClose(); return "split=" + (open ? "open" : "closed"); }
        function pose(edge: string, kind: string, frac: real, o: real, det: real, len: real, dep: real): string { if (!root.test) return "test mode off"; const f = Cur.focusField(); const e = Cfg.edgeNames.indexOf(edge); if (!f || e < 0) return "bad edge"; f.pose(e, kind, f.length(e) * frac, o, det, len, dep); return "pose"; }
        function bead(edge: string, frac: real): string { if (!root.test) return "test mode off"; const f = Cur.focusField(); const e = Cfg.edgeNames.indexOf(edge); if (!f || e < 0) return "bad edge"; f.bead(e, f.length(e) * frac); return "bead"; }
        function testBusy(on: bool): string { if (!root.test) return "test mode off"; AiService.busy = on; return "busy=" + on; }
        function testSuggest(json: string): string { if (!root.test) return "test mode off"; return Suggest.take(json) ? "offer=" + Suggest.offer.kind : "rejected"; }
        function settingsPage(id: string): string { if (!root.test) return "test mode off"; Bus.settingsPage = id; return "page=" + id; }
        // test-only: change an assistant setting the way the settings page does ("ask", "local", "model", "folder")
        function testAiSet(what: string, value: string): string { if (!root.test) return "test mode off";
            if (what === "ask") AiSettings.setAskFirst(value === "1"); else if (what === "local") AiSettings.setLocal("enabled", value === "1");
            else if (what === "model") return String(AiSettings.setModel(value)); else if (what === "folder") return String(AiSettings.addFolder(value)); else return "unknown";
            return "ok"; }
        function testQuiet(): string { if (!root.test) return "test mode off"; Notifs.dnd = true; Notifs.clearQueue(); return "quiet"; }
        function clearNotes(): string { if (!root.test) return "test mode off"; Notifs.clearQueue(); return "cleared"; }
        function swaps(): string { return root.test ? JSON.stringify(Cur.swapMap) : "test mode off"; }
        function perfStart(): string { return root.test ? Cur.recStart() : "test mode off"; }
        function perfStop(): string { return root.test ? Cur.recStop() : "test mode off"; }
        function spotFill(text: string): string { if (!root.test) return "test mode off"; return Cur.toggleUser("ai", text); }
        function kbdState(): string { return root.test ? Cur.describe() : "test mode off"; }
    }
}
