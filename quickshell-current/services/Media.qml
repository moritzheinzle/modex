pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "../core"

Singleton {
    id: root
    readonly property var player: {
        const l = (Mpris.players && Mpris.players.values) ? Mpris.players.values : [];
        for (const p of l) if (p && p.isPlaying) return p;
        return l.length ? l[0] : null;
    }
    readonly property bool ready: !!player
    readonly property string reason: ready ? "" : "Nothing is playing"
    readonly property bool playing: !!(player && player.isPlaying)
    readonly property string title: player ? (player.trackTitle || "") : ""
    readonly property string artist: player ? (player.trackArtist || "") : ""
    readonly property string art: player ? (player.trackArtUrl || "") : ""
    readonly property real length: (player && typeof player.length === "number" && isFinite(player.length) && player.length > 0) ? player.length : 0
    property real position: 0
    onPlayerChanged: sample()
    function sample() {
        if (player && typeof player.position === "number" && isFinite(player.position)) position = Math.max(0, player.position);
        else position = 0;
    }
    Timer { interval: 1000; repeat: true; running: root.playing && Bus.wantPosition; onTriggered: root.sample() }
    function toggle() { if (player) player.togglePlaying(); }
    function next() { if (player) player.next(); }
    function prev() { if (player) player.previous(); }
    function seek(f) { if (player && player.canSeek && length > 0) { const pos = Math.max(0, Math.min(1, f)) * length; player.position = pos; position = pos; } }
}
