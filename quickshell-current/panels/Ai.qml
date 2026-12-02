pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../core"
import "../services"
import "../ui"

// Mod+Space: elevated rounded prompt bar at the bottom centre; elevated results or answer card rises above it.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0
    property string view: "search"
    property string note: ""
    property bool _autoFocused: false
    readonly property string raw: fld.text.trim()
    readonly property bool prefixAsk: raw.charAt(0) === "?"
    readonly property string query: prefixAsk ? raw.substring(1).trim() : raw
    property int cur: 0
    property bool navigated: false
    readonly property int rowH: 36
    readonly property bool asking: AiInput.recording || AiInput.attach !== null || AiInput.notice !== ""
    Shortcut { sequences: ["Ctrl+Shift+A"]; enabled: p.visible; onActivated: { AiService.toggleAgentMode(); if (AiService.agentMode) p.view = "answer"; } }

    component Card: Item {}

    function calc(src) {
        const s = src.replace(/×/g, "*").replace(/÷/g, "/");
        if (!/^[0-9+\-*\/%^().\s]+$/.test(s) || !/[0-9]/.test(s) || !/[+\-*\/%^(]/.test(s.trim().replace(/^-/, ""))) return null;
        let i = 0;
        const ws = () => { while (s[i] === " ") i++; };
        function num() { ws(); const m = /^(\d+\.?\d*|\.\d+)/.exec(s.substring(i)); if (!m) return NaN; i += m[0].length; return parseFloat(m[0]); }
        function prim() { ws(); if (s[i] === "(") { i++; const v = expr(); ws(); if (s[i] !== ")") return NaN; i++; return v; } return num(); }
        function unary() { ws(); if (s[i] === "-") { i++; return -unary(); } if (s[i] === "+") { i++; return unary(); } return prim(); }
        function pow() { const b = unary(); ws(); if (s[i] === "^") { i++; return Math.pow(b, pow()); } return b; }
        function term() { let v = pow(); for (;;) { ws(); const o = s[i]; if (o === "*") { i++; v *= pow(); } else if (o === "/") { i++; v /= pow(); } else if (o === "%") { i++; v %= pow(); } else return v; } }
        function expr() { let v = term(); for (;;) { ws(); const o = s[i]; if (o === "+") { i++; v += term(); } else if (o === "-") { i++; v -= term(); } else return v; } }
        const r = expr(); ws();
        if (i !== s.length || !isFinite(r)) return null;
        return String(+r.toPrecision(12));
    }
    function score(name, q) {
        const n = (name || "").toLowerCase();
        if (n === q) return 100;
        if (n.startsWith(q)) return 80;
        const i = n.indexOf(q);
        if (i >= 0) return i === 0 || n[i - 1] === " " ? 60 : 40;
        return -1;
    }
    readonly property var results: {
        if (view !== "search") return [];
        const q = query.toLowerCase(), out = [];
        const cv = q !== "" && !prefixAsk ? calc(query) : null;
        if (cv !== null) out.push({ kind: "calc", name: "= " + cv, sub: "Enter copies it", value: cv, icon: "grid", iconPath: "", s: 1000 });
        if (!prefixAsk) {
            for (const c of Cfg.match(query)) out.push({ kind: "cfg", name: c.words, sub: c.hint, icon: "settings", iconPath: "", s: 90 });
            const apps = (DesktopEntries.applications && DesktopEntries.applications.values) ? DesktopEntries.applications.values : [];
            const wins = Array.isArray(Niri.windows) ? Niri.windows : [];
            for (const e of apps) {
                if (!e || e.noDisplay) continue;
                const name = e.name || e.id || "";
                const s = q === "" ? (Cfg.pinned.indexOf(e.id) >= 0 ? 5 : 1) : score(name, q);
                if (s >= 0) {
                    out.push({
                        kind: "app", name: name, sub: e.genericName || "App",
                        entry: e, icon: "grid",
                        iconPath: e.icon ? Quickshell.iconPath(e.icon, true) : "", s: s
                    });
                }
            }
            if (q !== "") {
                for (const w of wins) {
                    if (!w) continue;
                    const name = w.title || w.app_id || "Window";
                    const s = score(name, q);
                    if (s >= 0) {
                        out.push({
                            kind: "win", name: name, sub: "Window",
                            win: w, icon: "file", iconPath: Niri.iconFor(w.app_id), s: s
                        });
                    }
                }
                if ("settings".indexOf(q) === 0) out.push({ kind: "open-settings", name: "Open settings", sub: "Settings", icon: "settings", iconPath: "", s: 85 });
            }
        }
        const sorted = out.filter(o => o.kind !== "calc").sort((a, b) => b.s - a.s).slice(0, q === "" ? 5 : 40);
        const res = out.filter(o => o.kind === "calc").concat(sorted).slice(0, 6);
        if (q !== "") res.push({ kind: "ai", name: "Ask: " + query, sub: "Tab", icon: "send", iconPath: "", s: 0 });
        return res;
    }
    readonly property var best: { const r = results.find(x => x.kind !== "ai"); return r || null; }
    readonly property bool clearMatch: !prefixAsk && best !== null && query !== "" && (best.kind === "calc" || (best.s >= 80 && query.split(/\s+/).length <= 3))

    function ask(t) {
        t = (t || "").trim();
        if (t.charAt(0) === "?") t = t.substring(1).trim();
        if (t === "") return;
        view = "answer";
        note = "";
        AiService.ask(t);
        fld.text = "";
    }
    function choose(r) {
        if (!r) return;
        if (r.kind === "ai") { ask(query); return; }
        if (r.kind === "cfg") {
            const o = Cfg.run(query);
            p.note = o.text;
            if (!o.ok) { fld.text = r.name + " "; return; }
            fld.text = "";
            return;
        }
        if (r.kind === "open-settings") { Cur.toggleUser("settings", ""); return; }
        fld.releaseEntry();
        Cur.dismiss();
        if (r.kind === "app" && r.entry) r.entry.execute();
        else if (r.kind === "win" && r.win) Niri.focusWindow(r.win.id);
        else if (r.kind === "calc") Pocket.copyText(r.value);
    }
    function enter() {
        if (AiInput.recording) { AiInput.stopVoice(); return; }
        if (AiInput.attach !== null) {
            if (AiService.busy) return;
            const had = AiInput.attach.kind === "image" || fld.text.trim() !== "";
            AiInput.ask(fld.text); if (had) fld.text = "";
            return;
        }
        AiInput.notice = "";
        if (view === "answer") { ask(fld.text); return; }
        if (navigated || raw === "") { choose(results[cur]); return; }
        const o = Cfg.run(raw);
        if (o.ok) { p.note = o.text; fld.text = ""; return; }
        if (clearMatch) choose(best); else ask(query);
    }
    function wantH() {
        const maxD = p.slot ? p.slot.depthMax : 560;
        const insetPad = 40;
        // the wave pushes the liquid edge out a little while it records
        if (asking) return Math.min(maxD, insetPad + 8 + askCol.tall + 24 + 10 + 46 + 8 + (AiInput.recording ? Math.round(AiInput.level * 22) : 0));
        if (view === "answer") {
            const bodyH = Math.min(maxD - 130, ans.implicitHeight);
            return Math.min(maxD, insetPad + 8 + bodyH + 24 + 10 + 46 + 8);
        }
        const n = results.length;
        const listH = n > 0 ? (n * rowH + Math.max(0, n - 1) * 2 + 24) : 0;
        const noteH = note !== "" ? 26 : 0;
        if (listH === 0 && noteH === 0) return 74;
        return Math.min(maxD, insetPad + 8 + listH + noteH + 10 + 46 + 8);
    }
    function ensureFocus() {
        if (p.field && p.slot && p.slot.want && !p._autoFocused) {
            p._autoFocused = true;
            fld.focusEntry();
        }
    }
    Binding { target: p.slot; property: "depthWant"; value: p.wantH(); when: !!p.slot && p.slot.want }
    onResultsChanged: { cur = 0; navigated = false; }
    onFieldChanged: ensureFocus()
    onSlotChanged: ensureFocus()
    Connections {
        target: p.slot
        function onWantChanged() {
            if (!p.slot) return;
            if (p.slot.want) p.ensureFocus();
            else { p._autoFocused = false; fld.releaseEntry(); }
        }
        function onOChanged() {
            if (p.slot && p.slot.want && p.slot.o > 0.56 && !fld.input.activeFocus && !p._autoFocused) p.ensureFocus();
        }
    }
    Component.onCompleted: {
        AiService.refreshQuota();
        if (AiService.pendingPrompt !== "") {
            const t = AiService.pendingPrompt, sub = AiService.pendingSubmit;
            AiService.pendingPrompt = ""; AiService.pendingSubmit = false;
            if (sub) { view = "answer"; Qt.callLater(() => p.ask(t)); }
            else fld.text = t;
        } else {
            view = (AiService.busy || AiService.response !== "" || AiService.widgets.length > 0 || AiService.attention || AiService.error !== "") ? "answer" : "search";
        }
        ensureFocus();
    }
    Component.onDestruction: fld.releaseEntry()
    Connections { target: AiService; function onBusyChanged() { if (AiService.busy) p.view = "answer"; } }

    // ---- bottom up: elevated prompt bar on the line, results/answer card rising above it
    Item {
        id: fld
        property var field: p.field
        property int idx: p.idx
        property bool grabOnShow: true
        property alias text: input.text
        property alias input: input

        x: 12
        width: Math.max(80, parent.width - 24)
        y: parent.height - height - 8
        height: 46

        function focusEntry() { if (field) field.grab(idx); input.forceActiveFocus(); }
        function releaseEntry() { input.focus = false; if (fld.field && fld.field.kbdSlot === fld.idx) fld.field.release(); }

        onVisibleChanged: if (!visible) releaseEntry()
        Component.onDestruction: releaseEntry()

        Connections {
            target: fld.field
            function onKbdSlotChanged() {
                if (!fld.field) return;
                if (fld.grabOnShow && fld.field.kbdSlot === fld.idx) Qt.callLater(() => fld.input.forceActiveFocus());
                else if (fld.field.kbdSlot !== fld.idx && fld.input.activeFocus) fld.input.focus = false;
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: 14
            color: Pal.chip
            
            
        }

        Rectangle {
            x: 8
            y: 8
            width: 30
            height: 30
            radius: 9
            color: (p.prefixAsk || p.view === "answer" || input.activeFocus) ? Pal.chipHover : Pal.chip
            Icon {
                anchors.centerIn: parent
                size: 15
                name: (p.prefixAsk || p.view === "answer") ? "send" : "search"
                color: (p.prefixAsk || p.view === "answer" || input.activeFocus) ? Pal.accent : Pal.muted
            }
        }

        TextInput {
            id: input
            x: 46
            width: Math.max(20, parent.width - x - (actionPill.visible ? actionPill.width + 18 : 14) - (shotPill.visible ? shotPill.width + 8 : 0))
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            color: Pal.text
            selectionColor: Pal.accent
            selectedTextColor: Pal.accentText
            font.family: "Inter"
            font.pixelSize: 16
            clip: true
            selectByMouse: true
            Keys.onEscapePressed: e => { fld.releaseEntry(); e.accepted = true; Cur.dismiss(); }
            readOnly: AiInput.recording
            Keys.onTabPressed: e => { if (!p.asking) p.ask(p.view === "answer" ? fld.text : p.query); e.accepted = true; }
            Keys.onDownPressed: e => { if (p.view === "search" && p.results.length > 0) { p.cur = Math.min(p.results.length - 1, p.cur + 1); p.navigated = true; e.accepted = true; } }
            Keys.onUpPressed: e => { if (p.view === "search" && p.results.length > 0) { p.cur = Math.max(0, p.cur - 1); p.navigated = true; e.accepted = true; } }
            Keys.onPressed: e => { if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && (e.modifiers & Qt.ControlModifier)) { if (p.asking) p.enter(); else p.ask(p.view === "answer" ? fld.text : p.query); e.accepted = true; } }
            onAccepted: p.enter()
            onTextChanged: if (text !== "") p.note = ""
            onActiveFocusChanged: if (!activeFocus && fld.field && fld.field.kbdSlot === fld.idx && !fld.grabOnShow) fld.field.release()

            Text {
                visible: input.text === "" && !input.preeditText
                x: 0
                width: parent.width
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: AiInput.recording ? "Listening" : AiInput.attach !== null ? (AiInput.attach.kind === "image" ? "Ask about the picture" : "Ask about the selection")
                    : p.view === "answer" ? "Ask a follow-up" : "Search, or ask anything  (? to ask)"
                color: Pal.muted
                font: input.font
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }
        }

        MouseArea {
            x: 0
            y: 0
            width: shotPill.visible ? shotPill.x : actionPill.visible ? actionPill.x : parent.width
            height: parent.height
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.IBeamCursor
            onPressed: m => { fld.focusEntry(); m.accepted = false; }
        }

        // toggle Agent UI vs Compact UI
        Rectangle {
            id: agentPill
            visible: !p.asking && fld.text === ""
            x: (shotPill.visible ? shotPill.x : (actionPill.visible ? actionPill.x : parent.width - 8)) - width - 6
            anchors.verticalCenter: parent.verticalCenter
            width: agPillTxt.width + 18; height: 26; radius: 9
            color: AiService.agentMode ? Pal.accent : (agMa.containsMouse ? Pal.chipHover : Pal.chip)
            CText { id: agPillTxt; anchors.centerIn: parent; boxH: 18; px: 12; bold: true; text: AiService.agentMode ? "Compact" : "Agent"; color: AiService.agentMode ? Pal.accentText : Pal.accent }
            MouseArea { id: agMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { AiService.toggleAgentMode(); if (AiService.agentMode) p.view = "answer"; } }
        }

        // pick a region of the screen to ask about
        Rectangle {
            id: shotPill
            visible: !p.asking && !AiService.busy && fld.text === ""
            x: parent.width - width - (actionPill.visible ? actionPill.width + 14 : 8)
            anchors.verticalCenter: parent.verticalCenter
            width: shotRow.width + 18; height: 26; radius: 9
            color: shotMa.containsMouse ? Pal.chipHover : Pal.chip
            
            Row { id: shotRow; anchors.centerIn: parent; height: 18; spacing: 6
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "image"; size: 13; color: Pal.muted }
                CText { boxH: 18; px: 12; text: "Screen"; color: Pal.muted } }
            MouseArea { id: shotMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: AiInput.pickScreen() }
        }

        Item {
            id: actionPill
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            visible: !p.asking && (p.view === "search" || AiService.busy || p.query !== "")
            width: pillTxt.width + 18
            height: 26

            readonly property bool stopMode: p.view === "answer" && AiService.busy
            readonly property bool canAsk: (p.view === "search" && p.query !== "") || (p.view === "answer" && !AiService.busy && fld.text.trim() !== "")

            Rectangle {
                anchors.fill: parent
                radius: 9
                color: actionPill.stopMode ? Pal.chipHover : (pillMa.containsMouse && actionPill.canAsk ? Pal.accent : Pal.chip)
                
                
                Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
            }

            CText {
                id: pillTxt
                anchors.centerIn: parent
                boxH: 18
                px: 12
                bold: actionPill.stopMode || actionPill.canAsk
                text: actionPill.stopMode ? "Stop" : (actionPill.canAsk ? "Tab · Ask" : "? Ask")
                color: actionPill.stopMode ? Pal.bad : (pillMa.containsMouse && actionPill.canAsk ? Pal.accentText : (actionPill.canAsk ? Pal.accent : Pal.muted))
            }

            MouseArea {
                id: pillMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: (actionPill.stopMode || actionPill.canAsk) ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    if (actionPill.stopMode) AiService.cancel();
                    else if (actionPill.canAsk) p.ask(p.view === "answer" ? fld.text : p.query);
                    else { fld.text = "? "; fld.focusEntry(); }
                }
            }
        }
    }

    CText {
        x: 24
        y: fld.y - 24
        visible: p.note !== "" && p.view === "search"
        text: p.note
        px: 12
        bold: true
        color: Pal.accent
        maxW: Math.max(40, parent.width - 48)
    }

    // Elevated search results card
    Card {
        id: resCard
        visible: !p.asking && p.view === "search" && p.results.length > 0
        x: 12
        width: Math.max(80, parent.width - 24)
        y: fld.y - 10 - height - (p.note !== "" ? 26 : 0)
        height: resCol.implicitHeight + 24

        Column {
            id: resCol
            x: 12
            y: 12
            width: Math.max(40, parent.width - 24)
            spacing: 2

            Repeater {
                model: p.results
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    width: resCol.width
                    height: p.rowH
                    readonly property bool act: row.index === p.cur

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: row.act ? Pal.chipHover : Pal.chip
                        
                        
                        opacity: row.act ? 1 : (rm.containsMouse ? 0.9 : 0)
                        Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 120 } }
                    }

                    Rectangle {
                        visible: row.act
                        x: 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 18
                        radius: 1.5
                        color: Pal.accent
                    }

                    Rectangle {
                        x: 12
                        y: Math.round((parent.height - 22) / 2)
                        width: 22
                        height: 22
                        radius: 6
                        color: "transparent"
                        Image {
                            id: appIc
                            anchors.fill: parent
                            anchors.margins: 2
                            source: row.modelData.iconPath || ""
                            sourceSize.width: 40
                            sourceSize.height: 40
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            visible: status === Image.Ready
                        }
                        Icon {
                            anchors.centerIn: parent
                            size: 14
                            name: row.modelData.icon || "grid"
                            color: (row.modelData.kind === "ai" || row.modelData.kind === "calc") ? Pal.accent : Pal.muted
                            visible: appIc.status !== Image.Ready
                        }
                    }

                    CText {
                        x: 42
                        y: Math.round((parent.height - boxH) / 2)
                        boxH: 20
                        text: row.modelData.name
                        maxW: Math.max(40, row.width - x - 12 - (subT.visible ? subT.width + 12 : 0))
                        bold: row.act
                    }

                    CText {
                        id: subT
                        visible: (row.modelData.sub || "") !== ""
                        x: row.width - width - 10
                        y: Math.round((parent.height - boxH) / 2)
                        text: row.modelData.sub || ""
                        px: 12
                        color: row.modelData.kind === "ai" ? Pal.accent : Pal.muted
                        maxW: Math.max(40, row.width * 0.42)
                    }

                    MouseArea {
                        id: rm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: p.cur = row.index
                        onClicked: p.choose(row.modelData)
                    }
                }
            }
        }
    }

    // recording, selected text or picked region
    Card {
        visible: p.asking
        x: 12
        width: Math.max(80, parent.width - 24)
        y: fld.y - 10 - height
        height: askCol.tall + 24
        AskCard { id: askCol; x: 14; y: 12; width: Math.max(40, parent.width - 28) }
    }

    // Elevated answer / Agent card
    Card {
        id: ansCard
        visible: !p.asking && (p.view === "answer" || AiService.agentMode)
        x: 12
        width: Math.max(80, parent.width - 24)
        y: fld.y - 10 - height
        height: ansCol.implicitHeight + 24

        Column {
            id: ansCol
            x: 12; y: 12
            width: Math.max(40, parent.width - 24)
            spacing: 10

            // Agent mode header & quick-action chips
            Column {
                visible: AiService.agentMode
                width: parent.width; spacing: 8
                Row {
                    spacing: 8
                    Rectangle { width: 7; height: 7; radius: 4; anchors.verticalCenter: parent.verticalCenter; color: AiService.busy ? Pal.accent : Pal.ok }
                    CText { text: "Agent" + (AiService.tier !== "" ? "  ·  " + (AiService.tier === "Balanced" ? "Deep" : AiService.tier) : ""); px: 13; bold: true; color: Pal.text }
                    CText { visible: AiService.history.length > 0; text: (AiService.history.length + (AiService.prompt !== "" ? 1 : 0)) + " turns"; px: 12; color: Pal.muted }
                }
                Flow {
                    width: parent.width; spacing: 6
                    Repeater {
                        model: [
                            { label: "Briefing", prompt: "Give me a concise briefing from my weather, transit, calendar, news, and arch_pulse feeds" },
                            { label: "Weather", prompt: "weather" },
                            { label: "Transit", prompt: "check my transit departures feed" },
                            { label: "Spotify", prompt: "spotify status" },
                            { label: "News", prompt: "summarize my news feed" },
                            { label: "Updates", prompt: "check my arch_pulse feed" }
                        ]
                        Rectangle {
                            required property var modelData
                            width: cChip.width + 16; height: 24; radius: 12
                            color: cMa.containsMouse ? Pal.chipHover : Pal.chip
                            CText { id: cChip; anchors.centerIn: parent; px: 11; text: parent.modelData.label; color: Pal.text }
                            MouseArea { id: cMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: p.ask(parent.modelData.prompt) }
                        }
                    }
                }
                CText { visible: Feeds.glanceLine !== ""; text: Feeds.glanceLine; px: 11; color: Pal.muted; maxW: parent.width }
                Repeater {
                    model: AiService.history.slice(-4)
                    Column {
                        required property var modelData
                        width: ansCol.width; spacing: 3
                        CText { text: "› " + String(modelData.prompt || ""); px: 12; bold: true; color: Pal.accent; maxW: parent.width }
                        CText { visible: text !== ""; text: String(modelData.response || modelData.error || ""); px: 12; color: Pal.muted; maxW: parent.width }
                    }
                }
            }

            Answer {
                id: ans
                width: parent.width
                maxH: Math.max(80, (p.slot ? p.slot.depthMax : 560) - (AiService.agentMode ? 220 : 130))
                field: p.field
                onNewChat: { AiService.newChat(); if (!AiService.agentMode) p.view = "search"; p.note = ""; fld.text = ""; fld.focusEntry(); }
            }
        }
    }
}
