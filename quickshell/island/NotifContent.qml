import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "../services"
import "../components"

// Notification card. Drag up or sideways to dismiss, click for the default action, +N counts the queue.
Item {
    id: c
    property var last: null
    readonly property var n: Notifs.toast
    onNChanged: if (n) last = n
    readonly property var shown: n ? n : last
    implicitWidth: Theme.sp(410 * Settings.islandScale)
    implicitHeight: Math.max(Theme.sp(74), body.implicitHeight + Theme.sp(30))
    function iconSrc(s) {
        if (!s) return "";
        if (s.image !== "") return s.image.startsWith("/") ? "file://" + s.image : s.image;
        if (s.icon !== "") return s.icon.startsWith("/") ? "file://" + s.icon : Quickshell.iconPath(s.icon, true);
        return "";
    }

    Item {
        id: card
        width: parent.width; height: parent.height
        x: dh.active ? dh.translation.x * 0.85 : 0
        y: dh.active ? Math.min(0, dh.translation.y * 0.85) : 0
        opacity: dh.active ? Math.max(0.25, 1 - (Math.abs(dh.translation.x) / 220 + Math.max(0, -dh.translation.y) / 90)) : 1

        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: { const s = c.shown; if (s && s.hasDefault) Notifs.invoke(s.id, "default"); Notifs.dismissToast(); } }
        DragHandler { id: dh; target: null; xAxis.enabled: true; yAxis.enabled: true
            onActiveChanged: if (!active) { if (translation.y < -26 || Math.abs(translation.x) > 80) Notifs.dismissToast(); } }

        RowLayout {
            id: body
            x: Theme.sp(16); y: Theme.sp(14); width: parent.width - Theme.sp(32); spacing: Theme.sp(12)
            Rectangle { Layout.alignment: Qt.AlignTop; Layout.preferredWidth: Theme.sp(42); Layout.preferredHeight: Theme.sp(42); radius: Theme.sp(11); color: Theme.chipHover; clip: true
                Image { id: img; anchors.fill: parent; source: c.iconSrc(c.shown); fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 96; visible: status === Image.Ready }
                Glyph { anchors.centerIn: parent; visible: img.status !== Image.Ready; text: ""; font.pixelSize: Theme.sp(18); color: Theme.accent } }
            ColumnLayout { Layout.fillWidth: true; spacing: Theme.sp(2)
                RowLayout { Layout.fillWidth: true; spacing: Theme.sp(6)
                    Label { text: c.shown ? c.shown.app : ""; color: Theme.muted; font.pixelSize: Theme.fsSmall; font.weight: Font.Medium; Layout.fillWidth: true }
                    Rectangle { visible: Notifs.more > 0; Layout.preferredWidth: mc.implicitWidth + Theme.sp(12); Layout.preferredHeight: Theme.sp(17); radius: height / 2; color: Theme.accent
                        Label { id: mc; anchors.centerIn: parent; text: "+" + Notifs.more; color: Theme.accentText; font.pixelSize: Theme.sp(10); font.weight: Font.DemiBold } }
                    Btn { Layout.preferredWidth: Theme.sp(20); Layout.preferredHeight: Theme.sp(20); color: hovered ? Theme.chipHover : "transparent"; onClicked: Notifs.dismissToast()
                        Label { anchors.centerIn: parent; text: "×"; font.pixelSize: Theme.sp(14); color: Theme.muted } } }
                Label { Layout.fillWidth: true; text: c.shown ? c.shown.summary : ""; font.weight: Font.DemiBold; font.pixelSize: Theme.fs + 2; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                Label { Layout.fillWidth: true; visible: text !== ""; text: c.shown ? c.shown.body : ""; color: Theme.muted; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight }
                Flow { Layout.fillWidth: true; Layout.topMargin: Theme.sp(4); spacing: Theme.sp(6); visible: c.shown !== null && c.shown.actions.length > 0
                    Repeater { model: c.shown ? c.shown.actions : []
                        Btn { required property var modelData; width: al.implicitWidth + Theme.sp(22); height: Theme.sp(26); onClicked: { Notifs.invoke(c.shown.id, modelData.id); Notifs.dismissToast(); }
                            Label { id: al; anchors.centerIn: parent; text: modelData.text; font.pixelSize: Theme.fsSmall; font.weight: Font.Medium } } } }
            }
        }
    }
}
