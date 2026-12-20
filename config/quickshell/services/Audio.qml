import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.core
import "../lib/audio_state.js" as AudioState
pragma Singleton

Singleton {
    id: root

    property string previousSinkName: ""
    property string previousSourceName: ""
    property bool _stateLoaded: false
    property bool _restoring: false
    property var _savedState: AudioState.emptyState()
    property var _restoredSinks: ({})
    property var _restoredSources: ({})
    property bool _wpctlSyncSink: false
    property bool _wpctlSyncSource: false

    readonly property var nodes: Pipewire.nodes.values.reduce((acc, node) => {
        if (!node.isStream) {
            if (node.isSink)
                acc.sinks.push(node);
            else if (node.audio)
                acc.sources.push(node);
        }
        return acc;
    }, {
        "sources": [],
        "sinks": []
    })
    readonly property var sinks: nodes.sinks
    readonly property var sources: nodes.sources
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool muted: !!(sink && sink.audio && sink.audio.muted)
    readonly property real volume: (sink && sink.audio && sink.audio.volume !== undefined && isFinite(sink.audio.volume)) ? sink.audio.volume : 0
    readonly property bool sourceMuted: !!(source && source.audio && source.audio.muted)
    readonly property real sourceVolume: (source && source.audio && source.audio.volume !== undefined && isFinite(source.audio.volume)) ? source.audio.volume : 0
    readonly property real _incrementStep: {
        let raw = (Config.settings && Config.settings.misc && Config.settings.misc.audioIncrement !== undefined) ? Config.settings.misc.audioIncrement : 5;
        return raw > 1 ? (raw / 100) : raw;
    }

    function _queueSave(kind, node, vol, isMuted) {
        if (!root._stateLoaded || root._restoring || !node || !node.ready || !AudioState.isPersistableNode(node.name))
            return ;
        root._savedState = AudioState.recordNodeState(root._savedState, kind, node.name, vol, isMuted);
        saveTimer.restart();
    }

    function _syncWpctl(target, vol, isMuted) {
        if (!isFinite(vol))
            return ;
        const clamped = AudioState.clampVolume(vol).toFixed(3);
        const muteArg = isMuted ? "1" : "0";
        Quickshell.execDetached(["sh", "-c",
            'if command -v wpctl >/dev/null 2>&1; then wpctl set-volume "$1" "$2" >/dev/null 2>&1 || true; wpctl set-mute "$1" "$3" >/dev/null 2>&1 || true; fi',
            "audio-wpctl-sync", target, clamped, muteArg]);
    }

    function _tryRestoreNode(node, kind, restoredMap, wpctlTarget) {
        if (!root._stateLoaded || !node || !node.ready || !node.audio || !AudioState.isPersistableNode(node.name))
            return ;
        const target = AudioState.resolveRestoreTarget(root._savedState, restoredMap, kind, node.name);
        if (!target) {
            root._queueSave(kind, node, node.audio.volume, !!node.audio.muted);
            return ;
        }
        root._restoring = true;
        restoreGuardTimer.restart();
        node.audio.volume = target.volume;
        node.audio.muted = target.muted;
        root._syncWpctl(wpctlTarget, target.volume, target.muted);
    }

    function _tryRestoreActiveDevices() {
        root._tryRestoreNode(root.sink, "sinks", root._restoredSinks, "@DEFAULT_AUDIO_SINK@");
        root._tryRestoreNode(root.source, "sources", root._restoredSources, "@DEFAULT_AUDIO_SOURCE@");
    }

    function setVolume(newVolume) {
        if (sink && sink.ready && sink.audio) {
            const clamped = Math.max(0, Math.min(1, newVolume));
            sink.audio.muted = false;
            sink.audio.volume = clamped;
            root._wpctlSyncSink = true;
            wpctlSyncTimer.restart();
            root._queueSave("sinks", sink, clamped, false);
        }
    }

    function setMuted(isMuted) {
        if (sink && sink.ready && sink.audio) {
            sink.audio.muted = !!isMuted;
            root._wpctlSyncSink = true;
            wpctlSyncTimer.restart();
            root._queueSave("sinks", sink, sink.audio.volume, !!isMuted);
        }
    }

    function toggleMute() {
        setMuted(!muted);
    }

    function incrementVolume(amount) {
        let step = amount ? (amount > 1 ? (amount / 100) : amount) : root._incrementStep;
        setVolume(volume + step);
    }

    function decrementVolume(amount) {
        let step = amount ? (amount > 1 ? (amount / 100) : amount) : root._incrementStep;
        setVolume(volume - step);
    }

    function setSourceVolume(newVolume) {
        if (source && source.ready && source.audio) {
            const clamped = Math.max(0, Math.min(1, newVolume));
            source.audio.muted = false;
            source.audio.volume = clamped;
            root._wpctlSyncSource = true;
            wpctlSyncTimer.restart();
            root._queueSave("sources", source, clamped, false);
        }
    }

    function setSourceMuted(isMuted) {
        if (source && source.ready && source.audio) {
            source.audio.muted = !!isMuted;
            root._wpctlSyncSource = true;
            wpctlSyncTimer.restart();
            root._queueSave("sources", source, source.audio.volume, !!isMuted);
        }
    }

    function incrementSourceVolume(amount) {
        let step = amount ? (amount > 1 ? (amount / 100) : amount) : root._incrementStep;
        setSourceVolume(sourceVolume + step);
    }

    function decrementSourceVolume(amount) {
        let step = amount ? (amount > 1 ? (amount / 100) : amount) : root._incrementStep;
        setSourceVolume(sourceVolume - step);
    }

    function setAudioSink(newSink) {
        Pipewire.preferredDefaultAudioSink = newSink;
    }

    function setAudioSource(newSource) {
        Pipewire.preferredDefaultAudioSource = newSource;
    }

    onVolumeChanged: {
        if (sink && sink.ready && sink.audio)
            root._queueSave("sinks", sink, volume, muted);
    }

    onMutedChanged: {
        if (sink && sink.ready && sink.audio)
            root._queueSave("sinks", sink, volume, muted);
    }

    onSourceVolumeChanged: {
        if (source && source.ready && source.audio)
            root._queueSave("sources", source, sourceVolume, sourceMuted);
    }

    onSourceMutedChanged: {
        if (source && source.ready && source.audio)
            root._queueSave("sources", source, sourceVolume, sourceMuted);
    }

    onSinkChanged: {
        root._tryRestoreActiveDevices();
        if (!sink || !sink.ready)
            return ;

        const newSinkName = sink.description || sink.name || qsTr("Unknown Device");
        if (previousSinkName && previousSinkName !== newSinkName)
            Quickshell.execDetached(["notify-send", "Audio output changed", `Now using: ${newSinkName}`]);

        previousSinkName = newSinkName;
    }

    onSourceChanged: {
        root._tryRestoreActiveDevices();
        if (!source || !source.ready)
            return ;

        const newSourceName = source.description || source.name || qsTr("Unknown Device");
        if (previousSourceName && previousSourceName !== newSourceName)
            Quickshell.execDetached(["notify-send", "Audio input changed", `Now using: ${newSourceName}`]);

        previousSourceName = newSourceName;
    }

    Component.onCompleted: {
        previousSinkName = (sink && (sink.description || sink.name)) ? (sink.description || sink.name) : qsTr("Unknown Device");
        previousSourceName = (source && (source.description || source.name)) ? (source.description || source.name) : qsTr("Unknown Device");
    }

    Connections {
        target: root.sink
        function onReadyChanged() {
            if (root.sink && root.sink.ready)
                root._tryRestoreActiveDevices();
        }
    }

    Connections {
        target: root.source
        function onReadyChanged() {
            if (root.source && root.source.ready)
                root._tryRestoreActiveDevices();
        }
    }

    FileView {
        id: stateFileView

        path: Directories.audioStatePath
        watchChanges: false
        onLoaded: {
            root._savedState = AudioState.parseState(stateFileView.text());
            root._stateLoaded = true;
            Qt.callLater(root._tryRestoreActiveDevices);
        }
        onLoadFailed: {
            root._savedState = AudioState.emptyState();
            root._stateLoaded = true;
            Qt.callLater(root._tryRestoreActiveDevices);
        }
    }

    Timer {
        id: restoreGuardTimer

        interval: 300
        repeat: false
        onTriggered: {
            root._restoring = false;
        }
    }

    Timer {
        id: wpctlSyncTimer

        interval: 200
        repeat: false
        onTriggered: {
            if (root._wpctlSyncSink && root.sink && root.sink.ready && root.sink.audio) {
                root._wpctlSyncSink = false;
                root._syncWpctl("@DEFAULT_AUDIO_SINK@", root.sink.audio.volume, !!root.sink.audio.muted);
            }
            if (root._wpctlSyncSource && root.source && root.source.ready && root.source.audio) {
                root._wpctlSyncSource = false;
                root._syncWpctl("@DEFAULT_AUDIO_SOURCE@", root.source.audio.volume, !!root.source.audio.muted);
            }
        }
    }

    Timer {
        id: saveTimer

        interval: 300
        repeat: false
        onTriggered: {
            const payload = AudioState.serializeState(root._savedState);
            const dir = Directories.stateDir;
            const target = Directories.audioStatePath;
            Quickshell.execDetached(["sh", "-c",
                'mkdir -p "$1" && tmp="$2.tmp.$$" && printf "%s" "$3" > "$tmp" && mv -f "$tmp" "$2"',
                "audio-state-save", dir, target, payload]);
        }
    }

    PwObjectTracker {
        objects: [sink, source]
    }
}
