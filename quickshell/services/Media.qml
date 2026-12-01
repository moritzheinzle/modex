pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root
    readonly property var player: {
        const l = Mpris.players.values;
        for (const p of l) if (p.isPlaying) return p;
        return l.length ? l[0] : null;
    }
    readonly property bool has: player !== null
    readonly property bool playing: player ? player.isPlaying : false
    readonly property string title: player ? (player.trackTitle || "") : ""
    readonly property string artist: player ? (player.trackArtist || "") : ""
    property string testArt: ""        // test only: a picture to show as the cover
    readonly property string art: testArt !== "" ? testArt : player ? (player.trackArtUrl || "") : ""
    readonly property real length: player ? player.length : 0
    property real position: 0
    property int watchers: 0     // views that need live position
    function sample() { if (player) position = player.position; }
    onPlayerChanged: sample()
    Timer { interval: 1000; repeat: true; running: root.playing && root.watchers > 0; onTriggered: root.sample() }
    function toggle() { if (player) player.togglePlaying(); }
    function next() { if (player) player.next(); }
    function prev() { if (player) player.previous(); }
    function seek(f) { if (player && player.canSeek && length > 0) { player.position = f * length; position = f * length; } }
}
