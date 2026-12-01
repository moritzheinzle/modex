import QtQuick
import "../../core"
import "../../services"
import "../../components"
import "../../panels"

// CPU, memory, disk and temperature (for the optional system modules).
Item {
    id: v
    property var screenObj
    implicitHeight: sv.implicitHeight + Theme.s3 * 2
    SystemView { id: sv; x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2
        RiseIn { order: 0 } }
}
