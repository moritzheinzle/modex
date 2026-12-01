pragma Singleton
import QtQuick
import Quickshell
import "../host"

Singleton {
    id: root
    readonly property date now: sc.date
    readonly property string time: Qt.formatTime(now, Host.clock24 ? "HH:mm" : "h:mm AP")
    readonly property string timeFull: Host.seconds ? Qt.formatTime(now, Host.clock24 ? "HH:mm:ss" : "h:mm:ss AP") : time
    readonly property string dateLong: Qt.formatDate(now, "dddd, d MMMM")
    readonly property string dateShort: Qt.formatDate(now, "ddd d MMM")
    // ticks once a minute (once a second only when seconds are shown) and only while something reads it
    SystemClock { id: sc; precision: Host.seconds ? SystemClock.Seconds : SystemClock.Minutes }
}
