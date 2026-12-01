pragma Singleton
import QtQuick
import Quickshell
import "../core"

// What the shared services (shared/) need from this shell. Both shells declare the same members.
Singleton {
    readonly property string home: Settings.home
    readonly property string configDir: Settings.configDir
    readonly property string stateDir: Settings.stateDir
    readonly property string aiDir: Settings.aiDir
    readonly property string uvPath: Settings.uvPath
    readonly property bool clock24: Settings.clock24
    readonly property bool seconds: Settings.showSeconds
    function answerReady() { Island.answerReady(); }
}
