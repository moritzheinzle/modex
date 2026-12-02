import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "../services"
import "../components"

// Spotlight: one plain line of text for apps, windows, settings, the calculator and the assistant. Nothing else at rest.
// Results are quiet rows; Enter opens a clear match, otherwise asks; Tab or Ctrl+Enter always ask; a leading ? always asks.
// After asking, the question stays as large text with the thread under it and the answer flows below; typing starts a new question
// in place (the old pair folds away). With Settings.spotlightMerge off this is the plain launcher and the assistant keeps its own island.
Item {
    id: c
    property string scrName: ""
    property real maxH: Theme.sp(760)
    readonly property bool merged: Settings.spotlightMerge
    readonly property bool answerView: merged && Island.spotView === "answer"
    readonly property bool hasPair: answerView && AiService.prompt !== ""
    readonly property bool typing: field.text !== ""
    readonly property int rowH: Theme.sp(40)
    readonly property int padX: Theme.sp(24)
    readonly property int padY: Theme.sp(20)
    readonly property real screenH: { for (const s of Quickshell.screens) if (s.name === scrName) return s.height; return maxH / 0.6; }
    readonly property real capH: Math.min(maxH, screenH * 0.6)
    readonly property int shownRows: Math.min(5, results.length)
    implicitWidth: Theme.sp(560 * Settings.islandScale)
    implicitHeight: Math.min(capH, col.implicitHeight + 2 * padY)
    // what the rim and the shared light should do (read by IslandWindow)
    property bool typingNow: false
    readonly property real rimAmtWant: AiService.busy ? 1 : (typingNow ? 0.8 : (hasPair ? 0.42 : 0.55))
    readonly property real rimSpeedWant: AiService.busy ? 1.6 : (typingNow ? 0.5 : 0)
    Timer { id: typingCalm; interval: 1400; onTriggered: c.typingNow = false }
    property real appear: 0
    opacity: appear
    SequentialAnimation { id: appearAnim
        PauseAnimation { duration: Theme.motion ? 80 : 0 }
        NumberAnimation { target: c; property: "appear"; to: 1; duration: Theme.motion ? 180 : 0; easing.type: Easing.OutCubic } }
    Component.onCompleted: appearAnim.start()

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
        const a = [{ name: "Open settings", sub: "Settings", icon: "settings", run: () => Ui.pin("settings", c.scrName, 0) },
                   { name: "Next theme", sub: "Settings", icon: "palette", run: () => Settings.cycleTheme() },
                   { name: "Next bar style", sub: "Settings", icon: "palette", run: () => Settings.cycleBarStyle() },
                   { name: "Toggle quiet notifications", sub: "Settings", icon: "bell-off", run: () => { Notifs.dnd = !Notifs.dnd; } },
                   { name: "Start or pause focus timer", sub: "Focus", icon: "clock", run: () => Focus.toggle() }];
        for (const s of Settings.styles) a.push({ name: "Bar style: " + s, sub: "Settings", icon: "palette", run: () => Settings.setBarStyle(s) });
        for (const t of Settings.themeIds) a.push({ name: "Theme: " + t, sub: "Settings", icon: "palette", run: () => Settings.setTheme(t) });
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
    property int cur: 0
    readonly property var results: {
        if (!c.visible) return [];
        const q = query.toLowerCase();
        if (q === "" && !prefixAsk) return [];
        const out = [];
        const cv = q !== "" && !prefixAsk ? calc(query) : null;
        if (cv !== null) out.push({ kind: "calc", name: "= " + cv, sub: "Enter copies the result", value: cv, glyph: "calculator", s: 1000 });
        const add = (list, kind) => { for (const e of list) { const s = q === "" ? 1 : score(e.name, q); if (s >= 0) out.push(Object.assign({}, e, { kind: kind, s: s })); } };
        if (!prefixAsk) {
            add(DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({ name: e.name, sub: e.genericName || e.comment || "App", entry: e, icon: e.icon })), "app");
            add(Niri.windows.map(w => ({ name: w.title || w.app_id || "Window", sub: "Window", win: w, iconPath: Niri.iconFor(w.app_id), glyph: "app" })), "win");
            add(c.actions().map(a => Object.assign(a, { glyph: a.icon, icon: "" })), "act");
        }
        const rest = out.filter(o => o.kind !== "calc").sort((a, b) => b.s - a.s);
        const first = out.filter(o => o.kind === "calc").concat(rest);
        const clear = merged && !prefixAsk && first.length > 0 && (first[0].kind === "calc" || (first[0].s >= 80 && q.split(/\s+/).length <= 3));
        // the Ask row only when nothing matches clearly (always in the plain launcher, where it opens the assistant)
        if (q !== "" && !clear) return first.slice(0, 4).concat([{ kind: "ai", name: "Ask \u201c" + query + "\u201d", sub: merged ? "Tab" : "Assistant", glyph: "sparkle", s: 0 }]);
        return first.slice(0, 5);
    }
    // the first non-ask result is a clear match when it starts with what was typed (or equals it) and the query is short
    readonly property var best: { const r = results.find(x => x.kind !== "ai"); return r || null; }
    readonly property bool clearMatch: merged && !prefixAsk && best !== null && query !== "" && (best.kind === "calc" || (best.s >= 80 && query.split(/\s+/).length <= 3))
    readonly property int sel: results.length === 0 ? -1 : (navigated ? Math.min(cur, results.length - 1) : (merged && !clearMatch && query !== "" ? results.length - 1 : 0))
    // what Enter will do: Search | Open | Calculate | Ask (for the test hooks)
    readonly property string mode: !merged ? "Search" : (query === "" && !prefixAsk ? "Search" : (prefixAsk ? "Ask" : (clearMatch ? (best.kind === "calc" ? "Calculate" : (best.kind === "act" ? "Run" : "Open")) : "Ask")))
    function ask(text) {
        const t = (text || "").trim();
        if (t === "" || (merged && AiService.busy)) return;
        if (merged) { Island.spotView = "answer"; AiService.ask(t); field.text = ""; navigated = false; }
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
        if (!merged || navigated) { choose(results[sel]); return; }
        if (rawQuery === "") return;
        if (clearMatch) choose(best); else ask(query);
    }
    onVisibleChanged: if (visible) { appear = 0; appearAnim.restart(); field.text = ""; cur = 0; navigated = false; showActs = false;
        if (merged && Island.spotPrefill !== "") { field.text = Island.spotPrefill; Island.spotPrefill = ""; field.input.cursorPosition = field.text.length; }
        AiService.refreshQuota(); field.focusEntry(); }
    property bool showActs: false
    function takePrefill() { if (merged && visible && Island.spotPrefill !== "") { field.text = Island.spotPrefill; Island.spotPrefill = ""; field.input.cursorPosition = field.text.length; navigated = false; } }

    // pair folds away while a new question is typed
    readonly property real pairTarget: hasPair && !typing ? 1 : 0
    property real pairAmt: pairTarget
    Behavior on pairAmt { enabled: Theme.motion; NumberAnimation { duration: 240; easing.type: Easing.InOutCubic } }
    readonly property real qH: pairAmt > 0.5 ? Math.max(Theme.sp(32), qtxt.implicitHeight) : Theme.sp(32)
    readonly property bool threadOn: hasPair || typing
    readonly property int threadH: Theme.sp(24)
    readonly property real fixedH: Theme.sp(32) + (threadOn ? threadH : 0) + (prevLine.visible ? prevLine.height : 0) + results.length * 0 + (shownRows > 0 ? shownRows * rowH + Theme.sp(8) : 0) + (badge.visible ? badge.height + Theme.sp(8) : 0) + Theme.sp(16)

    Column {
        id: col
        x: c.padX; y: c.padY; width: parent.width - 2 * c.padX
        spacing: 0
        // the question that was typed before, folded to a small muted line while a new one is typed (Up brings it back)
        Text { id: prevLine; visible: c.hasPair && c.typing; width: parent.width; height: visible ? Theme.sp(22) : 0; text: AiService.prompt
            color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); elide: Text.ElideRight; textFormat: Text.PlainText; verticalAlignment: Text.AlignVCenter
            opacity: 1 - c.pairAmt; renderType: Text.NativeRendering }
        // the question: the live line of text, or (after asking) the large question
        Item { id: qbox; width: parent.width; height: c.qH
            Behavior on height { enabled: Theme.motion; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Field { id: field; opacity: 1 - c.pairAmt; width: parent.width - (shotBtn.visible ? shotBtn.width + Theme.sp(10) : 0); plain: true; big: true; grabTab: c.merged; placeholder: c.hasPair ? "" : "Ask or search"
                caretHidden: c.pairAmt > 0.5
                onTextChanged: { c.navigated = false; c.cur = 0; if (text !== "") { c.typingNow = true; typingCalm.restart(); th.pluck(field.caretX); } }
                onAccepted: t => c.enter()
                onCtrlAccepted: t => { if (c.merged) c.ask(c.query); else c.enter(); }
                onTabbed: { if (c.rawQuery !== "") c.ask(c.query); else if (c.hasPair) c.showActs = !c.showActs; }
                Keys.onDownPressed: { if (c.results.length > 0) { c.cur = Math.min(c.results.length - 1, (c.navigated ? c.cur : c.sel) + 1); c.navigated = true; } }
                Keys.onUpPressed: {
                    if (c.results.length > 0) { c.cur = Math.max(0, (c.navigated ? c.cur : c.sel) - 1); c.navigated = true; }
                    else if (c.hasPair && c.typing) field.text = "";
                    else if (c.merged && !AiService.busy && AiService.history.length > 0 && field.text === "") AiService.restore(AiService.history.length - 1);
                }
                Keys.onTabPressed: if (!c.merged) { c.cur = Math.min(c.results.length - 1, (c.navigated ? c.cur : c.sel) + 1); c.navigated = true; }
            }
            Text { id: qtxt; visible: c.pairAmt > 0.01; opacity: c.pairAmt; width: parent.width - (shotBtn.visible ? shotBtn.width + Theme.sp(10) : 0); text: AiService.prompt
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(20); font.weight: Font.Medium; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                textFormat: Text.PlainText; renderType: Text.NativeRendering }
            MouseArea { anchors.fill: parent; enabled: c.pairAmt > 0.5; cursorShape: Qt.IBeamCursor; onPressed: m => { field.focusEntry(); m.accepted = false; } }
            Shortcut { sequences: ["Ctrl+Shift+A"]; enabled: c.visible && c.merged; onActivated: { AiService.setAgentMode(true); Island.userState = "ai"; } }
            Btn { id: spotAgentBtn; visible: c.merged && !c.typing; anchors.right: shotBtn.visible ? shotBtn.left : parent.right; anchors.rightMargin: shotBtn.visible ? Theme.sp(6) : 0; y: Theme.sp(3)
                width: spotAgLbl.implicitWidth + Theme.sp(18); height: Theme.sp(26); radius: height / 2
                onClicked: { AiService.setAgentMode(true); Island.userState = "ai"; }
                Text { id: spotAgLbl; anchors.centerIn: parent; text: "Agent"; color: Theme.accent; font.family: Theme.font; font.pixelSize: Theme.sp(11); font.weight: Font.DemiBold; textFormat: Text.PlainText } }
            ScreenButton { id: shotBtn; visible: c.merged && !c.typing && !AiService.busy; anchors.right: parent.right; y: Theme.sp(2) }
        }
        // the thread: the hairline under the question, plucked by typing, braided while thinking
        Item { id: threadRow; width: parent.width; height: c.threadOn ? c.threadH : 0; visible: c.threadOn; clip: false
            AiThread { id: th; x: 0; y: (c.threadH - height) / 2; amp: Theme.sp(8); maxLen: Theme.sp(120); lenMax: Theme.sp(120); pluckOn: true
                state: AiService.attention ? "confirm" : (AiService.busy ? "thinking" : (AiService.error !== "" ? "error" : "ready"))
                stream: Math.min(1, AiService.response.length / 220) }
            Text { x: Theme.sp(134); anchors.verticalCenter: parent.verticalCenter; visible: AiService.busy && AiService.status !== "" && c.pairAmt > 0.5
                text: AiService.status; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(11); textFormat: Text.PlainText; elide: Text.ElideRight; width: parent.width - x }
        }
        // results: plain rows, one quiet sliding selection
        Item { id: resBox; width: parent.width; height: c.shownRows > 0 ? c.shownRows * c.rowH + Theme.sp(8) : 0; visible: c.shownRows > 0
            Rectangle { id: selBar; x: -Theme.sp(8); width: parent.width + Theme.sp(16); height: c.rowH; radius: Theme.sp(10); color: Theme.alpha(Theme.text, 0.06)
                y: Theme.sp(8) + Math.max(0, c.sel) * c.rowH
                Behavior on y { enabled: Theme.motion && resBox.visible; SpringAnimation { spring: 5; damping: 0.34; epsilon: 0.4 } } }
            Column { y: Theme.sp(8); width: parent.width
                Repeater { model: c.results
                    Item { id: row; required property var modelData; required property int index; width: parent.width; height: c.rowH
                        readonly property bool cu: row.index === c.sel
                        Item { id: ib; width: Theme.sp(24); height: parent.height
                            Image { id: ic; anchors.centerIn: parent; width: Theme.sp(20); height: width; sourceSize.width: 40; sourceSize.height: 40; fillMode: Image.PreserveAspectFit; asynchronous: true
                                source: row.modelData.iconPath ? row.modelData.iconPath : (row.modelData.icon ? Quickshell.iconPath(row.modelData.icon, true) : ""); visible: status === Image.Ready }
                            Icon { anchors.centerIn: parent; visible: ic.status !== Image.Ready; name: row.modelData.glyph || ""; color: row.modelData.kind === "ai" ? Theme.accent : Theme.muted; size: Theme.sp(20); check: "box" } }
                        Text { x: ib.width + Theme.sp(12); anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - (row.cu ? subT.implicitWidth + Theme.sp(16) : 0)
                            text: row.modelData.name; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(15); elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering }
                        Text { id: subT; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, parent.width * 0.4); opacity: row.cu ? 1 : 0
                            text: row.modelData.sub; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); elide: Text.ElideRight; textFormat: Text.PlainText
                            Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 140 } } }
                        MouseArea { anchors.fill: parent; anchors.margins: -Theme.sp(4); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onPositionChanged: { c.cur = row.index; c.navigated = true; }
                            onClicked: c.choose(row.modelData) } } } }
        }
        // the answer (widgets, text, confirmation, error) with soft edges; folds away while a new question is typed
        Item { id: ansBox; width: parent.width; visible: c.pairAmt > 0.01 && body.hasBody || (c.pairAmt > 0.01 && AiService.busy)
            height: visible ? (body.implicitHeight + Theme.sp(12)) * c.pairAmt : 0; opacity: c.pairAmt; clip: true
            AnswerBody { id: body; y: Theme.sp(12); width: parent.width; showActs: c.showActs
                maxH: Math.max(Theme.sp(120), c.capH - 2 * c.padY - Theme.sp(32) - c.threadH - Theme.sp(24))
                onNewChat: { AiService.newChat(); Island.spotView = "search"; field.text = ""; field.focusEntry(); } }
        }
        NotifBadge { id: badge; width: parent.width; anchors.leftMargin: 0 }
    }
    Connections { target: Island; function onSpotPrefillChanged() { Qt.callLater(c.takePrefill); } }
    Connections { target: Island; function onSpotEnter() { if (c.visible) c.enter(); } }
    Binding { target: Island; property: "spotModeText"; value: c.mode; when: c.visible }
}
