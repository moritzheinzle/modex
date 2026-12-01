pragma Singleton
import QtQuick
import Quickshell
import "../core"
import "../services"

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
    readonly property string modexDir: Cfg.modexDir
    readonly property bool test: Cfg.test
    // an offer may only appear when nothing else is going on
    readonly property bool suggestFree: !AiService.busy && !AiService.attention && AiService.ringing.length === 0 && Notifs.head === null
        && Cur.fields.every(f => f.userKind === "" && f.kbdSlot < 0 && !f.sEdge.want && !f.sUser.want && !f.splitOpen && f.dragging === 0)
    readonly property var aiRaw: Cfg.raw.ai
    function setAi(o) { Cfg.setAi(o); }
    function ask(text) { Cur.toggleUser("ai", text, true); }
    function openCalendar() { Cur.toggleEdge("time"); }
}
