pragma Singleton
import QtQuick
import Quickshell
import "../core"

// What the shared services (shared/) need from this shell. Both shells declare the same members.
Singleton {
    readonly property string home: Cfg.home
    readonly property string configDir: Cfg.configDir
    readonly property string stateDir: Cfg.stateDir
    readonly property string aiDir: Cfg.aiDir
    readonly property string uvPath: Cfg.uvPath
    readonly property bool clock24: Cfg.clock24
    readonly property bool seconds: Cfg.seconds
    function answerReady() { Bus.answerReady(); }
}
