import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
import "../components/kit"

// The assistant page of the settings: what it may do, the local model, what it keeps and what it runs on its own.
ColumnLayout {
    id: p
    spacing: Theme.s3
    onVisibleChanged: if (visible) AiSettings.refresh()
    Component.onCompleted: if (visible) AiSettings.refresh()
    component Small: Btn { property string text: ""; Layout.preferredWidth: tx.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(28)
        Label { id: tx; anchors.centerIn: parent; text: parent.text; font.pixelSize: Theme.fsSmall; color: parent.active ? Theme.accentText : Theme.text; elide: Text.ElideNone } }
    component Line: RowLayout { property alias title: a.text; property alias sub: b.text; Layout.fillWidth: true; spacing: Theme.s2
        default property alias buttons: slot.data
        ColumnLayout { Layout.fillWidth: true; spacing: 0
            Label { id: a; Layout.fillWidth: true; font.weight: Font.Medium }
            Label { id: b; Layout.fillWidth: true; visible: text !== ""; color: Theme.muted; font.pixelSize: Theme.fsSmall } }
        RowLayout { id: slot; spacing: Theme.s1 } }

    Label { visible: AiSettings.error !== ""; Layout.fillWidth: true; text: AiSettings.error; color: Theme.bad; wrapMode: Text.Wrap }
    Section { title: "Actions"; desc: "Control how freely the assistant runs shell commands and edits configs on your PC."
        SettingRow { label: "Full PC control (no safeguards)"; desc: "On: runs any command and edits configs directly without confirmation prompts."
            Toggle { checked: AiSettings.fullControl; onToggled: v => AiSettings.setFullControl(v) } }
        SettingRow { label: "Ask before every change"; desc: "Off: everyday actions run at once."
            Toggle { checked: AiSettings.askFirst; onToggled: v => AiSettings.setAskFirst(v) } } }
    Section { title: "Local model"; desc: "Answers simple questions on this computer."
        SettingRow { label: "Use the local model"; Toggle { checked: AiSettings.localOn; onToggled: v => AiSettings.setLocal("enabled", v) } }
        RowLayout { Layout.fillWidth: true; spacing: Theme.s2
            Field { id: mdl; Layout.fillWidth: true; text: AiSettings.model; placeholder: "Model name"; releaseOnAccept: true; onAccepted: t => AiSettings.setModel(t) }
            Small { text: "Save"; onClicked: AiSettings.setModel(mdl.text) } } }
    Section { title: "Search folders"; desc: "Documents, Downloads and the memory vault are always searched. In added folders only source and README files are. " + AiSettings.indexLine
        Repeater { model: AiSettings.folders
            Line { required property string modelData; title: modelData
                Small { text: "Remove"; onClicked: AiSettings.removeFolder(parent.parent.modelData) } } }
        RowLayout { Layout.fillWidth: true; spacing: Theme.s2
            Field { id: dir; Layout.fillWidth: true; placeholder: "~/Projects"; releaseOnAccept: true; onAccepted: t => { if (AiSettings.addFolder(t)) text = ""; } }
            Small { text: "Add"; onClicked: if (AiSettings.addFolder(dir.text)) dir.text = "" } } }
    Section { title: "Routines"; desc: AiSettings.routines.length > 0 ? "Questions the assistant asks itself on a schedule." : "None yet. Ask the assistant to set one up."
        Repeater { model: AiSettings.routines
            Line { id: rl; required property var modelData; title: modelData.name; sub: modelData.schedule + "  ·  " + modelData.prompt
                Toggle { checked: rl.modelData.enabled; onToggled: v => AiSettings.toggleRoutine(rl.modelData.id) }
                Small { text: "Delete"; onClicked: AiSettings.removeRoutine(rl.modelData.id) } } } }
    Section { title: "Live Feeds & Integrations"; desc: "Hourly-polled local APIs (Weather, Spotify, Verbundlinie Transit, News, Finance, Arch Pulse, Calendar, GitHub, Email)."
        Repeater { model: AiSettings.feeds
            Line { id: fdl; required property var modelData; title: modelData.name; sub: modelData.summary
                Label { text: fdl.modelData.status === "ok" ? "Live" : (fdl.modelData.configured ? "Ready" : "Setup"); color: fdl.modelData.status === "ok" ? Theme.ok : Theme.muted; font.pixelSize: Theme.fsSmall } } }
        Small { text: "Refresh all feeds"; onClicked: AiSettings.refreshFeeds() } }
    Section { title: "Memory"; desc: AiSettings.noteCount + " notes in vault" + (AiSettings.memoryStatsLine !== "" ? "  ·  " + AiSettings.memoryStatsLine : "")
        SettingRow { label: "Keep a daily history"; desc: "Questions and answers in dated notes in the vault."; Toggle { checked: AiSettings.history; onToggled: v => AiSettings.setHistory(v) } }
        Repeater { model: AiSettings.notes
            Line { id: nl; required property var modelData; title: modelData.shown; sub: modelData.text
                Small { text: "Forget"; onClicked: AiSettings.forget(nl.modelData.note) } } }
        RowLayout { spacing: Theme.s2
            Small { text: "Open vault"; onClicked: AiSettings.openVault() }
            Small { text: "Consolidate profile"; onClicked: AiSettings.consolidateMemory() } } }
}
