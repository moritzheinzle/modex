import QtQuick
import "../core"
// Panel surface: theme fill, hairline rim.
Rectangle {
    property bool alt: false
    color: alt ? Theme.chip : Theme.panel
    radius: Theme.radius
    border.width: 1
    border.color: Theme.rim
}
