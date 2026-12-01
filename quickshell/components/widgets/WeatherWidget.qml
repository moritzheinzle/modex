import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../services"
import ".."

// Weather: animated sky (shader) behind a hero temperature, high/low, humidity and wind chips and a forecast row.
WidgetBase {
    id: w
    kind: "weather"
    light: true
    property var wd: ({})
    readonly property var fc: wd.forecast || []
    readonly property string ic: wd.icon || "cloudy"
    readonly property bool visibleNow: visible && opacity > 0.05
    implicitHeight: Theme.sp(fc.length > 0 ? 238 : 168)
    readonly property real hr: new Date().getHours()
    readonly property bool night: hr < 6 || hr >= 20
    readonly property var look: ({ "clear": [0.05, 0, 0, 0, 0, 1], "partly-cloudy": [0.45, 0, 0, 0, 0, 0.9], "cloudy": [0.9, 0, 0, 0, 0, 0.25], "fog": [0.5, 0, 0, 0.85, 0, 0.2],
        "rain": [1, 0.85, 0, 0, 0, 0], "snow": [0.9, 0, 0.85, 0, 0, 0], "thunderstorm": [1, 0.8, 0, 0, 1, 0] })[ic] || [0.9, 0, 0, 0, 0, 0.2]
    readonly property var glyphs: ({ "clear": "sun", "partly-cloudy": "cloud-sun", "cloudy": "cloud", "fog": "fog", "rain": "rain", "snow": "snow", "thunderstorm": "storm" })
    function day(s) {
        const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s || ""); if (!m) return "";
        return Qt.formatDate(new Date(+m[1], +m[2] - 1, +m[3]), "ddd");
    }
    readonly property real gLo: fc.length ? Math.min.apply(null, fc.map(x => x.lowC)) : 0
    readonly property real gHi: fc.length ? Math.max.apply(null, fc.map(x => x.highC)) : 1
    function deg(v) { return Math.round(v) + "°"; }

    ShaderEffect {
        id: sky
        anchors.fill: parent
        property vector2d size: Qt.vector2d(width, height)
        property real radius: w.radius
        property real time: 0.4
        property real night: w.night ? 1 : 0
        property real cloud: w.look[0]
        property real rain: w.look[1]
        property real snow: w.look[2]
        property real fog: w.look[3]
        property real thunder: w.look[4]
        property real sun: w.look[5]
        fragmentShader: Qt.resolvedUrl("../../shaders/sky.frag.qsb")
        // time only runs while the widget is on screen; nothing animates once it is closed or motion is off
        NumberAnimation on time { running: w.visibleNow && Theme.motion; from: 0.4; to: 3600; duration: 3600000; loops: Animation.Infinite }
    }
    Rectangle { anchors.fill: parent; radius: w.radius; gradient: Gradient { GradientStop { position: 0.35; color: "transparent" } GradientStop { position: 1; color: "#66000000" } } }

    Column {
        x: Theme.s4; y: Theme.s3; width: parent.width - Theme.s4 * 2 - Theme.sp(24); spacing: 0
        Label { width: parent.width; text: w.wd.location || "Weather"; color: "#FFFFFF"; font.pixelSize: Theme.fsBig; font.weight: Font.DemiBold }
        Label { width: parent.width; text: w.wd.condition || ""; color: "#E8EEF8"; font.pixelSize: Theme.fsSmall }
    }
    Row {
        x: Theme.s4; y: Theme.sp(50); spacing: Theme.s3
        Label { id: hero; text: w.deg(w.wd.tempC || 0); color: "#FFFFFF"; font.pixelSize: Theme.sp(52); font.weight: Font.Light; elide: Text.ElideNone }
        Column { anchors.verticalCenter: parent.verticalCenter; spacing: Theme.s1
            Label { text: "H " + w.deg(w.wd.highC || 0) + "   L " + w.deg(w.wd.lowC || 0); color: "#FFFFFF"; font.weight: Font.DemiBold; elide: Text.ElideNone }
            Label { text: "Feels like " + w.deg(w.wd.feelsLikeC || 0); color: "#E8EEF8"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } }
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: Theme.s4; y: Theme.sp(72); spacing: Theme.s2
        Repeater { model: [{ g: "drop", t: Math.round(w.wd.humidityPct || 0) + "%" }, { g: "wind", t: Math.round(w.wd.windKmh || 0) + " km/h" }]
            Rectangle { required property var modelData; height: Theme.sp(24); width: cr.implicitWidth + Theme.s3 * 2; radius: height / 2; color: "#40000000"
                Row { id: cr; anchors.centerIn: parent; spacing: Theme.s1
                    Icon { name: modelData.g; color: "#FFFFFF"; size: Theme.sp(14); anchors.verticalCenter: parent.verticalCenter }
                    Label { text: modelData.t; color: "#FFFFFF"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter } } } }
    }
    // forecast: day, icon, rain chance and a range bar placed on the common scale
    Rectangle {
        visible: w.fc.length > 0
        x: Theme.s2; y: parent.height - height - Theme.s2; width: parent.width - Theme.s2 * 2; height: Theme.sp(102); radius: Theme.corner(Theme.tile) * 0.5; color: "#38000000"
        Column { anchors.fill: parent; anchors.margins: Theme.s2; spacing: 0
            Repeater { model: w.fc.slice(0, 4)
                Item { required property var modelData; width: parent.width; height: Theme.sp(24)
                    Label { x: Theme.s1; width: Theme.sp(38); anchors.verticalCenter: parent.verticalCenter; text: w.day(modelData.date); color: "#FFFFFF"; font.pixelSize: Theme.fsSmall }
                    Icon { x: Theme.sp(42); anchors.verticalCenter: parent.verticalCenter; name: w.glyphs[modelData.icon] || "cloud"; color: "#FFFFFF"; size: Theme.sp(14)}
                    Label { x: Theme.sp(70); width: Theme.sp(34); anchors.verticalCenter: parent.verticalCenter; text: modelData.rainPct > 0 ? Math.round(modelData.rainPct) + "%" : ""; color: "#BFE0FF"; font.pixelSize: Theme.fsXs; elide: Text.ElideNone }
                    Label { x: Theme.sp(104); width: Theme.sp(30); anchors.verticalCenter: parent.verticalCenter; text: w.deg(modelData.lowC); color: "#E8EEF8"; font.pixelSize: Theme.fsSmall; horizontalAlignment: Text.AlignRight; elide: Text.ElideNone }
                    Rectangle { id: track; x: Theme.sp(142); width: parent.width - x - Theme.sp(46); height: Theme.sp(4); radius: height / 2; anchors.verticalCenter: parent.verticalCenter; color: "#40FFFFFF"
                        Rectangle { readonly property real span: Math.max(1, w.gHi - w.gLo)
                            x: parent.width * (modelData.lowC - w.gLo) / span; width: Math.max(parent.height, parent.width * (modelData.highC - modelData.lowC) / span); height: parent.height; radius: height / 2
                            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#7FD4FF" } GradientStop { position: 1; color: "#FFD76A" } } } }
                    Label { anchors.right: parent.right; width: Theme.sp(34); anchors.verticalCenter: parent.verticalCenter; text: w.deg(modelData.highC); color: "#FFFFFF"; font.pixelSize: Theme.fsSmall; font.weight: Font.DemiBold; elide: Text.ElideNone }
                } }
        }
    }
}
