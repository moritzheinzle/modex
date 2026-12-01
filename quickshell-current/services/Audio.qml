pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../core"

// Default sound output and microphone through Pipewire signals. No polling.
Singleton {
    id: root
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool ready: sink !== null && sink.audio !== null
    readonly property string reason: ready ? "" : "No sound output found"
    readonly property real volume: ready ? sink.audio.volume : 0
    readonly property bool muted: ready ? sink.audio.muted : false
    readonly property string name: sink ? (sink.description || sink.name) : ""
    readonly property bool micMuted: source !== null && source.audio !== null ? source.audio.muted : false
    property bool _init: false
    PwObjectTracker { objects: [root.sink, root.source].filter(x => x !== null) }
    onVolumeChanged: if (_init) Bus.gauge("volume", muted ? 0 : volume)
    onMutedChanged: if (_init) Bus.gauge("volume", muted ? 0 : volume)
    Timer { interval: 1500; running: true; onTriggered: root._init = true }
    function setVolume(v) { if (ready) { sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(1, v)); } }
    function step(d) { setVolume(volume + d); }
    function toggleMute() { if (ready) sink.audio.muted = !sink.audio.muted; }
    function toggleMic() { if (source !== null && source.audio !== null) source.audio.muted = !source.audio.muted; }
}
