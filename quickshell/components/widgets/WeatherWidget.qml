import QtQuick
import "../../core"
import "../../services"
import ".."

// Weather without a card: a large thin temperature, the condition, one hairline and a slim forecast. The animated sky is only a
// very faint wash behind the text, faded into the surface on every side.
WidgetBase {
    id: w
    kind: "weather"
    property var wd: ({})
    readonly property var fc: (wd.forecast || []).slice(0, 4)
    readonly property string ic: wd.icon || "cloudy"
    readonly property bool visibleNow: visible && opacity > 0.05
    implicitHeight: Theme.sp(fc.length > 0 ? 176 : 72)
    readonly property real hr: new Date().getHours()
    readonly property bool night: hr < 6 || hr >= 20
    readonly property var look: ({ "clear": [0.05, 0, 0, 0, 0, 1], "partly-cloudy": [0.45, 0, 0, 0, 0, 0.9], "cloudy": [0.9, 0, 0, 0, 0, 0.25], "fog": [0.5, 0, 0, 0.85, 0, 0.2],
        "rain": [1, 0.85, 0, 0, 0, 0], "snow": [0.9, 0, 0.85, 0, 0, 0], "thunderstorm": [1, 0.8, 0, 0, 1, 0] })[ic] || [0.9, 0, 0, 0, 0, 0.2]
    readonly property var glyphs: ({ "clear": "sun", "partly-cloudy": "cloud-sun", "cloudy": "cloud", "fog": "fog", "rain": "rain", "snow": "snow", "thunderstorm": "storm" })
    function day(s) {
        const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s || ""); if (!m) return "";
        return Qt.formatDate(new Date(+m[1], +m[2] - 1, +m[3]), "ddd");
    }
    function deg(v) { return Math.round(v) + "°"; }

    Item {
        id: wash
        x: -Theme.sp(12); y: -Theme.sp(8); width: parent.width + Theme.sp(24); height: parent.height + Theme.sp(16)
        opacity: 0.2
        layer.enabled: true
        layer.effect: EdgeFade { feather: Qt.vector4d(Theme.sp(40), Theme.sp(56), Theme.sp(40), Theme.sp(56)) }
        ShaderEffect {
            anchors.fill: parent
            property vector2d size: Qt.vector2d(width, height)
            property real radius: 0
            property real time: 0.4
            property real night: w.night ? 1 : 0
            property real cloud: w.look[0]
            property real rain: w.look[1]
            property real snow: w.look[2]
            property real fog: w.look[3]
            property real thunder: w.look[4]
            property real sun: w.look[5]
            fragmentShader: Qt.resolvedUrl("../../shaders/sky.frag.qsb")
            // the sky is still unless it is on screen and motion is on; it never runs at rest
            NumberAnimation on time { running: w.visibleNow && Theme.motion && w.hovered; from: 0.4; to: 3600; duration: 3600000; loops: Animation.Infinite }
        }
    }

    Row { id: hero; x: 0; y: 0; spacing: Theme.sp(16)
        Label { id: tmp; text: w.deg(w.wd.tempC || 0); font.pixelSize: w.fsHero; font.weight: Font.Light; elide: Text.ElideNone }
        Column { anchors.verticalCenter: parent.verticalCenter; spacing: Theme.sp(2)
            Label { text: w.wd.condition || ""; font.pixelSize: w.fsBody; elide: Text.ElideNone }
            Label { text: (w.wd.location || "Weather") + "  ·  H " + w.deg(w.wd.highC || 0) + "  L " + w.deg(w.wd.lowC || 0); color: Theme.muted; font.pixelSize: w.fsLabel; elide: Text.ElideNone } } }
    Label { anchors.right: parent.right; anchors.rightMargin: Theme.sp(28); y: Theme.sp(10); horizontalAlignment: Text.AlignRight; color: Theme.muted; font.pixelSize: w.fsLabel; elide: Text.ElideNone
        text: Math.round(w.wd.humidityPct || 0) + "% humidity   " + Math.round(w.wd.windKmh || 0) + " km/h" }
    Rectangle { id: hl; visible: w.fc.length > 0; x: 0; y: Theme.sp(64); width: parent.width; height: 1; color: w.hair }
    Row { visible: w.fc.length > 0; x: 0; y: hl.y + Theme.sp(16); width: parent.width
        Repeater { model: w.fc
            Column { required property var modelData; width: w.width / Math.max(1, w.fc.length); spacing: Theme.sp(4)
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: w.day(modelData.date); color: Theme.muted; font.pixelSize: w.fsLabel }
                Item { width: parent.width; height: Theme.sp(24); Icon { anchors.centerIn: parent; name: w.glyphs[modelData.icon] || "cloud"; size: Theme.sp(20); check: "box" } }
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: w.deg(modelData.highC); font.pixelSize: w.fsBody; font.weight: Font.Medium; elide: Text.ElideNone }
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: w.deg(modelData.lowC); color: Theme.muted; font.pixelSize: w.fsLabel; elide: Text.ElideNone } } } }
}
