import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import "../../core"
import "../../services"
import "../../components"
import "../../components/kit"

// Tray: the status icons of running apps with their names; click opens the app, right click its menu.
Item {
    id: v
    property var screenObj
    implicitHeight: col.implicitHeight + Theme.s3 * 2
    ColumnLayout {
        id: col
        x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2; spacing: Theme.s1
        Title { text: "Tray"; RiseIn { order: 0 } }
        Label { visible: SystemTray.items.values.length === 0; text: "No tray icons"; color: Theme.muted; Layout.fillWidth: true }
        Repeater { model: SystemTray.items
            Rectangle { id: row; required property var modelData; required property int index
                Layout.fillWidth: true; implicitHeight: Theme.sp(38); radius: Theme.corner(height); color: rm.containsMouse ? Theme.chipHover : Theme.chip
                RowLayout { anchors.fill: parent; anchors.leftMargin: Theme.s3; anchors.rightMargin: Theme.s3; spacing: Theme.s3
                    Image { Layout.preferredWidth: Theme.sp(20); Layout.preferredHeight: Theme.sp(20); source: row.modelData.icon; sourceSize.width: 40; sourceSize.height: 40; asynchronous: true }
                    Label { Layout.fillWidth: true; text: row.modelData.tooltipTitle !== "" ? row.modelData.tooltipTitle : (row.modelData.title !== "" ? row.modelData.title : row.modelData.id) } }
                QsMenuAnchor { id: ma; menu: row.modelData.menu; anchor.item: row; anchor.edges: Edges.Bottom | Edges.Left; anchor.gravity: Edges.Bottom | Edges.Right }
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: e => {
                        if (e.button === Qt.RightButton) { if (row.modelData.hasMenu) ma.open(); }
                        else if (e.button === Qt.MiddleButton) row.modelData.secondaryActivate();
                        else if (row.modelData.onlyMenu && row.modelData.hasMenu) ma.open(); else row.modelData.activate();
                    } }
                RiseIn { order: 1 + index } } }
    }
}
