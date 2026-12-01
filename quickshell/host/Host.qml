pragma Singleton
import QtQuick
import Quickshell
import "../core"
import "../services"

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
    readonly property string modexDir: Settings.modexDir
    readonly property bool test: Quickshell.env("MODEX_TEST") === "1"
    // an offer may only appear when nothing else is going on
    readonly property bool suggestFree: Island.userState === "" && !Island.answerShow && Island.osdItem === null && Island.dragScreen === "" && !Island.dropHold
        && !Island.mediaOpen && Island.splitScreen === "" && Ui.openId === "" && (Notifs.toast === null || !Settings.eventOn("notifications")) && !AiService.busy && !AiService.attention && AiService.ringing.length === 0
    readonly property var aiRaw: Settings.cfg.ai
    function setAi(o) { Settings.set("ai", o); }
    function ask(text) { Island.openAi(Island.focusScreen, text, true); }
    function openCalendar() { Island.reset(); Ui.pin("calendar", Island.focusScreen, 0, "left"); }
}
