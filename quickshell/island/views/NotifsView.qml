import QtQuick
import "../../core"
import "../../services"
import "../../components"
import "../../panels"

// Notifications: the history list (opening it marks everything read).
Item {
    id: v
    property var screenObj
    implicitHeight: list.implicitHeight + Theme.s3 * 2
    NotifView { id: list; x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2; maxH: Theme.sp(300); maxItems: 12
        RiseIn { order: 0 } }
}
