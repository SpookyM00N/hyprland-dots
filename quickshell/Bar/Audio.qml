import QtQuick
import Quickshell.Services.Pipewire
import ".."
// Data-only service: default output (sink) and input (source) through PipeWire,
// which also serves PulseAudio clients via pipewire-pulse.
Item {
	id: root

	readonly property var sink: Pipewire.defaultAudioSink
	readonly property var source: Pipewire.defaultAudioSource

	// Volumes are linear 0..1; muted is a bool
	readonly property real sinkVolume: (root.sink && root.sink.audio) ? root.sink.audio.volume : 0
	readonly property bool sinkMuted: (root.sink && root.sink.audio) ? root.sink.audio.muted : false
	readonly property real sourceVolume: (root.source && root.source.audio) ? root.source.audio.volume : 0
	readonly property bool sourceMuted: (root.source && root.source.audio) ? root.source.audio.muted : false

	// Binds the default nodes so their audio properties are live
	PwObjectTracker {
		objects: [root.sink, root.source].filter(n => n !== null)
	}

	function adjust(node, delta) {
		if (!node || !node.audio) return;
		node.audio.volume = Math.max(0, Math.min(1, node.audio.volume + delta));
	}

	function adjustSink(delta) {
		adjust(root.sink, delta);
	}

	function adjustSource(delta) {
		adjust(root.source, delta);
	}
}
