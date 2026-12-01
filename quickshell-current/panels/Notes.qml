pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "../core"
import "../services"
import "../ui"

// To-do & remembered notes panel backed by $MODEX_STATE_DIR/ai-todos.json and ai-notes.json.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0

    property var todos: []
    property var notes: []
    property bool _writing: false
    property bool _dirty: false
    property string _pendingJson: ""

    readonly property bool hasDone: todos.some(t => !!t.done)
    readonly property int openCount: todos.filter(t => !t.done).length

    function parseTodos(raw) {
        try {
            const d = JSON.parse(raw);
            const arr = (d && Array.isArray(d.items)) ? d.items : [];
            const out = [];
            for (const x of arr) {
                if (!x || typeof x !== "object" || typeof x.text !== "string") continue;
                const txt = x.text.trim();
                if (txt === "") continue;
                const item = { text: txt, done: x.done === true };
                if (typeof x.ts === "number" && isFinite(x.ts)) item.ts = x.ts;
                out.push(item);
            }
            if (JSON.stringify({ items: out }) === JSON.stringify({ items: p.todos })) return;
            p.todos = out;
        } catch (e) {}
    }

    function parseNotes(raw) {
        try {
            const d = JSON.parse(raw);
            const arr = (d && Array.isArray(d.facts)) ? d.facts
                : ((d && Array.isArray(d.items)) ? d.items
                : ((d && Array.isArray(d.notes)) ? d.notes : []));
            const out = [];
            for (const x of arr) {
                if (typeof x === "string") {
                    const s = x.trim();
                    if (s !== "") out.push({ id: "", text: s });
                } else if (x && typeof x === "object" && typeof x.text === "string") {
                    const s = x.text.trim();
                    if (s !== "") out.push({ id: String(x.id || ""), text: s });
                }
            }
            p.notes = out;
        } catch (e) {}
    }

    function saveTodos() {
        _pendingJson = JSON.stringify({ items: p.todos });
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
            "sh", Cfg.stateDir + "/ai-todos.json"
        ];
        writer.stdinEnabled = true;
        writer.running = true;
    }

    function addTodo(rawText) {
        const t = String(rawText || "").trim().slice(0, 200);
        if (t === "" || p.todos.length >= 100) return;
        const next = p.todos.slice();
        next.push({ text: t, done: false, ts: Math.floor(Date.now() / 1000) });
        p.todos = next;
        addFld.text = "";
        saveTodos();
    }

    function toggleTodo(i) {
        if (i < 0 || i >= p.todos.length) return;
        p.todos = p.todos.map((item, idx_) => {
            if (idx_ !== i) return item;
            const copy = Object.assign({}, item);
            copy.done = !item.done;
            return copy;
        });
        saveTodos();
    }

    function removeTodo(i) {
        if (i < 0 || i >= p.todos.length) return;
        p.todos = p.todos.filter((_, idx_) => idx_ !== i);
        saveTodos();
    }

    function clearDone() {
        p.todos = p.todos.filter(x => !x.done);
        saveTodos();
    }

    FileView {
        id: todosFile
        path: Cfg.stateDir + "/ai-todos.json"
        watchChanges: true
        printErrors: false
        onLoaded: p.parseTodos(text())
        onFileChanged: if (!p._writing) reload()
        onLoadFailed: p.todos = []
    }

    FileView {
        id: notesFile
        path: Cfg.stateDir + "/ai-notes.json"
        watchChanges: true
        printErrors: false
        onLoaded: p.parseNotes(text())
        onFileChanged: reload()
        onLoadFailed: p.notes = []
    }

    Process {
        id: writer
        property string payload: ""
        stdinEnabled: true
        onStarted: {
            write(payload);
            stdinEnabled = false;
        }
        onExited: {
            p._writing = false;
            if (p._dirty) p._flushSave();
        }
    }

    // Header
    Item {
        x: 16; y: 12
        width: Math.max(40, p.width - 32)
        height: 20

        Head { y: 1; text: p.openCount > 0 ? "TO-DO  (" + p.openCount + ")" : "TO-DO & NOTES" }
        CText {
            visible: p.hasDone
            x: parent.width - width; y: 1; boxH: 18
            text: "Clear done"; px: 11
            color: clrMa.containsMouse ? Pal.text : Pal.muted
            MouseArea {
                id: clrMa; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: p.clearDone()
            }
        }
    }

    // Add to-do bar
    Item {
        x: 14; y: 38
        width: Math.max(40, p.width - 28)
        height: 34

        CField {
            id: addFld
            field: p.field
            idx: p.idx
            x: 0; y: 0
            width: Math.max(40, parent.width - 40)
            height: 34
            placeholder: "Add a to-do..."
            releaseOnAccept: false
            onAccepted: txt => p.addTodo(txt)
        }

        Item {
            x: parent.width - 34; y: 0
            width: 34; height: 34
            readonly property bool canAdd: addFld.text.trim() !== ""
            Rectangle {
                anchors.fill: parent; radius: 17
                color: parent.canAdd ? Pal.accent : (addBtnMa.containsMouse ? Pal.chipHover : Pal.chip)
                border.width: 1; border.color: parent.canAdd ? Pal.accent : Pal.hair
                Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
            }
            Icon {
                anchors.centerIn: parent; size: 16; name: "plus"
                color: parent.canAdd ? Pal.accentText : Pal.muted
            }
            MouseArea {
                id: addBtnMa; anchors.fill: parent; hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: p.addTodo(addFld.text)
            }
        }
    }

    // Scrollable to-do list & remembered notes
    Flickable {
        id: fl
        x: 8; y: 80
        width: Math.max(40, p.width - 16)
        height: Math.max(40, p.height - 88)
        contentHeight: col.implicitHeight + 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 4

            CText {
                x: 8; visible: p.todos.length === 0
                text: "No to-dos yet"
                px: 12; color: Pal.muted; maxW: Math.max(40, col.width - 16)
            }

            Repeater {
                model: p.todos
                Item {
                    id: todoRow
                    required property var modelData
                    required property int index
                    readonly property bool done: !!(modelData && modelData.done)
                    readonly property bool hot: todoMa.containsMouse || delMa.containsMouse
                    width: col.width
                    height: Math.max(34, todoLbl.implicitHeight + 14)

                    Rectangle {
                        anchors.fill: parent; radius: 8
                        color: todoRow.hot ? Pal.chipHover : Pal.chip
                        opacity: todoRow.hot ? 1 : 0.45
                        Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 110 } }
                    }

                    // Checkbox
                    Rectangle {
                        x: 8; y: Math.round((todoRow.height - 16) / 2)
                        width: 16; height: 16; radius: 5
                        color: todoRow.done ? Pal.good : "transparent"
                        border.width: 1.5
                        border.color: todoRow.done ? Pal.good : Pal.muted
                        Icon {
                            anchors.centerIn: parent; size: 11; name: "check"
                            color: Pal.accentText
                            visible: todoRow.done
                        }
                    }

                    Text {
                        id: todoLbl
                        x: 32; y: 7
                        width: Math.max(40, todoRow.width - 32 - 32)
                        text: todoRow.modelData ? (todoRow.modelData.text || "") : ""
                        color: todoRow.done ? Pal.muted : Pal.text
                        font.family: "Inter"; font.pixelSize: 13
                        font.strikeout: todoRow.done
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        renderType: Text.NativeRendering
                    }

                    MouseArea {
                        id: todoMa; anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: p.toggleTodo(todoRow.index)
                    }

                    Item {
                        x: todoRow.width - 28; y: Math.round((todoRow.height - 24) / 2)
                        width: 24; height: 24
                        Rectangle { anchors.fill: parent; radius: 12; color: Pal.chip; visible: delMa.containsMouse }
                        Icon {
                            anchors.centerIn: parent; size: 14; name: "trash"
                            color: delMa.containsMouse ? Pal.bad : Pal.muted
                            opacity: todoRow.hot ? 1 : 0.55
                        }
                        MouseArea {
                            id: delMa; anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: p.removeTodo(todoRow.index)
                        }
                    }
                }
            }

            Item { width: 1; height: 8 }
            Head { x: 8; text: p.notes.length > 0 ? "NOTES  (" + p.notes.length + ")" : "NOTES" }

            CText {
                x: 8; visible: p.notes.length === 0
                text: "No remembered notes yet"
                px: 12; color: Pal.muted; maxW: Math.max(40, col.width - 16)
            }

            Repeater {
                model: p.notes
                Item {
                    id: noteRow
                    required property var modelData
                    width: col.width
                    height: Math.max(30, noteLbl.implicitHeight + 12)

                    Rectangle {
                        anchors.fill: parent; radius: 8
                        color: Pal.chip; opacity: noteMa.containsMouse ? 1 : 0.55
                        border.width: 1; border.color: Pal.hair
                    }
                    Rectangle {
                        x: 10; y: Math.round((noteRow.height - 5) / 2)
                        width: 5; height: 5; radius: 2.5
                        color: Pal.accent
                    }
                    Text {
                        id: noteLbl
                        x: 22; y: 6
                        width: Math.max(40, noteRow.width - 30)
                        text: noteRow.modelData ? (noteRow.modelData.text || "") : ""
                        color: Pal.text
                        font.family: "Inter"; font.pixelSize: 12
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        renderType: Text.NativeRendering
                    }
                    MouseArea {
                        id: noteMa; anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (noteRow.modelData && noteRow.modelData.text) Clip.copy(noteRow.modelData.text)
                    }
                }
            }
        }
    }
}
