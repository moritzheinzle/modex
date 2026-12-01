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
    readonly property bool ready: !!(sink && sink.audio)
    readonly property bool micReady: !!(source && source.audio)
    readonly property string reason: ready ? "" : "No sound output found"
    readonly property real volume: {
        if (!ready || !sink || !sink.audio) return 0;
        const v = sink.audio.volume;
        return (typeof v === "number" && isFinite(v)) ? Math.max(0, Math.min(1.5, v)) : 0;
    }
    readonly property bool muted: !!(ready && sink && sink.audio && sink.audio.muted)
    readonly property string name: sink ? (sink.description || sink.name || "Audio output") : ""
    readonly property bool micMuted: !!(micReady && source && source.audio && source.audio.muted)
    property bool _init: false
    PwObjectTracker { objects: [root.sink, root.source].filter(x => !!x) }
    onVolumeChanged: if (_init) Bus.gauge("volume", muted ? 0 : Math.max(0, Math.min(1, volume)))
    onMutedChanged: if (_init) Bus.gauge("volume", muted ? 0 : Math.max(0, Math.min(1, volume)))
    Timer { interval: 1500; running: true; onTriggered: root._init = true }
    function setVolume(v) { if (ready) { _init = true; sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(1, v)); } }
    function step(d) { setVolume(volume + d); }
    function toggleMute() { if (ready) { _init = true; sink.audio.muted = !sink.audio.muted; } }
    function toggleMic() { if (micReady) source.audio.muted = !source.audio.muted; }
}
