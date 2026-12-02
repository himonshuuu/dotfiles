import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Audio routing and per-app streams. Master volume still lives in Volume.qml.
Item {
    id: root
    visible: false

    property var nodes: []

    readonly property var sinks: nodes.filter(function(node) {
        return node.isSink && !node.isStream && node.audio;
    })
    readonly property var sources: nodes.filter(function(node) {
        return !node.isSink && !node.isStream && node.audio
            && (node.type & PwNodeType.AudioSource);
    })
    readonly property var streams: nodes.filter(function(node) {
        const name = String(node.name || "");
        return node.isStream && node.isSink && node.audio
            && name !== "" && name.indexOf("effect_") !== 0
            && name.indexOf("quickshell") < 0 && name.indexOf("peak") < 0;
    })

    Component.onCompleted: root.refresh()

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    function refresh() {
        const next = Pipewire.nodes.values
            ? Array.from(Pipewire.nodes.values) : [];
        if (next.length === root.nodes.length) {
            var same = true;
            for (var i = 0; i < next.length; i++)
                if (next[i] !== root.nodes[i]) { same = false; break }
            if (same) return;
        }
        root.nodes = next;
    }

    function label(node) {
        if (!node) return "No device";
        return node.description || node.nickname || node.name || "Audio device";
    }

    function streamLabel(stream) {
        if (!stream) return "Application";
        if (stream.nickname) return stream.nickname;
        if (stream.description) return stream.description;
        const name = String(stream.name || "");
        return name !== "" ? name.charAt(0).toUpperCase() + name.slice(1)
            : "Application";
    }

    function streamIcon(stream) {
        if (!stream || !stream.properties) return "audio-x-generic";
        return stream.properties["application.icon-name"] || "audio-x-generic";
    }

    function setSink(node) {
        if (node) Pipewire.preferredDefaultAudioSink = node;
    }

    function setSource(node) {
        if (node) Pipewire.preferredDefaultAudioSource = node;
    }

    function cycleSink(delta) {
        const list = root.sinks;
        if (list.length === 0) return;
        var index = list.indexOf(Pipewire.defaultAudioSink);
        if (index < 0) index = 0;
        root.setSink(list[(index + delta + list.length) % list.length]);
    }

    function cycleSource(delta) {
        const list = root.sources;
        if (list.length === 0) return;
        var index = list.indexOf(Pipewire.defaultAudioSource);
        if (index < 0) index = 0;
        root.setSource(list[(index + delta + list.length) % list.length]);
    }

    function setStreamVolume(stream, value) {
        if (stream && stream.audio)
            stream.audio.volume = Math.max(0, Math.min(1, value));
    }

    function toggleStreamMute(stream) {
        if (stream && stream.audio) stream.audio.muted = !stream.audio.muted;
    }

    readonly property string sinkLabel: root.label(Pipewire.defaultAudioSink)
    readonly property string sourceLabel: root.label(Pipewire.defaultAudioSource)

    IpcHandler {
        target: "audio"
        function info(): string {
            return JSON.stringify({
                sinks: root.sinks.map(root.label),
                sources: root.sources.map(root.label),
                streams: root.streams.map(root.streamLabel)
            });
        }
    }
}
