pragma Singleton
import QtQuick
import Quickshell
import "../core"

Singleton {
    id: root
    readonly property date now: sc.date
    readonly property string time: Qt.formatTime(now, Cfg.clock24 ? "HH:mm" : "h:mm AP")
    readonly property string timeFull: Cfg.seconds ? Qt.formatTime(now, Cfg.clock24 ? "HH:mm:ss" : "h:mm:ss AP") : time
    readonly property string dateLong: Qt.formatDate(now, "dddd, d MMMM")
    // ticks once a minute (once a second only when seconds are shown) and only while something reads it
    SystemClock { id: sc; precision: Cfg.seconds ? SystemClock.Seconds : SystemClock.Minutes }
}
