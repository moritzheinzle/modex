pragma Singleton
import QtQuick
import Quickshell
import "../core"
import "../services"
import "../shared/rim.js" as Rim

// The one light source of the assistant: the rim of the island and the thread share this clock and these colours.
// The clock only runs while `speed` (set by the visible content) or a running request asks for it; at rest nothing ticks.
Singleton {
    id: root
    property real speed: 0                      // wanted by the content: 0 still, 0.5 typing, 1.6 thinking
    readonly property real want: Theme.motion ? Math.max(speed, AiService.busy ? 1.6 : 0) : 0
    property real rate: want
    Behavior on rate { NumberAnimation { duration: 700; easing.type: Easing.InOutSine } }
    property real t: 0                          // seconds of "light time"
    readonly property real cycles: t * 0.12     // rim phase in laps
    FrameAnimation { running: root.rate > 0.002 && Theme.motion; onTriggered: root.t += frameTime * root.rate }
    readonly property var trio: Rim.trio(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.light)
    readonly property vector4d colA: Qt.vector4d(trio[0][0], trio[0][1], trio[0][2], 1)
    readonly property vector4d colB: Qt.vector4d(trio[1][0], trio[1][1], trio[1][2], 1)
    readonly property vector4d colC: Qt.vector4d(trio[2][0], trio[2][1], trio[2][2], 1)
}
