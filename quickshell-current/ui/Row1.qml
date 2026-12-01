import QtQuick
import "../core"
import "."

// A flat pressable row: icon in a fixed square box, text aligned by cap height. Hover shows a soft chip, nothing else.
Item {
    id: r
    property string icon: ""
    property string label: ""
    property string sub: ""
    property bool active: false
    property bool dim: false
    property int pad: 8
    property int box: 20
    property color tone: Pal.text
    property alias hovered: ma.containsMouse
    signal clicked()
    signal middleClicked()
    signal rightClicked()
    signal wheeled(real dy)
    implicitHeight: 34
    implicitWidth: 120
    Rectangle { anchors.fill: parent; radius: 8; color: r.active ? Pal.chipHover : Pal.chip; opacity: r.active ? 1 : (ma.containsMouse ? 1 : 0)
        Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 120 } } }
    Icon { x: r.pad; y: Math.round((r.height - size) / 2); size: 18; name: r.icon; color: r.dim ? Pal.muted : r.tone; visible: r.icon !== "" }
    CText { x: r.pad + (r.icon !== "" ? 18 + 10 : 0); y: Math.round((r.height - boxH) / 2); boxH: 20; text: r.label; maxW: Math.max(24, r.width - x - r.pad - (st.visible ? st.width + 8 : 0)); color: r.dim ? Pal.muted : r.tone }
    CText { id: st; visible: r.sub !== ""; x: r.width - width - r.pad; y: Math.round((r.height - boxH) / 2); text: r.sub; px: 12; color: Pal.muted; maxW: Math.max(24, r.width * 0.48) }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => { if (m.button === Qt.MiddleButton) r.middleClicked(); else if (m.button === Qt.RightButton) r.rightClicked(); else r.clicked(); }
        onWheel: w => r.wheeled(w.angleDelta.y) }
}
