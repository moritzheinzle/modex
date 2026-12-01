pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../core"
import "../services"
import "../components"

// Hub card: upcoming calendar events, interactive to-do list, and active scheduled AI jobs.
Column {
    id: v
    spacing: Theme.sp(8)

    readonly property string calPath: Settings.stateDir !== "" ? Settings.stateDir + "/ai-calendar.json" : ""
    readonly property string todosPath: Settings.stateDir !== "" ? Settings.stateDir + "/ai-todos.json" : ""
    readonly property string cronsPath: Settings.stateDir !== "" ? Settings.stateDir + "/ai-crons.json" : ""

    property var _rawEvents: []
    property var todos: []
    property var crons: []

    property bool _writing: false
    property bool _dirty: false
    property string _pendingJson: ""
    property string _lastWritten: ""

    readonly property string todayIso: Qt.formatDate(Clock.now, "yyyy-MM-dd")
    readonly property string tomorrowIso: {
        const d = new Date(Clock.now.getFullYear(), Clock.now.getMonth(), Clock.now.getDate() + 1);
        return Qt.formatDate(d, "yyyy-MM-dd");
    }
    readonly property var upcoming: _rawEvents.filter(e => e.date >= todayIso).slice(0, 20)
    readonly property bool hasDone: todos.some(t => !!t.done)
    readonly property int openCount: todos.filter(t => !t.done).length

    function cleanStr(x, maxLen) {
        return typeof x === "string" ? x.replace(/[\u0000-\u0008\u000b-\u001f\u007f]/g, "").trim().slice(0, maxLen) : "";
    }

    function fmtEventDate(iso) {
        if (iso === todayIso) return "Today";
        if (iso === tomorrowIso) return "Tomorrow";
        const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(iso);
        if (!m) return iso;
        const dt = new Date(parseInt(m[1], 10), parseInt(m[2], 10) - 1, parseInt(m[3], 10));
        return Qt.formatDate(dt, "ddd d MMM");
    }

    function fmtInterval(sec) {
        if (typeof sec !== "number" || !isFinite(sec) || sec <= 0) return "";
        if (sec < 60) return "every " + Math.round(sec) + "s";
        if (sec < 3600) return "every " + Math.round(sec / 60) + "m";
        if (sec < 86400) return "every " + Math.round(sec / 3600) + "h";
        return "every " + Math.round(sec / 86400) + "d";
    }

    function fmtCronNext(val) {
        if (typeof val === "number" && isFinite(val) && val > 0) {
            const ms = val > 1e12 ? val : val * 1000;
            const d = new Date(ms);
            const iso = Qt.formatDate(d, "yyyy-MM-dd");
            const tm = Qt.formatTime(d, Settings.clock24 ? "HH:mm" : "h:mm AP");
            return iso === todayIso ? tm : (Qt.formatDate(d, "ddd") + " " + tm);
        }
        return cleanStr(val, 40);
    }

    function parseCalendar(raw) {
        try {
            const d = JSON.parse(raw);
            const arr = Array.isArray(d) ? d : (d && Array.isArray(d.events) ? d.events : []);
            const out = [];
            for (const ev of arr) {
                if (!ev || typeof ev !== "object") continue;
                const title = cleanStr(ev.title, 120);
                const dt = cleanStr(ev.date, 16);
                if (title === "" || !/^\d{4}-\d{2}-\d{2}$/.test(dt)) continue;
                const st = cleanStr(ev.start_time, 10);
                out.push({
                    id: cleanStr(String(ev.id || out.length), 48),
                    title: title,
                    date: dt,
                    startTime: /^\d{2}:\d{2}$/.test(st) ? st : "",
                    location: cleanStr(ev.location, 80)
                });
            }
            out.sort((a, b) => {
                if (a.date !== b.date) return a.date < b.date ? -1 : 1;
                const ta = a.startTime || "00:00", tb = b.startTime || "00:00";
                if (ta !== tb) return ta < tb ? -1 : 1;
                return a.title.toLowerCase() < b.title.toLowerCase() ? -1 : 1;
            });
            _rawEvents = out;
        } catch (e) {
            _rawEvents = [];
        }
    }

    function parseTodos(raw) {
        if (raw === _lastWritten && raw !== "") return;
        try {
            const d = JSON.parse(raw);
            const arr = (d && Array.isArray(d.items)) ? d.items : (Array.isArray(d) ? d : []);
            const out = [];
            for (const x of arr) {
                if (!x || typeof x !== "object" || typeof x.text !== "string") continue;
                const txt = cleanStr(x.text, 200);
                if (txt === "") continue;
                const item = { text: txt, done: x.done === true };
                if (typeof x.ts === "number" && isFinite(x.ts)) item.ts = x.ts;
                out.push(item);
                if (out.length >= 100) break;
            }
            if (JSON.stringify({ items: out }) === JSON.stringify({ items: todos })) return;
            todos = out;
        } catch (e) {}
    }

    function parseCrons(raw) {
        try {
            const d = JSON.parse(raw);
            const arr = Array.isArray(d) ? d
                : (d && typeof d === "object"
                    ? (Array.isArray(d.jobs) ? d.jobs
                        : (Array.isArray(d.crons) ? d.crons
                            : (Array.isArray(d.items) ? d.items : [])))
                    : []);
            const offStates = ["disabled", "paused", "stopped", "inactive", "done", "cancelled", "canceled"];
            const out = [];
            for (const j of arr) {
                if (!j || typeof j !== "object") continue;
                if (j.enabled === false || j.active === false || j.paused === true) continue;
                if (typeof j.status === "string" && offStates.indexOf(j.status.toLowerCase()) >= 0) continue;
                const label = cleanStr(j.name || j.title || j.label || j.prompt || j.task || j.command || j.id || "", 120);
                if (label === "") continue;
                let sched = cleanStr(j.schedule || j.cron || j.expr || "", 60);
                if (sched === "") {
                    const iv = typeof j.intervalSec === "number" ? j.intervalSec
                        : (typeof j.interval_sec === "number" ? j.interval_sec
                            : (typeof j.interval === "number" ? j.interval : 0));
                    sched = iv > 0 ? fmtInterval(iv) : cleanStr(j.interval, 40);
                }
                const nextRaw = j.nextRun !== undefined ? j.nextRun
                    : (j.next_run !== undefined ? j.next_run
                        : (j.nextRunAt !== undefined ? j.nextRunAt
                            : (j.next_at !== undefined ? j.next_at : j.next)));
                const nextStr = fmtCronNext(nextRaw);
                const meta = sched !== "" && nextStr !== "" ? (sched + " · " + nextStr) : (sched || nextStr);
                out.push({ id: cleanStr(String(j.id || out.length), 48), label: label, meta: meta });
                if (out.length >= 20) break;
            }
            crons = out;
        } catch (e) {
            crons = [];
        }
    }

    function saveTodos() {
        if (todosPath === "") return;
        _pendingJson = JSON.stringify({ items: todos }, null, 2) + "\n";
        _lastWritten = _pendingJson;
        if (_writing) {
            _dirty = true;
            return;
        }
        _flushSave();
    }

    function _flushSave() {
        _dirty = false;
        _writing = true;
        writer.payload = _pendingJson;
        writer.command = [
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && umask 077 && cat > \"$1.tmp.$$\" && mv -f \"$1.tmp.$$\" \"$1\"",
            "sh", todosPath
        ];
        writer.stdinEnabled = true;
        writer.running = true;
    }

    function addTodo(rawText) {
        const t = cleanStr(rawText, 200);
        if (t === "" || todos.length >= 100) return;
        todos = todos.concat([{ text: t, done: false, ts: Math.floor(Date.now() / 1000) }]);
        addField.text = "";
        saveTodos();
    }

    function toggleTodo(idx) {
        if (idx < 0 || idx >= todos.length) return;
        todos = todos.map((item, i) => {
            if (i !== idx) return item;
            const copy = Object.assign({}, item);
            copy.done = !item.done;
            return copy;
        });
        saveTodos();
    }

    function removeTodo(idx) {
        if (idx < 0 || idx >= todos.length) return;
        todos = todos.filter((_, i) => i !== idx);
        saveTodos();
    }

    function clearDone() {
        todos = todos.filter(x => !x.done);
        saveTodos();
    }

    FileView {
        id: calFile
        path: v.calPath
        watchChanges: true
        printErrors: false
        onLoaded: v.parseCalendar(text())
        onFileChanged: reload()
        onLoadFailed: v._rawEvents = []
    }

    FileView {
        id: todosFile
        path: v.todosPath
        watchChanges: true
        printErrors: false
        onLoaded: v.parseTodos(text())
        onFileChanged: if (!v._writing) reload()
        onLoadFailed: v.todos = []
    }

    FileView {
        id: cronsFile
        path: v.cronsPath
        watchChanges: true
        printErrors: false
        onLoaded: v.parseCrons(text())
        onFileChanged: reload()
        onLoadFailed: v.crons = []
    }

    Process {
        id: writer
        property string payload: ""
        stdinEnabled: false
        onStarted: {
            write(payload);
            stdinEnabled = false;
        }
        onExited: {
            v._writing = false;
            if (v._dirty) v._flushSave();
        }
    }

    // ---- Upcoming calendar events
    Column {
        width: parent.width
        spacing: Theme.sp(5)

        RowLayout {
            width: parent.width
            Title { text: v.upcoming.length > 0 ? "Events · " + v.upcoming.length : "Events"; Layout.fillWidth: true }
        }

        Label {
            visible: v.upcoming.length === 0
            width: parent.width
            text: "No upcoming events"
            color: Theme.muted
            font.pixelSize: Theme.fsSmall
        }

        Flickable {
            id: evFlick
            visible: v.upcoming.length > 0
            width: parent.width
            height: Math.min(Theme.sp(136), evCol.implicitHeight)
            contentHeight: evCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Column {
                id: evCol
                width: evFlick.width
                spacing: Theme.sp(4)

                Repeater {
                    model: v.upcoming
                    Rectangle {
                        id: evRow
                        required property var modelData
                        readonly property bool isToday: modelData.date === v.todayIso
                        width: evCol.width
                        height: evInner.implicitHeight + Theme.sp(10)
                        radius: Theme.radius * 0.6
                        color: Theme.chip

                        Column {
                            id: evInner
                            x: Theme.sp(8); y: Theme.sp(5)
                            width: parent.width - Theme.sp(16)
                            spacing: 2

                            RowLayout {
                                width: parent.width
                                spacing: Theme.sp(6)
                                Icon {
                                    name: "calendar"
                                    size: Theme.sp(14)
                                    color: evRow.isToday ? Theme.accent : Theme.muted
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: evRow.modelData.title
                                    font.weight: Font.Medium
                                }
                                Label {
                                    text: v.fmtEventDate(evRow.modelData.date) + (evRow.modelData.startTime !== "" ? " " + evRow.modelData.startTime : " · All day")
                                    color: evRow.isToday ? Theme.accent : Theme.muted
                                    font.pixelSize: Theme.fsSmall
                                    elide: Text.ElideNone
                                }
                            }

                            Label {
                                visible: evRow.modelData.location !== ""
                                width: parent.width - Theme.sp(20)
                                x: Theme.sp(20)
                                text: evRow.modelData.location
                                color: Theme.muted
                                font.pixelSize: Theme.fsSmall
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- Interactive to-do list
    Column {
        width: parent.width
        spacing: Theme.sp(5)

        RowLayout {
            width: parent.width
            Title { text: v.openCount > 0 ? "To-do · " + v.openCount : "To-do"; Layout.fillWidth: true }
            Label {
                visible: v.hasDone
                text: "Clear done"
                color: clrDoneMa.containsMouse ? Theme.text : Theme.muted
                font.pixelSize: Theme.fsSmall
                elide: Text.ElideNone
                MouseArea {
                    id: clrDoneMa
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: v.clearDone()
                }
            }
        }

        RowLayout {
            width: parent.width
            spacing: Theme.sp(6)
            Field {
                id: addField
                Layout.fillWidth: true
                placeholder: "Add a to-do..."
                releaseOnAccept: false
                onAccepted: t => v.addTodo(t)
            }
            IconButton {
                icon: "plus"
                implicitWidth: Theme.sp(32)
                implicitHeight: Theme.sp(32)
                active: addField.text.trim() !== ""
                onClicked: v.addTodo(addField.text)
            }
        }

        Label {
            visible: v.todos.length === 0
            width: parent.width
            text: "No to-dos yet"
            color: Theme.muted
            font.pixelSize: Theme.fsSmall
        }

        Flickable {
            id: todoFlick
            visible: v.todos.length > 0
            width: parent.width
            height: Math.min(Theme.sp(176), todoCol.implicitHeight)
            contentHeight: todoCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Column {
                id: todoCol
                width: todoFlick.width
                spacing: Theme.sp(4)

                Repeater {
                    model: v.todos
                    Rectangle {
                        id: todoRow
                        required property var modelData
                        required property int index
                        readonly property bool done: !!modelData.done
                        readonly property bool hot: todoMa.containsMouse || delBtn.hovered
                        width: todoCol.width
                        height: todoInner.implicitHeight + Theme.sp(8)
                        radius: Theme.radius * 0.6
                        color: hot ? Theme.chipHover : Theme.chip
                        Behavior on color { enabled: Theme.motion; ColorAnimation { duration: 110 } }

                        RowLayout {
                            id: todoInner
                            x: Theme.sp(8); y: Theme.sp(4)
                            width: parent.width - Theme.sp(12)
                            spacing: Theme.sp(4)

                            Item {
                                Layout.fillWidth: true
                                implicitHeight: Math.max(Theme.sp(24), todoLbl.implicitHeight + Theme.sp(4))

                                Rectangle {
                                    id: chk
                                    x: 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Theme.sp(16); height: width
                                    radius: Theme.sp(5)
                                    color: todoRow.done ? Theme.good : "transparent"
                                    border.width: 1.5
                                    border.color: todoRow.done ? Theme.good : Theme.muted
                                    Icon {
                                        anchors.centerIn: parent
                                        name: "check"
                                        size: Theme.sp(12)
                                        color: Theme.accentText
                                        visible: todoRow.done
                                        check: "box"
                                    }
                                }

                                Label {
                                    id: todoLbl
                                    x: chk.width + Theme.sp(8)
                                    width: parent.width - x
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: todoRow.modelData.text
                                    color: todoRow.done ? Theme.muted : Theme.text
                                    font.strikeout: todoRow.done
                                    wrapMode: Text.Wrap
                                    elide: Text.ElideNone
                                }

                                MouseArea {
                                    id: todoMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: v.toggleTodo(todoRow.index)
                                }
                            }

                            IconButton {
                                id: delBtn
                                icon: "trash"
                                implicitWidth: Theme.sp(24)
                                implicitHeight: Theme.sp(24)
                                color: hovered ? Theme.chipHover : "transparent"
                                iconColor: hovered ? Theme.bad : Theme.muted
                                onClicked: v.removeTodo(todoRow.index)
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- Active scheduled AI cron jobs (shown only when present)
    Column {
        visible: v.crons.length > 0
        width: parent.width
        spacing: Theme.sp(5)

        Title { text: "Scheduled AI · " + v.crons.length; width: parent.width }

        Flickable {
            id: cronFlick
            width: parent.width
            height: Math.min(Theme.sp(104), cronCol.implicitHeight)
            contentHeight: cronCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Column {
                id: cronCol
                width: cronFlick.width
                spacing: Theme.sp(4)

                Repeater {
                    model: v.crons
                    Rectangle {
                        id: cronRow
                        required property var modelData
                        width: cronCol.width
                        height: Theme.sp(28)
                        radius: Theme.radius * 0.6
                        color: Theme.chip

                        RowLayout {
                            x: Theme.sp(8); y: 0
                            width: parent.width - Theme.sp(16)
                            height: parent.height
                            spacing: Theme.sp(6)

                            Icon {
                                name: "sparkle"
                                size: Theme.sp(14)
                                color: Theme.accent
                            }
                            Label {
                                Layout.fillWidth: true
                                text: cronRow.modelData.label
                                font.weight: Font.Medium
                            }
                            Label {
                                visible: text !== ""
                                text: cronRow.modelData.meta
                                color: Theme.muted
                                font.pixelSize: Theme.fsSmall
                                elide: Text.ElideNone
                            }
                        }
                    }
                }
            }
        }
    }
}
