pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../host"

// Shared live hourly API feeds reader for both shells.
// Watches `$MODEX_STATE_DIR/feeds/index.json` written atomically by `modex-ai-daemon` (or `--feeds-poll`).
// All feed text is untrusted: plain text, clamped, never loaded as URLs.
Singleton {
    id: root
    property var providers: []          // [{id, name, status, configured, enabled, summary, updatedAt, error}]
    property var snapshots: ({})        // providerId -> sanitized snapshot
    property real updatedAt: 0
    property bool refreshing: false

    readonly property string weatherSummary: summaryOf("weather")
    readonly property string transitSummary: summaryOf("transit")
    readonly property string spotifySummary: summaryOf("spotify")
    readonly property string archSummary: summaryOf("arch_pulse")
    readonly property int updatesCount: numOf("arch_pulse", "totalUpdates", 0)
    readonly property int unreadGithub: numOf("github", "unreadCount", 0)
    readonly property int unreadEmail: numOf("email", "unreadCount", 0)

    readonly property string glanceLine: {
        const parts = [];
        if (transitSummary !== "" && statusOf("transit") === "ok") parts.push(transitSummary.slice(0, 48));
        if (updatesCount > 0) parts.push(updatesCount + " updates");
        if (unreadEmail > 0) parts.push(unreadEmail + " mail");
        if (unreadGithub > 0) parts.push(unreadGithub + " GH");
        return parts.slice(0, 3).join("  ·  ");
    }

    function str(x, n) { return typeof x === "string" ? x.replace(/[\u0000-\u001f\u007f]+/g, " ").slice(0, n) : ""; }
    function statusOf(pid) { const s = snapshots[pid]; return s && typeof s.status === "string" ? s.status : ""; }
    function summaryOf(pid) { const s = snapshots[pid]; return s && typeof s.summary === "string" ? s.summary : ""; }
    function numOf(pid, key, fallback) {
        const s = snapshots[pid];
        const v = s && s.data ? s.data[key] : undefined;
        return (typeof v === "number" && isFinite(v)) ? Math.round(v) : fallback;
    }

    function applyText(txt) {
        if (!txt || txt.trim() === "") return;
        let obj; try { obj = JSON.parse(txt); } catch (e) { return; }
        if (!obj || typeof obj !== "object") return;
        updatedAt = typeof obj.updatedAt === "number" ? obj.updatedAt : 0;
        if (Array.isArray(obj.providers)) {
            providers = obj.providers.slice(0, 16).filter(p => p && typeof p.id === "string").map(p => ({
                id: str(p.id, 32),
                name: str(p.name, 48),
                status: str(p.status, 20),
                configured: p.configured === true,
                enabled: p.enabled !== false,
                requiresAuth: p.requiresAuth === true,
                summary: str(p.summary, 180),
                updatedAt: typeof p.updatedAt === "number" ? p.updatedAt : 0,
                error: str(p.error, 120)
            }));
        }
        if (obj.snapshots && typeof obj.snapshots === "object") {
            const clean = {};
            for (const k of Object.keys(obj.snapshots).slice(0, 16)) {
                const s = obj.snapshots[k];
                if (!s || typeof s !== "object") continue;
                clean[str(k, 32)] = {
                    provider: str(s.provider || k, 32),
                    status: str(s.status, 20),
                    updatedAt: typeof s.updatedAt === "number" ? s.updatedAt : 0,
                    summary: str(s.summary, 240),
                    data: (s.data && typeof s.data === "object") ? s.data : ({})
                };
            }
            snapshots = clean;
        }
    }

    function refresh(providerId) {
        if (Host.test || pollProc.running) return;
        refreshing = true;
        const args = providerId ? ["--feeds-poll", String(providerId)] : ["--feeds-poll"];
        pollProc.command = [Host.aiDir + "/.venv/bin/python", Host.aiDir + "/modex_ai.py"].concat(args);
        pollProc.running = true;
    }

    FileView {
        id: idxFile
        path: Host.stateDir + "/feeds/index.json"
        watchChanges: true
        onLoaded: root.applyText(text())
        onFileChanged: reload()
    }

    Process {
        id: pollProc
        environment: ({ MODEX_CONFIG_DIR: Host.configDir, MODEX_STATE_DIR: Host.stateDir })
        onExited: { root.refreshing = false; idxFile.reload(); }
    }
}
