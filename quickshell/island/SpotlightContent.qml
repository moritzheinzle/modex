import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "../services"
import "../components"

// Spotlight: ONE field for apps, windows, settings, the calculator and the assistant. While typing the
// results are instant; Enter opens a clear match, otherwise asks; Tab or Ctrl+Enter always ask; a leading
// ? always asks. After asking, the same island turns into the answer view with a follow-up field, the
// history of this session (memory only), widgets, new chat and cancel. With Settings.spotlightMerge off
// this is the plain launcher and the assistant keeps its own state.
Item {
    id: c
    property string scrName: ""
    property real maxH: Theme.sp(760)
    readonly property bool merged: Settings.spotlightMerge
    readonly property bool answerView: merged && Island.spotView === "answer"
    readonly property int rowH: Theme.sp(40)
    readonly property int shownRows: Math.min(8, results.length)
    implicitWidth: Theme.sp(580 * Settings.islandScale)
    implicitHeight: answerView ? Math.min(maxH, ans.implicitHeight + Theme.sp(32))
        : Theme.sp(16) + field.implicitHeight + (shownRows > 0 ? Theme.sp(8) + shownRows * rowH : 0) + (merged ? Theme.sp(26) : 0) + (badge.visible ? Theme.sp(32) : 0) + Theme.sp(14)

    // ---- calculator: tokenizer plus recursive descent, no eval of any kind
    function calc(src) {
        const s = src.replace(/×/g, "*").replace(/÷/g, "/");
        if (!/^[0-9+\-*\/%^().\s]+$/.test(s) || !/[0-9]/.test(s) || !/[+\-*\/%^(]/.test(s.trim().replace(/^-/, ""))) return null;
        let i = 0;
        const ws = () => { while (s[i] === " ") i++; };
        function num() {
            ws();
            const m = /^(\d+\.?\d*|\.\d+)/.exec(s.substring(i));
            if (!m) return NaN;
            i += m[0].length; return parseFloat(m[0]);
        }
        function prim() {
            ws();
            if (s[i] === "(") { i++; const v = expr(); ws(); if (s[i] !== ")") return NaN; i++; return v; }
            return num();
        }
        function unary() { ws(); if (s[i] === "-") { i++; return -unary(); } if (s[i] === "+") { i++; return unary(); } return prim(); }
        function pow() { const b = unary(); ws(); if (s[i] === "^") { i++; return Math.pow(b, pow()); } return b; }
        function term() {
            let v = pow();
            for (;;) { ws(); const o = s[i];
                if (o === "*") { i++; v *= pow(); } else if (o === "/") { i++; v /= pow(); } else if (o === "%") { i++; v %= pow(); } else return v; }
        }
        function expr() {
            let v = term();
            for (;;) { ws(); const o = s[i];
                if (o === "+") { i++; v += term(); } else if (o === "-") { i++; v -= term(); } else return v; }
        }
        const r = expr(); ws();
        if (i !== s.length || !isFinite(r)) return null;
        return String(+r.toPrecision(12));
    }
    function actions() {
        const a = [{ name: "Open settings", sub: "Settings", icon: "", run: () => Ui.pin("settings", c.scrName, 0) },
                   { name: "Next theme", sub: "Settings", icon: "", run: () => Settings.cycleTheme() },
                   { name: "Next bar style", sub: "Settings", icon: "", run: () => Settings.cycleBarStyle() },
                   { name: "Toggle quiet notifications", sub: "Settings", icon: "", run: () => { Notifs.dnd = !Notifs.dnd; } },
                   { name: "Start or pause focus timer", sub: "Focus", icon: "", run: () => Focus.toggle() }];
        for (const s of Settings.styles) a.push({ name: "Bar style: " + s, sub: "Settings", icon: "", run: () => Settings.setBarStyle(s) });
        for (const t of Settings.themeIds) a.push({ name: "Theme: " + t, sub: "Settings", icon: "", run: () => Settings.setTheme(t) });
        return a;
    }
    function score(name, q) {
        const n = name.toLowerCase();
        if (n === q) return 100; if (n.startsWith(q)) return 80;
        const i = n.indexOf(q); if (i >= 0) return i === 0 || n[i - 1] === " " ? 60 : 40;
        return -1;
    }
    readonly property string rawQuery: field.text.trim()
    readonly property bool prefixAsk: merged && rawQuery.charAt(0) === "?"
    readonly property string query: prefixAsk ? rawQuery.substring(1).trim() : rawQuery
    property bool navigated: false
    readonly property var results: {
        if (!c.visible || c.answerView) return [];
        const q = query.toLowerCase();
        const out = [];
        const cv = q !== "" && !prefixAsk ? calc(query) : null;
        if (cv !== null) out.push({ kind: "calc", name: "= " + cv, sub: "Enter copies the result", value: cv, glyph: "", s: 1000 });
        const add = (list, kind) => { for (const e of list) { const s = q === "" ? 1 : score(e.name, q); if (s >= 0) out.push(Object.assign({}, e, { kind: kind, s: s })); } };
        if (!prefixAsk) {
            add(DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({ name: e.name, sub: e.genericName || e.comment || "App", entry: e, icon: e.icon })), "app");
            if (q !== "") add(Niri.windows.map(w => ({ name: w.title || w.app_id || "Window", sub: "Window", win: w, iconPath: Niri.iconFor(w.app_id), glyph: "" })), "win");
            if (q !== "") add(c.actions().map(a => Object.assign(a, { glyph: a.icon, icon: "" })), "act");
        }
        const rest = out.filter(o => o.kind !== "calc").sort((a, b) => b.s - a.s).slice(0, q === "" ? 6 : 40);
        const res = out.filter(o => o.kind === "calc").concat(rest);
        if (q !== "") res.push({ kind: "ai", name: (merged ? "Ask: " : "Ask AI: ") + query, sub: merged ? "Tab" : "Assistant", glyph: "", s: 0 });
        return res;
    }
    // the first non-ask result is a clear match when it starts with what was typed (or equals it) and the query is short
    readonly property var best: { const r = results.find(x => x.kind !== "ai"); return r || null; }
    readonly property bool clearMatch: merged && !prefixAsk && best !== null && query !== "" && (best.kind === "calc" || (best.s >= 80 && query.split(/\s+/).length <= 3))
    // what Enter will do, shown on the orb's pill: Search | Open | Calculate | Ask
    readonly property string mode: !merged ? "Search" : (query === "" && !prefixAsk ? "Search" : (prefixAsk ? "Ask" : (clearMatch ? (best.kind === "calc" ? "Calculate" : (best.kind === "act" ? "Run" : "Open")) : "Ask")))
    function ask(text) {
        const t = (text || "").trim();
        if (t === "") return;
        if (merged) { Island.spotView = "answer"; AiService.ask(t); }
        else Island.openAi(c.scrName, t, true);
    }
    function choose(r) {
        if (!r) return;
        if (r.kind === "ai") { c.ask(query); return; }
        Island.closeUser();
        if (r.kind === "app") r.entry.execute();
        else if (r.kind === "win") Niri.focusWindow(r.win.id);
        else if (r.kind === "act") r.run();
        else if (r.kind === "calc") { Island.copy(r.value); Island.osd("custom", "", "Copied", -1, 1400, r.value); }
    }
    function enter() {
        if (!merged) { choose(results[list.currentIndex]); return; }
        if (navigated) { choose(results[list.currentIndex]); return; }
        if (rawQuery === "") { choose(results[list.currentIndex]); return; }
        if (clearMatch) choose(best); else ask(query);
    }
    onVisibleChanged: if (visible) { field.text = ""; list.currentIndex = 0; navigated = false; if (merged && Island.spotPrefill !== "") { field.text = Island.spotPrefill; Island.spotPrefill = ""; field.input.cursorPosition = field.text.length; }
        AiService.refreshQuota(); if (answerView) follow.focusEntry(); else field.focusEntry(); }
    onAnswerViewChanged: { if (answerView) { follow.text = ""; follow.focusEntry(); } else { field.focusEntry(); } }

    // ================= search view
    Item {
        id: search
        visible: !c.answerView
        anchors.fill: parent
        AiOrb { id: orb; visible: c.merged; x: Theme.sp(14); y: Theme.sp(16) + (field.height - height) / 2; width: Theme.sp(34); height: width
            amp: AiService.busy ? 1 : (c.mode === "Ask" ? 0.7 : 0.12) }
        Field { id: field; x: c.merged ? Theme.sp(54) : Theme.sp(16); y: Theme.sp(16); width: parent.width - x - Theme.sp(16); big: true; grabTab: c.merged
            placeholder: c.merged ? "Search, or ask anything  (? to ask)" : "Search apps, windows, actions, or type a sum"
            onTextChanged: c.navigated = false
            onAccepted: t => c.enter()
            onCtrlAccepted: t => { if (c.merged) c.ask(c.query); else c.enter(); }
            onTabbed: c.ask(c.query)
            Keys.onDownPressed: { list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1); c.navigated = true; }
            Keys.onUpPressed: { list.currentIndex = Math.max(0, list.currentIndex - 1); c.navigated = true; }
            Keys.onTabPressed: if (!c.merged) { list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1); c.navigated = true; }
            Rectangle { visible: c.merged && c.rawQuery !== ""; anchors.right: parent.right; anchors.rightMargin: Theme.sp(10); anchors.verticalCenter: parent.verticalCenter
                height: Theme.sp(24); width: mp.implicitWidth + Theme.s3 * 2; radius: height / 2; color: c.mode === "Ask" ? Theme.accent : Theme.chipHover
                Label { id: mp; anchors.centerIn: parent; text: c.mode + (c.clearMatch && c.best ? "" : ""); font.pixelSize: Theme.fsSmall; font.weight: Font.DemiBold; color: c.mode === "Ask" ? Theme.accentText : Theme.text; elide: Text.ElideNone } } }
        ListView {
            id: list
            x: Theme.sp(10); y: field.y + field.height + Theme.sp(8); width: parent.width - Theme.sp(20); height: c.shownRows * c.rowH
            clip: true; model: c.results; currentIndex: 0; reuseItems: true; boundsBehavior: Flickable.StopAtBounds
            onCountChanged: currentIndex = 0
            highlightFollowsCurrentItem: true; highlightMoveDuration: 0
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                width: list.width; height: c.rowH
                readonly property bool cur: row.index === list.currentIndex
                Rectangle { anchors.fill: parent; anchors.margins: 2; radius: height / 2.6; color: row.cur ? Theme.chipHover : "transparent"
                    border.width: row.cur ? 1 : 0; border.color: Theme.rim }
                Row { anchors.fill: parent; anchors.leftMargin: Theme.sp(12); spacing: Theme.sp(12)
                    Item { width: Theme.sp(24); height: parent.height
                        Image { id: ic; anchors.centerIn: parent; width: Theme.sp(24); height: width; sourceSize.width: 48; sourceSize.height: 48; fillMode: Image.PreserveAspectFit; asynchronous: true
                            source: row.modelData.iconPath ? row.modelData.iconPath : (row.modelData.icon ? Quickshell.iconPath(row.modelData.icon, true) : ""); visible: status === Image.Ready }
                        Glyph { anchors.centerIn: parent; visible: ic.status !== Image.Ready; text: row.modelData.glyph || ""; color: row.modelData.kind === "ai" ? Theme.accent : Theme.muted } }
                    Label { anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.sp(24) - Theme.sp(150); text: row.modelData.name; font.weight: row.modelData.kind === "calc" ? Font.DemiBold : Font.Normal; font.pixelSize: Theme.fs + 1 }
                    Label { anchors.verticalCenter: parent.verticalCenter; width: Theme.sp(120); text: row.modelData.sub; color: Theme.muted; font.pixelSize: Theme.fsSmall; horizontalAlignment: Text.AlignRight } }
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onPositionChanged: { list.currentIndex = row.index; c.navigated = true; }
                    onClicked: c.choose(row.modelData) }
            }
        }
        Label { visible: c.merged; x: Theme.sp(18); y: list.y + list.height + Theme.sp(6); width: parent.width - Theme.sp(36); color: Theme.muted; font.pixelSize: Theme.fsXs
            text: c.rawQuery === "" ? "Type to search. Anything that is not a clear match goes to the assistant." : "Enter " + c.mode.toLowerCase() + "   ·   Tab or Ctrl+Enter ask   ·   ? always asks   ·   Esc closes" }
        NotifBadge { id: badge; x: Theme.sp(16); y: list.y + list.height + Theme.sp(c.merged ? 32 : 8); width: parent.width - Theme.sp(32) }
    }

    // ================= answer view (same island)
    ColumnLayout {
        id: ans
        visible: c.answerView
        x: Theme.sp(16); y: Theme.sp(16); width: parent.width - Theme.sp(32); spacing: Theme.sp(10)
        RowLayout { Layout.fillWidth: true; spacing: Theme.sp(12)
            AiOrb { Layout.preferredWidth: Theme.sp(40); Layout.preferredHeight: Theme.sp(40); amp: AiService.busy ? 1 : 0.25 }
            Field { id: follow; Layout.fillWidth: true; big: true; placeholder: AiService.busy ? "Thinking" : "Ask a follow-up"
                onAccepted: t => { if (t.trim() !== "") { AiService.ask(t); text = ""; } } }
        }
        Label { visible: AiService.prompt !== ""; Layout.fillWidth: true; Layout.leftMargin: Theme.sp(4); text: AiService.prompt; color: Theme.muted; font.pixelSize: Theme.fsSmall; maximumLineCount: 2; wrapMode: Text.Wrap; elide: Text.ElideRight }
        AnswerBody { Layout.fillWidth: true; widgetsMaxH: Math.max(Theme.sp(180), c.maxH - Theme.sp(250)); textMaxH: Theme.sp(220) }
        // history of this session (memory only)
        Flow { id: hist; Layout.fillWidth: true; spacing: Theme.s1; visible: AiService.history.length > 0 && c.showHist
            Repeater { model: AiService.history.slice(-6)
                Rectangle { required property var modelData; required property int index
                    readonly property int hi: Math.max(0, AiService.history.length - 6) + index
                    height: Theme.sp(24); width: Math.min(Theme.sp(170), hl.implicitWidth + Theme.s3 * 2); radius: height / 2; color: hm.containsMouse ? Theme.chipHover : Theme.chip
                    Label { id: hl; anchors.centerIn: parent; width: parent.width - Theme.s3; text: modelData.prompt; font.pixelSize: Theme.fsSmall }
                    MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: AiService.restore(parent.hi) } } } }
        RowLayout { Layout.fillWidth: true; spacing: Theme.s2
            Label { Layout.fillWidth: true; visible: AiService.minuteLeft >= 0; color: Theme.muted; font.pixelSize: Theme.fsSmall
                text: AiService.minuteLeft + " left this minute, " + AiService.dayLeft + " today" + (AiService.model !== "" ? "  ·  " + AiService.model : "") }
            Item { Layout.fillWidth: true; visible: AiService.minuteLeft < 0 }
            Btn { visible: AiService.history.length > 0; Layout.preferredWidth: hb.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(26); active: c.showHist; onClicked: c.showHist = !c.showHist
                Label { id: hb; anchors.centerIn: parent; text: "History " + AiService.history.length; font.pixelSize: Theme.fsSmall; color: parent.active ? Theme.accentText : Theme.text; elide: Text.ElideNone } }
            Btn { Layout.preferredWidth: nb.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(26); onClicked: { AiService.newChat(); Island.spotView = "search"; }
                Label { id: nb; anchors.centerIn: parent; text: "New chat"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } }
            Btn { visible: AiService.busy; Layout.preferredWidth: cb.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(26); onClicked: AiService.cancel()
                Label { id: cb; anchors.centerIn: parent; text: "Cancel"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } }
            Btn { visible: !AiService.busy; Layout.preferredWidth: Theme.sp(34); Layout.preferredHeight: Theme.sp(26); onClicked: Island.spotView = "search"
                Glyph { anchors.centerIn: parent; text: ""; font.pixelSize: Theme.fsSmall } } }
    }
    property bool showHist: false
    function takePrefill() { if (merged && visible && Island.spotPrefill !== "") { field.text = Island.spotPrefill; Island.spotPrefill = ""; field.input.cursorPosition = field.text.length; navigated = false; } }
    Connections { target: Island; function onSpotPrefillChanged() { Qt.callLater(c.takePrefill); } }
    Connections { target: Island; function onSpotEnter() { if (c.visible) c.enter(); } }
    Binding { target: Island; property: "spotModeText"; value: c.mode; when: c.visible }
}
