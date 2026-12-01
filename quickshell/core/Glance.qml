pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../services"

// The one most useful thing for the resting centre island, from local data only (never asks for anything): an event that
// starts within the hour, weather the assistant fetched recently, a to-do due today, waiting notifications, a screenshot
// or download offer that timed out. kind "" means nothing to say: the island shows its quiet line.
Singleton {
    id: g
    property var events: []              // today's {title, start "HH:mm"}
    property var due: []                 // texts of open to-dos whose "due" is today
    readonly property string today: Qt.formatDate(Clock.now, "yyyy-MM-dd")
    function clip(s) { return typeof s === "string" ? s.replace(/[\u0000-\u001f\u007f]+/g, " ").trim().slice(0, 80) : ""; }
    function list(raw, key) { try { const d = JSON.parse(raw); const a = Array.isArray(d) ? d : d[key]; return Array.isArray(a) ? a.slice(0, 500) : []; } catch (e) { return []; } }

    readonly property var soon: {
        const now = Clock.now.getHours() * 60 + Clock.now.getMinutes();
        let best = null;
        for (const e of events) {
            if (!e || e.date !== today || !/^\d{2}:\d{2}$/.test(e.start_time || "")) continue;
            const m = Number(e.start_time.slice(0, 2)) * 60 + Number(e.start_time.slice(3)) - now, t = clip(e.title);
            if (t !== "" && m >= 0 && m <= 60 && (!best || m < best.mins)) best = { title: t, mins: m };
        }
        return best;
    }
    readonly property var weather: {
        const w = AiService.lastByKind.weather;
        return w && Clock.now.getTime() - AiService.weatherAt < 5400000 ? w : null;
    }
    readonly property var now_: {
        if (Settings.centerRest !== "glance") return { kind: "", icon: "", text: "" };
        if (soon) return { kind: "event", icon: "clock", text: soon.title + (soon.mins === 0 ? " now" : " in " + soon.mins + " min") };
        if (weather) return { kind: "weather", icon: "weather", text: Math.round(weather.tempC) + "° · " + weather.condition };
        if (due.length > 0) return { kind: "todo", icon: "check", text: due.length === 1 ? due[0] : due.length + " to-dos due today" };
        if (Notifs.unread > 0) return { kind: "notes", icon: "bell", text: Notifs.unread === 1 ? "1 notification" : Notifs.unread + " notifications" };
        const r = Suggest.recent;
        if (r && !Suggest.show) return { kind: "offer", icon: r.kind === "screenshot" ? "camera" : "file", text: r.title };
        return { kind: "", icon: "", text: "" };
    }
    FileView { path: Settings.stateDir + "/ai-calendar.json"; watchChanges: true; printErrors: false
        onLoaded: g.events = g.list(text(), "events"); onFileChanged: reload(); onLoadFailed: g.events = [] }
    FileView { path: Settings.stateDir + "/ai-todos.json"; watchChanges: true; printErrors: false
        onLoaded: g.due = g.list(text(), "items").filter(x => x && x.done !== true && x.due === g.today).map(x => g.clip(x.text)).filter(t => t !== "")
        onFileChanged: reload(); onLoadFailed: g.due = [] }
}
