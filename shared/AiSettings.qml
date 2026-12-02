pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../host"

// The assistant's settings for both shells: the keys of shell.json "ai" (written through Host.setAi, which keeps every other
// key) and the memory, routine and search listings the backend prints as JSON. Everything listed is untrusted: plain text,
// clipped, and handed back to the backend only as argv.
Singleton {
    id: root
    readonly property var raw: Host.aiRaw && typeof Host.aiRaw === "object" && !Array.isArray(Host.aiRaw) ? Host.aiRaw : ({})
    readonly property var local: raw.local && typeof raw.local === "object" ? raw.local : ({})
    readonly property bool askFirst: raw.autonomy !== undefined && raw.autonomy !== "high" && raw.autonomy !== "full"
    readonly property bool fullControl: raw.autonomy === "full"
    readonly property bool localOn: local.enabled !== false
    readonly property string model: typeof local.model === "string" ? local.model : "gemma4:e4b"
    readonly property bool history: raw.history !== false
    readonly property var folders: Array.isArray(raw.index) ? raw.index.filter(x => typeof x === "string").slice(0, 20) : (raw.index === undefined ? ["~/modex"] : [])
    property string error: ""

    function put(key, value) { const o = Object.assign({}, raw); o[key] = value; Host.setAi(o); }
    function setAskFirst(on) { put("autonomy", on ? "ask" : "high"); }
    function setFullControl(on) { put("autonomy", on ? "full" : "high"); }
    function setHistory(on) { put("history", on); }
    function setLocal(key, value) { const l = Object.assign({}, local); l[key] = value; put("local", l); }
    function setModel(text) {
        const m = text.trim();
        if (!/^[A-Za-z0-9][A-Za-z0-9._:\/-]{0,79}$/.test(m) || /cloud$/.test(m)) { error = "That is not a local model name."; return false; }
        error = ""; setLocal("model", m); return true;
    }
    // extra search folders stay inside the home directory
    function addFolder(text) {
        let f = text.trim().replace(/\/+$/, "");
        if (Host.home !== "" && f.indexOf(Host.home + "/") === 0) f = "~" + f.slice(Host.home.length);
        if (!/^~\/[^\u0000-\u001f]{1,300}$/.test(f) || f.split("/").some(x => x === ".." || x === ".")) { error = "Give a folder inside your home, like ~/Projects."; return false; }
        error = "";
        if (folders.indexOf(f) < 0 && folders.length < 20) put("index", folders.concat([f]));
        return true;
    }
    function removeFolder(f) { put("index", folders.filter(x => x !== f)); }

    // ---- listings
    property var notes: []            // {note, kind, text}
    property int noteCount: 0
    property string vault: ""
    property var routines: []         // {id, name, schedule, prompt, enabled}
    property var feeds: []            // {id, name, status, configured, enabled, summary}
    property string memoryStatsLine: ""
    property string indexLine: ""
    function str(x, n) { return typeof x === "string" ? x.replace(/[\u0000-\u001f\u007f]+/g, " ").slice(0, n) : ""; }
    function handle(line) {
        let e; try { e = JSON.parse(line); } catch (x) { return; }
        if (!e || typeof e !== "object") return;
        if (e.type === "memory") {
            vault = str(e.vault, 600); noteCount = Number(e.count) || 0;
            notes = (Array.isArray(e.notes) ? e.notes : []).slice(0, 100).filter(n => n && typeof n.note === "string").map(n => ({
                note: n.note.slice(0, 120), shown: str(n.note, 60), kind: str(n.kind, 12),
                text: str((Array.isArray(n.lines) ? n.lines : []).map(l => String(l).replace(/ \^m-[0-9a-f]{8}$/, "").replace(/^- /, "")).join("  ·  "), 200) }));
        } else if (e.type === "routines") {
            routines = (Array.isArray(e.jobs) ? e.jobs : []).slice(0, 40).filter(j => j && /^[A-Za-z0-9_-]{1,60}$/.test(String(j.id))).map(j => ({
                id: String(j.id), name: str(j.name, 60), schedule: str(j.schedule, 60), prompt: str(j.prompt, 160), enabled: j.enabled !== false }));
        } else if (e.type === "index") {
            indexLine = (Number(e.files) || 0) + " files indexed" + (e.running === true ? ", updating" : "");
        } else if (e.type === "feeds") {
            feeds = (Array.isArray(e.providers) ? e.providers : []).slice(0, 16).filter(p => p && typeof p.id === "string").map(p => ({
                id: str(p.id, 32), name: str(p.name, 48), status: str(p.status, 20),
                configured: p.configured === true, enabled: p.enabled !== false,
                summary: str(p.summary || (p.configured ? "Ready" : "Not configured"), 160) }));
        } else if (e.type === "memory_stats") {
            memoryStatsLine = (Number(e.activeMemories) || 0) + " active · " + (Number(e.episodes) || 0) + " episodes · " + (Number(e.links) || 0) + " links";
        } else if ((e.type === "memory_forget" || e.type === "routine") && e.ok !== true) error = str(e.error, 200) || "That did not work.";
        else if (e.type === "error") error = str(e.text, 200);
    }
    function refresh() {
        error = "";
        if (Host.test) { testData(); return; }
        for (const p of [memProc, jobProc, idxProc, feedsProc, statsProc]) if (!p.running) p.running = true;
    }
    function refreshFeeds() {
        if (Host.test) return;
        act(["--feeds-poll"]);
    }
    function consolidateMemory() {
        if (Host.test) return;
        act(["--memory-consolidate"]);
    }
    function act(args) {
        if (Host.test || actProc.running) return;
        error = "";
        actProc.command = AiService.base().concat(args);
        actProc.running = true;
    }
    function forget(note) {
        if (Host.test) { notes = notes.filter(n => n.note !== note); return; }
        act(["--memory-forget", note.charAt(0) === "-" ? " " + note : note]);
    }
    function toggleRoutine(id) {
        if (Host.test) { routines = routines.map(r => r.id === id ? Object.assign({}, r, { enabled: !r.enabled }) : r); return; }
        act(["--routine", "toggle", id]);
    }
    function removeRoutine(id) {
        if (Host.test) { routines = routines.filter(r => r.id !== id); return; }
        act(["--routine", "remove", id]);
    }
    function openVault() { if (vault.charAt(0) === "/" && !Host.test) Quickshell.execDetached(["xdg-open", vault]); }
    function testData() {
        handle(JSON.stringify({ type: "memory", vault: Host.home + "/Documents/Modex", count: 2, notes: [
            { note: "Anna", kind: "person", lines: ["- Anna's birthday is on 3 May ^m-0a1b2c3d"] }, { note: "Coffee", kind: "preference", lines: ["- Likes oat milk in coffee ^m-0a1b2c3e"] }] }));
        handle(JSON.stringify({ type: "routines", jobs: [{ id: "a1b2c3", name: "Morning brief", schedule: "daily 08:00", prompt: "Weather and today's events", enabled: true },
            { id: "d4e5f6", name: "Weekly tidy", schedule: "Fri 17:00", prompt: "List large new downloads", enabled: false }] }));
        handle(JSON.stringify({ type: "index", files: 1284 }));
        handle(JSON.stringify({ type: "memory_stats", activeMemories: 14, episodes: 42, links: 9 }));
        handle(JSON.stringify({ type: "feeds", providers: [
            { id: "weather", name: "Weather & Air Quality", status: "ok", configured: true, enabled: true, summary: "Graz: 12°C Clear · AQI 18" },
            { id: "transit", name: "Verbundlinie Transit (TRIAS)", status: "ok", configured: true, enabled: true, summary: "Jakominiplatz: 1 Eggenberg 11:33 (+3m)" },
            { id: "spotify", name: "Spotify", status: "unconfigured", configured: false, enabled: true, summary: "Not configured (modex-ctl connect spotify)" }
        ] }));
    }

    component Listing: Process { environment: AiService.env; stdout: SplitParser { onRead: l => root.handle(l) } }
    Listing { id: memProc; command: AiService.base().concat(["--memory"]) }
    Listing { id: jobProc; command: AiService.base().concat(["--routines"]) }
    Listing { id: idxProc; command: AiService.base().concat(["--index", "--status"]) }
    Listing { id: feedsProc; command: AiService.base().concat(["--feeds"]) }
    Listing { id: statsProc; command: AiService.base().concat(["--memory-stats"]) }
    Listing { id: actProc; onExited: { if (!memProc.running) memProc.running = true; if (!jobProc.running) jobProc.running = true; if (!feedsProc.running) feedsProc.running = true; if (!statsProc.running) statsProc.running = true; } }
}
