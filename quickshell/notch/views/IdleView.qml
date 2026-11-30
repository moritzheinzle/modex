import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"
import "../../components"

Item {
    id: root

    property string outputName: ""
    property bool isFocusedOutput: true

    RowLayout {
        anchors.fill: parent
        spacing: 8

        // Active indicator: Focus Timer OR Live Dot
        SfIcon {
            visible: root.isFocusedOutput && Config.focusRunning
            name: "timer"
            size: 13
            color: Theme.amber
        }

        Rectangle {
            visible: !Config.focusRunning || !root.isFocusedOutput
            width: 6
            height: 6
            radius: 3
            color: root.isFocusedOutput ? (MediaService.isPlaying ? Theme.green : Theme.textPrimary) : Theme.textMuted
            opacity: root.isFocusedOutput ? 0.9 : 0.45
        }

        // Primary label: Pomodoro countdown / Playing track / Active app
        Text {
            Layout.fillWidth: true
            text: {
                if (!root.isFocusedOutput) return root.outputName || "Display";
                if (Config.focusRunning) return "Focus · " + Config.focusTimeStr;
                if (MediaService.isPlaying && MediaService.trackTitle !== "") return MediaService.trackTitle;
                return NiriService.activeWorkspaceName || root.outputName || "Modex";
            }
            font.family: Config.focusRunning ? Theme.fontMono : Theme.fontSans
            font.pixelSize: 11
            font.weight: Font.Medium
            color: root.isFocusedOutput ? Theme.textPrimary : Theme.textMuted
            elide: Text.ElideRight
        }

        // GPU-accelerated subtle media spectrum bars (zero Canvas overhead!)
        Row {
            visible: root.isFocusedOutput && MediaService.isPlaying
            spacing: 2
            Layout.alignment: Qt.AlignVCenter

            Repeater {
                model: [
                    { dur: 460, minH: 4, maxH: 12 },
                    { dur: 340, minH: 5, maxH: 13 },
                    { dur: 520, minH: 3, maxH: 10 }
                ]
                delegate: Rectangle {
                    width: 2.5
                    radius: 1.25
                    color: Theme.textPrimary
                    opacity: 0.85
                    anchors.verticalCenter: parent.verticalCenter
                    height: modelData.minH

                    SequentialAnimation on height {
                        running: root.isFocusedOutput && MediaService.isPlaying
                        loops: Animation.Infinite
                        NumberAnimation { to: modelData.maxH; duration: modelData.dur; easing.type: Easing.InOutSine }
                        NumberAnimation { to: modelData.minH; duration: modelData.dur; easing.type: Easing.InOutSine }
                    }
                }
            }
        }
    }
}
