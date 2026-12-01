import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../services"
import "../../components"
import "../../components/kit"

// Sound: a big slider, the output device and the apps that play.
Item {
    id: v
    property var screenObj
    property real sampleVol: 0.6
    readonly property real vol: Connect.fake ? sampleVol : Sys.volume
    readonly property bool muted: !Connect.fake && Sys.muted
    implicitHeight: col.implicitHeight + Theme.s3 * 2
    ColumnLayout {
        id: col
        x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2; spacing: Theme.s2
        Hero { Layout.fillWidth: true; icon: Connect.fake ? "volume:2" : Sys.volGlyph; title: "Sound"; sub: Connect.fake ? "Sample Speakers" : (Sys.sinkName !== "" ? Sys.sinkName : "No output")
            value: v.muted ? "Muted" : Math.round(v.vol * 100) + "%"; tone: v.muted ? Theme.muted : Theme.accent
            RiseIn { order: 0; scaleFrom: 0.9 } }
        SliderBar { Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(52); icon: Connect.fake ? "volume:2" : Sys.volGlyph; value: v.vol
            onMoved: x => { if (Connect.fake) v.sampleVol = x; else Sys.setVolume(x); }
            onIconClicked: if (!Connect.fake) Sys.toggleMute()
            RiseIn { order: 1 } }
        Title { Layout.topMargin: Theme.s1; visible: Connect.sinks.length > 0; text: "Output"; RiseIn { order: 2 } }
        Repeater { model: Connect.sinks.slice(0, 4)
            Rectangle { required property var modelData; required property int index
                Layout.fillWidth: true; implicitHeight: Theme.sp(34); radius: Theme.corner(height)
                readonly property bool cur: Connect.fake ? Connect.sampleSink === modelData.id : (Sys.sink !== null && modelData.node === Sys.sink)
                color: cur ? Theme.accent : (om.containsMouse ? Theme.chipHover : Theme.chip)
                Label { x: Theme.s3; anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.s3 * 2; text: modelData.name; color: parent.cur ? Theme.accentText : Theme.text }
                MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Connect.setDefaultSink(modelData) }
                RiseIn { order: 3 + index } } }
        Title { Layout.topMargin: Theme.s1; visible: Connect.streams.length > 0; text: "Apps"; RiseIn { order: 6 } }
        Repeater { model: Connect.streams.slice(0, 3)
            ColumnLayout { required property var modelData; required property int index
                Layout.fillWidth: true; spacing: 2
                Label { text: modelData.name; font.pixelSize: Theme.fsSmall; color: Theme.muted; Layout.fillWidth: true }
                SliderBar { Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(30); icon: "music"; value: modelData.volume; onMoved: x => Connect.setStreamVolume(modelData, x) }
                RiseIn { order: 7 + index } } }
        Btn { Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(30); onClicked: { Island.setCcPage("audio"); Ui.pinned = true; }
            Label { anchors.centerIn: parent; text: "Inputs and all devices"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone }
            RiseIn { order: 10 } }
    }
}
