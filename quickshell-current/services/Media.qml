pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "../core"

Singleton {
    id: root
    readonly property var player: { const l = Mpris.players.values; for (const p of l) if (p.isPlaying) return p; return l.length ? l[0] : null; }
    readonly property bool ready: player !== null
    readonly property string reason: ready ? "" : "Nothing is playing"
    readonly property bool playing: player ? player.isPlaying : false
    readonly property string title: player ? (player.trackTitle || "") : ""
    readonly property string artist: player ? (player.trackArtist || "") : ""
    readonly property real length: player ? player.length : 0
    property real position: 0
    onPlayerChanged: sample()
    function sample() { if (player) position = player.position; }
    Timer { interval: 1000; repeat: true; running: root.playing && Bus.wantPosition; onTriggered: root.sample() }
    function toggle() { if (player) player.togglePlaying(); }
    function next() { if (player) player.next(); }
    function prev() { if (player) player.previous(); }
}
