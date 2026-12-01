import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"

// A finished timer: label, "Time is up" and a dismiss button. It stays until dismissed.
Item {
    id: c
    readonly property var t: AiService.ringing.length > 0 ? AiService.ringing[0] : null
    property var last: ({ id: "", label: "", durationSec: 60 })
    onTChanged: if (t) last = t
    readonly property var shown: t ? t : last
    implicitWidth: Theme.sp(340)
    implicitHeight: Theme.sp(64)
    RowLayout {
        anchors.fill: parent; anchors.leftMargin: Theme.sp(14); anchors.rightMargin: Theme.sp(12); spacing: Theme.sp(12)
        Ring { Layout.preferredWidth: Theme.sp(38); Layout.preferredHeight: Theme.sp(38); thickness: Theme.sp(4); value: 1; color: Theme.good; animate: false
            Glyph { anchors.centerIn: parent; text: "\uf0f3"; font.pixelSize: Theme.sp(15); color: Theme.good } }
        ColumnLayout { Layout.fillWidth: true; spacing: 0
            Label { Layout.fillWidth: true; text: "Time is up"; font.weight: Font.DemiBold; font.pixelSize: Theme.fs + 3; color: Theme.good }
            Label { Layout.fillWidth: true; text: (c.shown.label !== "" ? c.shown.label + "  ·  " : "") + Math.round(c.shown.durationSec / 6) / 10 + " min"; color: Theme.muted; font.pixelSize: Theme.fsSmall }
        }
        Label { visible: AiService.ringing.length > 1; text: "+" + (AiService.ringing.length - 1); color: Theme.muted; elide: Text.ElideNone }
        Btn { Layout.preferredWidth: dl.implicitWidth + Theme.sp(24); Layout.preferredHeight: Theme.sp(30); active: true; activeFocusOnTab: true
            onClicked: { if (c.t) AiService.dismissTimer(c.t.id); }
            Label { id: dl; anchors.centerIn: parent; text: "Dismiss"; color: Theme.accentText; font.weight: Font.Medium; elide: Text.ElideNone } }
    }
}
