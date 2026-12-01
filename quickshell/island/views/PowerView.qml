import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../services"
import "../../components"
import "../../components/kit"

// Battery: a large ring, time left and the power profile.
Item {
    id: v
    property var screenObj
    readonly property bool has: Sys.hasBattery
    readonly property int pct: Sys.batteryPct
    readonly property color tone: Sys.charging ? Theme.good : (pct < 15 ? Theme.bad : pct < 30 ? Theme.warn : Theme.accent)
    function timeText() {
        const s = Sys.batterySecs;
        if (s <= 0) return "";
        const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60);
        return (h > 0 ? h + " h " : "") + m + " min " + (Sys.charging ? "to full" : "left");
    }
    implicitHeight: col.implicitHeight + Theme.s3 * 2
    ColumnLayout {
        id: col
        x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2; spacing: Theme.s3
        Item { Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(112)
            Ring { id: big; anchors.horizontalCenter: parent.horizontalCenter; width: Theme.sp(112); height: width; thickness: Theme.sp(9); value: v.has ? v.pct / 100 : 0; color: v.tone
                Column { anchors.centerIn: parent
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: v.has ? v.pct + "%" : "No battery"; font.pixelSize: Theme.sp(v.has ? 26 : 13); font.weight: Font.Light; elide: Text.ElideNone }
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; visible: Sys.charging; text: ""; color: Theme.good; font.pixelSize: Theme.sp(13) } } }
            RiseIn { order: 0; scaleFrom: 0.9 } }
        ColumnLayout { Layout.fillWidth: true; spacing: 0; visible: v.has
            Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: Sys.charging ? "Charging" : "On battery"; font.weight: Font.DemiBold }
            Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: v.timeText() + (Math.abs(Sys.batteryWatts) > 0.1 ? (v.timeText() !== "" ? "  ·  " : "") + Math.abs(Sys.batteryWatts).toFixed(1) + " W" : ""); color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone }
            RiseIn { order: 1 } }
        Title { visible: Connect.hasProfile; text: "Power profile"; RiseIn { order: 2 } }
        Segmented { visible: Connect.hasProfile; Layout.alignment: Qt.AlignHCenter
            options: [{ id: "power-saver", label: "Saver" }, { id: "balanced", label: "Balanced" }, { id: "performance", label: "Fast" }]
            current: Connect.profile; onPicked: id => Connect.setProfile(id)
            RiseIn { order: 3 } }
        Label { visible: !Connect.hasProfile && !v.has; Layout.fillWidth: true; text: "No battery or power profiles found"; color: Theme.muted; font.pixelSize: Theme.fsSmall; horizontalAlignment: Text.AlignHCenter }
    }
}
