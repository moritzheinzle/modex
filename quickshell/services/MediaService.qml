pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root

    property bool hasPlayer: false
    property bool isPlaying: false
    property string title: ""
    readonly property string trackTitle: title
    property string artist: ""
    property string artUrl: ""
    property real position: 0
    property real length: 0
    property real progress: 0

    property var activePlayer: null

    function updateActivePlayer() {
        const players = Mpris.players.values;
        let selected = null;
        for (let i = 0; i < players.length; i++) {
            const p = players[i];
            if (p.isPlaying) {
                selected = p;
                break;
            }
        }
        if (!selected && players.length > 0) {
            selected = players[0];
        }

        root.activePlayer = selected;
        if (selected) {
            root.hasPlayer = true;
            root.isPlaying = selected.isPlaying;
            root.title = selected.trackTitle || "";
            root.artist = selected.trackArtist || "";
            root.artUrl = selected.trackArtUrl || "";
            root.position = selected.position || 0;
            root.length = selected.length || 0;
            root.progress = (root.length > 0) ? (root.position / root.length) : 0;
        } else {
            root.hasPlayer = false;
            root.isPlaying = false;
            root.title = "";
            root.artist = "";
            root.artUrl = "";
            root.position = 0;
            root.length = 0;
            root.progress = 0;
        }
    }

    Connections {
        target: Mpris.players
        function onValuesChanged() {
            root.updateActivePlayer();
        }
    }

    Component.onCompleted: {
        root.updateActivePlayer();
    }

    Connections {
        target: root.activePlayer
        ignoreUnknownSignals: true
        function onIsPlayingChanged() { root.updateActivePlayer(); }
        function onTrackTitleChanged() { root.updateActivePlayer(); }
        function onTrackArtistChanged() { root.updateActivePlayer(); }
        function onTrackArtUrlChanged() { root.updateActivePlayer(); }
        function onPositionChanged() { root.updateActivePlayer(); }
        function onLengthChanged() { root.updateActivePlayer(); }
    }

    Timer {
        id: positionTimer
        interval: 1000
        running: root.isPlaying && root.activePlayer !== null
        repeat: true
        onTriggered: {
            if (root.activePlayer) {
                root.position = root.activePlayer.position || root.position;
                root.length = root.activePlayer.length || root.length;
                root.progress = (root.length > 0) ? (root.position / root.length) : 0;
            }
        }
    }

    function togglePlay() {
        if (root.activePlayer) {
            root.activePlayer.togglePlaying();
        }
    }

    function next() {
        if (root.activePlayer) {
            root.activePlayer.next();
        }
    }

    function previous() {
        if (root.activePlayer) {
            root.activePlayer.previous();
        }
    }
}
