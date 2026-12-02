import QtQuick
import "light"
import Quickshell
import Quickshell.Io
import "core"
import "services"
import "components/icons/IconReg.js" as Reg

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
    function toggleLeft(id) {
        const s = scr();
        if (Ui.isOpen(id, s) && Ui.pinned && Island.userState === "") { Ui.dismiss(); return "closed"; }
        Island.reset();
        Ui.pin(id, s, 0, "left"); return "open";
    }
    function toggleHub() { return toggleLeft("hub"); }
    // "main" | wifi | bt | audio | display | focus | power (control center pages) or sound | net | power | notifs | tray | sys (focused views)
    function viewKeyFor(page) {
        const m = { sound: "v-sound", net: "v-net", wifi: "wifi", battery: "v-power", notifs: "v-notifs", tray: "v-tray", sys: "v-sys", power: "power" };
        return page === "" ? "main" : (m[page] || page);
    }
    // test-only: icon centre vs cap-height centre of sibling labels, and boxed icons vs their parent's centre; tolerance 0.5 px
    function alignReport() {
        const tol = 0.5, off = [];
        let rows = 0, boxes = 0, n = 0, worst = 0;
        for (const ic of Reg.icons) {
            if (!ic || !ic.visible || ic.width <= 0 || !ic.parent || !ic.Window.window) continue;
            n++;
            const c = ic.mapToItem(null, ic.width / 2, ic.height / 2);
            const id = (ic.name || "?") + "@" + Math.round(c.x) + "," + Math.round(c.y);
            // labels on the same line: siblings, or the one label beside the icon (two-line columns are skipped)
            const cands = [];
            let anc = ic.parent;
            for (let k = 0; k < 2 && anc.parent; k++) anc = anc.parent;
            const within = (l) => { for (let o = l.parent; o; o = o.parent) if (o === anc) return true; return false; };
            for (const l of Reg.labels) {
                if (!l || !l.visible || l.text === "" || l.lineCount > 1 || !l.Window.window || !within(l)) continue;
                const lp = l.mapToItem(null, 0, 0);
                const d = Math.abs(l.capCenterY() - c.y);
                if (d > Math.max(ic.height, l.height) * 0.75 || Math.abs(lp.x - c.x) > 220) continue;
                cands.push({ l: l, d: d });
            }
            const sib = cands.filter(x => x.l.parent === ic.parent);
            for (const x of (sib.length > 0 ? sib : (cands.length === 1 ? cands : []))) {
                rows++; worst = Math.max(worst, x.d);
                if (x.d > tol) off.push(id + " vs label '" + x.l.text.substring(0, 12) + "' dy=" + x.d.toFixed(2));
            }
            if (ic.check === "box") {
                boxes++;
                const pc = ic.parent.mapToItem(null, ic.parent.width / 2, ic.parent.height / 2);
                const dx = Math.abs(pc.x - c.x), dy = Math.abs(pc.y - c.y); worst = Math.max(worst, dx, dy);
                if (dx > tol || dy > tol) off.push(id + " vs box dx=" + dx.toFixed(2) + " dy=" + dy.toFixed(2));
            }
        }
        return { n: n, rows: rows, boxes: boxes, worst: worst, off: off };
    }
    IpcHandler {
        target: "modex"
        function setTheme(id: string): string { return Settings.setTheme(id) ? ("theme=" + Settings.theme) : ("unknown theme: " + id); }
        function cycleTheme(): string { Settings.cycleTheme(); return "theme=" + Settings.theme; }
        function setBarStyle(id: string): string { Settings.setBarStyle(id); return "barStyle=" + Settings.layout; }
        function setPreset(id: string): string { return Settings.applyPreset(id) ? "preset=" + id : "unknown preset"; }
        function cyclePreset(): string { Settings.cyclePreset(); return "preset=" + (Settings.activePreset ? Settings.activePreset.id : "custom"); }
        function cycleBarStyle(): string { Settings.cycleBarStyle(); return "barStyle=" + Settings.layout; }
        function setLayout(id: string): string { Settings.setBarStyle(id); return "barStyle=" + Settings.layout; }
        function cycleLayout(): string { Settings.cycleBarStyle(); return "barStyle=" + Settings.layout; }
        function setMode(mode: string): string { return "mode: not in Islands"; }
        function setRest(rest: string): string { return "rest: not in Islands"; }
        function setMaterial(id: string): string {
            if (Settings.materials.indexOf(id) < 0) return "unknown material: " + id;
            Settings.set("material", id);
            return "material=" + Settings.material;
        }
        // the calendar opens in the centre island, the hub in the left one (both pinned, like a click)
        function toggleCalendar(): string { return "calendar=" + root.toggleOn("calendar"); }
        function toggleHub(): string { return "hub=" + root.toggleHub(); }
        function toggleClipboard(): string { return "clipboard=" + root.toggleHub(); }
        function toggleNotes(): string { return "notes: not in Islands"; }
        function togglePower(): string { return toggleControlCenter("power"); }
        function toggleThemes(): string {
            const s = root.scr();
            if (Ui.isOpen("settings", s) && Ui.pinned && Island.userState === "" && Island.settingsPage !== "looks") {
                Island.settingsPage = "looks";
                return "themes=open";
            }
            Island.settingsPage = "looks";
            return "themes=" + root.toggleOn("settings");
        }
        // control center on the right island, optionally on a page or a focused view (see viewKeyFor)
        function toggleControlCenter(page: string): string {
            const s = root.scr(), want = root.viewKeyFor(page);
            if (Ui.openSide === "right" && Ui.openScreen === s && Ui.pinned && Island.userState === "" && Island.ccPage === want) { Ui.dismiss(); return "controlCenter=closed"; }
            Island.reset();
            const id = Settings.right.indexOf("network") >= 0 ? "network" : (Settings.right.length > 0 ? Settings.right[0] : "");
            if (id === "") return "no status modules";
            Ui.pin(id, s, 0, "right"); Island.setCcPage(want); return "controlCenter=open";
        }
        function settingsPage(id: string): string { if (!root.test) return "test mode off"; Island.settingsPage = id; return "page=" + id; }
        function toggleMedia(): string { const s = root.scr(); if (Island.mediaOpen) { Island.mediaOpen = false; return "media=closed"; } Ui.closePanels(); Island.mediaPeek(s); return "media=open"; }
        // test-only: force activities ("music,timer,focus,ai,charging,files") and open or close the split group
        function splitTest(kinds: string, open: bool): string {
            if (!root.test) return "test mode off";
            Island.testActs = kinds === "" ? [] : kinds.split(",");
            if (open) { Island.splitPinned = true; Island.splitScreen = root.scr(); } else Island.splitClose();
            return "split=" + (open ? Island.activities.length : "closed");
        }
        function testSuggest(json: string): string { if (!root.test) return "test mode off"; return Suggest.take(json) ? "offer=" + Suggest.offer.kind : "rejected"; }
        // test-only: change an assistant setting the way the settings page does ("ask", "local", "model", "folder")
        function testAiSet(what: string, value: string): string { if (!root.test) return "test mode off";
            if (what === "ask") AiSettings.setAskFirst(value === "1"); else if (what === "local") AiSettings.setLocal("enabled", value === "1");
            else if (what === "model") return String(AiSettings.setModel(value)); else if (what === "folder") return String(AiSettings.addFolder(value)); else return "unknown";
            return "ok"; }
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
        function toggleAgent(): string {
            const s = root.scr();
            Ui.closePanels();
            if (Island.userState === "ai" && AiService.agentMode) {
                AiService.setAgentMode(false);
                Island.userState = "";
                return "agent=closed";
            }
            AiService.setAgentMode(true);
            Island.openAi(s, "", false);
            Island.userState = "ai";
            return "agent=open";
        }
        // voice: one press records, the next sends; selection and screen region open the assistant with chips
        function toggleVoice(): string { return "voice=" + AiInput.toggleVoice(); }
        function askSelection(): string { return "selection=" + AiInput.takeSelection(); }
        function askScreen(): string { return "screen=" + AiInput.pickScreen(); }
        function testInput(): string { return root.test ? AiInput.describe() : "test mode off"; }
        function testChip(id: string): string { if (!root.test) return "test mode off"; AiInput.chip(id); return AiInput.describe(); }
        function testAsk(question: string): string { if (!root.test) return "test mode off"; AiInput.ask(question); return AiInput.describe(); }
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
            if (k === "brightness") Sys.readBright();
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
            if (id === "clock" || id === "calendar") Island.openCalendar(s, false); else if (id === "stats") Ui.hover("stats", s, 0, "left"); else if (Settings.left.indexOf(id) >= 0 || id === "hub") Ui.hover("hub", s, 0, "left"); else Ui.hover(id, s, 0, "right");
            return "hover=" + id;
        }
        // test-only: pick a status view (sound | net | battery | notifs | tray | sys | main | wifi ...) on the open right panel
        function statusView(page: string): string { if (!root.test) return "test mode off"; Island.setCcPage(root.viewKeyFor(page)); return "view=" + Island.ccPage; }
        function uiState(): string { return root.test ? [Ui.openId, Ui.openSide, Ui.openScreen, Ui.pinned, Ui.overScreen, Ui.dragging, Island.ccPage].join("|") : "test mode off"; }
        function backdropState(): string { return root.test ? (Island.bdStates[root.scr()] || "none") : "test mode off"; }
        // test-only: push a canned widget (weather|timer|math|system|card) or a raw JSON event through the same validation path as the backend
        function testWidget(kind: string): string { if (!root.test) return "test mode off"; const d = AiService.testSet(kind); if (!d) return "unknown kind"; AiService.testEvent({ type: "widget", kind: kind, data: d }); return "widgets=" + AiService.widgets.length; }
        function testEvent(json: string): string { if (!root.test) return "test mode off"; AiService.handle(json); return "widgets=" + AiService.widgets.length + " timers=" + AiService.timers.length; }
        function testClearWidgets(): string { if (!root.test) return "test mode off"; AiService.widgets = []; AiService.timers = []; return "cleared"; }
        function spotFill(text: string): string { if (!root.test) return "test mode off"; Island.reset(); Island.openLauncher(root.scr()); Island.spotPrefill = text; return "filled"; }
        function testBusy(on: bool): string { if (!root.test) return "test mode off"; AiService.busy = on; return "busy=" + on; }
        function testArt(path: string): string { if (!root.test) return "test mode off"; Media.testArt = path === "" ? "" : "file://" + path; return "art"; }
        function testSpeed(): string { return root.test ? "light.rate=" + Light.rate.toFixed(3) + " t=" + Light.t.toFixed(2) : "test mode off"; }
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
        function alignCheck(): string {
            if (!root.test) return "test mode off";
            const r = root.alignReport();
            return (r.off.length === 0 ? "ok" : "off=" + r.off.length) + " icons=" + r.n + " rows=" + r.rows + " boxes=" + r.boxes + " worst=" + r.worst.toFixed(2) + "px unknown=" + JSON.stringify(Object.keys(Reg.unknown))
                + (r.off.length ? " | " + r.off.slice(0, 12).join(" ; ") : "");
        }
        function testSep(v: real): string { if (!root.test) return "test mode off"; Island.testSep = v; return "sep=" + v; }
        function layoutCheck(): string { return root.test ? Island.layoutCheck() : "test mode off"; }
        function perfStart(): string { if (!root.test) return "test mode off"; root.probe.start(); return "perf started"; }
        function perfStop(): string { return root.test ? root.probe.stop() : "test mode off"; }
    }
}
