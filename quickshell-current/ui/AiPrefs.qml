pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../services"
import "."

// The assistant settings of Current: what it may do, the local model, what it keeps and what it runs on its own.
Column {
    id: p
    property var field: null
    property int idx: 0
    spacing: 28
    Component.onCompleted: AiSettings.refresh()
    component Pill: Item { id: pl; property string text: ""; property bool on: false; signal tapped()
        width: pt.width + 24; height: 28
        Rectangle { anchors.fill: parent; radius: 14; color: pl.on ? Pal.accent : (pm.containsMouse ? Pal.chipHover : Pal.chip) }
        CText { id: pt; anchors.centerIn: parent; text: pl.text; px: 12; color: pl.on ? Pal.accentText : Pal.text }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pl.tapped() } }
    component Line: Item { id: ln; property string title: ""; property string sub: ""; default property alias buttons: bt.data
        width: p.width; height: sub !== "" ? 40 : 30
        Column { x: 8; width: Math.max(40, ln.width - bt.width - 20); anchors.verticalCenter: parent.verticalCenter
            CText { text: ln.title; maxW: parent.width }
            CText { visible: text !== ""; text: ln.sub; px: 12; color: Pal.muted; boxH: 18; maxW: parent.width } }
        Row { id: bt; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6 } }
    component Part: Column { property string title: ""; width: p.width; spacing: 8; Head { text: parent.title } }

    CText { visible: AiSettings.error !== ""; text: AiSettings.error; color: Pal.bad; px: 12; maxW: p.width }
    Part { title: "Actions"
        Row1 { width: p.width; icon: "shield"; label: "Full PC control (no safeguards)"; sub: AiSettings.fullControl ? "on" : "off"; onClicked: AiSettings.setFullControl(!AiSettings.fullControl) }
        Row1 { width: p.width; icon: "bell"; label: "Ask before every change"; sub: AiSettings.askFirst ? "on" : "off"; onClicked: AiSettings.setAskFirst(!AiSettings.askFirst) } }
    Part { title: "Local model"
        Row1 { width: p.width; icon: "play"; label: "Use the local model"; sub: AiSettings.localOn ? "on" : "off"; onClicked: AiSettings.setLocal("enabled", !AiSettings.localOn) }
        CField { width: p.width; field: p.field; idx: p.idx; text: AiSettings.model; placeholder: "Model name, Enter saves"; releaseOnAccept: true; onAccepted: t => AiSettings.setModel(t) } }
    Part { title: "Search folders"
        CText { text: "Documents, Downloads and the vault always. " + AiSettings.indexLine; px: 12; color: Pal.muted; maxW: p.width }
        Repeater { model: AiSettings.folders
            Line { id: fl; required property string modelData; title: modelData
                Pill { text: "Remove"; onTapped: AiSettings.removeFolder(fl.modelData) } } }
        CField { width: p.width; field: p.field; idx: p.idx; placeholder: "Add a folder like ~/Projects, Enter"; releaseOnAccept: true; onAccepted: t => { if (AiSettings.addFolder(t)) text = ""; } } }
    Part { title: "Routines"
        CText { visible: AiSettings.routines.length === 0; text: "None yet. Ask the assistant to set one up."; px: 12; color: Pal.muted }
        Repeater { model: AiSettings.routines
            Line { id: rl; required property var modelData; title: modelData.name; sub: modelData.schedule + "  ·  " + modelData.prompt
                Pill { text: rl.modelData.enabled ? "On" : "Off"; on: rl.modelData.enabled; onTapped: AiSettings.toggleRoutine(rl.modelData.id) }
                Pill { text: "Delete"; onTapped: AiSettings.removeRoutine(rl.modelData.id) } } } }
    Part { title: "Live Feeds & Integrations"
        CText { visible: AiSettings.feeds.length === 0; text: "Hourly API feeds (Weather, Spotify, Transit, News, Finance, Arch, Calendar, GitHub, Email)."; px: 12; color: Pal.muted; maxW: p.width }
        Repeater { model: AiSettings.feeds
            Line { id: fdl; required property var modelData; title: modelData.name; sub: modelData.summary
                Pill { text: fdl.modelData.status === "ok" ? "Live" : (fdl.modelData.configured ? "Ready" : "Setup"); on: fdl.modelData.status === "ok"; onTapped: AiSettings.refreshFeeds() } } }
        Pill { text: "Refresh all feeds"; onTapped: AiSettings.refreshFeeds() } }
    Part { title: "Memory"
        CText { visible: AiSettings.memoryStatsLine !== ""; text: AiSettings.memoryStatsLine; px: 12; color: Pal.muted; maxW: p.width }
        Row1 { width: p.width; icon: "clock"; label: "Keep a daily history"; sub: AiSettings.history ? "on" : "off"; onClicked: AiSettings.setHistory(!AiSettings.history) }
        Repeater { model: AiSettings.notes
            Line { id: nl; required property var modelData; title: modelData.shown; sub: modelData.text
                Pill { text: "Forget"; onTapped: AiSettings.forget(nl.modelData.note) } } }
        Row { spacing: 8
            Pill { text: "Open vault"; onTapped: AiSettings.openVault() }
            Pill { text: "Consolidate profile"; onTapped: AiSettings.consolidateMemory() } } }
}
