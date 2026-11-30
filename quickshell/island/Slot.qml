import QtQuick
import "../core"
// One island state's content: loaded only while shown or fading, cross-fades and scales from 0.96.
Loader {
    id: sl
    property var names: []
    property string st: ""
    property real sw: 0
    property bool preload: false          // created at start-up so the first morph never creates content
    readonly property bool on: names.indexOf(st) >= 0
    active: on || opacity > 0.01 || preload
    visible: opacity > 0.01
    enabled: on
    opacity: on ? 1 : 0
    scale: on ? 1 : 0.96
    transformOrigin: Item.Top
    x: (sw - width) / 2
    y: 0
    Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: sl.on ? Theme.dur : Math.round(Theme.dur * 0.55); easing.type: Easing.OutCubic } }
    Behavior on scale { enabled: Theme.motion; NumberAnimation { duration: Theme.dur * 1.3; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
}
