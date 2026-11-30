pragma Singleton
import QtQuick
import Quickshell
import "../core"

Singleton {
    id: root
    readonly property date now: sc.date
    readonly property string time: Qt.formatTime(now, Settings.clock24 ? "HH:mm" : "h:mm AP")
    readonly property string timeFull: Settings.showSeconds ? Qt.formatTime(now, Settings.clock24 ? "HH:mm:ss" : "h:mm:ss AP") : time
    readonly property string dateLong: Qt.formatDate(now, "dddd, d MMMM")
    readonly property string dateShort: Qt.formatDate(now, "ddd d MMM")
    SystemClock { id: sc; precision: Settings.showSeconds ? SystemClock.Seconds : SystemClock.Minutes }
}
