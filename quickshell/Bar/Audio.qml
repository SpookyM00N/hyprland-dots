import QtQuick
import Quickshell.Services.Pipewire

// Audio state and controls for the panel: the output that is actually playing, and the
// default input. Volume goes from 0 to 1. Everything is read from PipeWire, so several
// instances of this file always agree with each other.
Item {
	id: root

	width: 0
	height: 0

	readonly property PwNode defaultSink: Pipewire.defaultAudioSink

	// The sink a playback stream is linked to, so the widget controls what you
	// actually hear. Falls back to the default sink when nothing is playing.
	readonly property PwNode sink: findActiveSink()
	readonly property PwNode source: Pipewire.defaultAudioSource

	function findActiveSink() {
		for (const link of Pipewire.links.values) {
			const from = link.source;
			const to = link.target;
			if (from && from.isStream && !from.isSink && to && to.isSink) return to;
		}
		return root.defaultSink;
	}

	// PipeWire only exposes volume and mute for tracked objects, so track the
	// sinks, the source and the links used to find the active sink.
	PwObjectTracker {
		objects: [root.sink, root.source].concat(Pipewire.links.values).filter(o => o)
	}

	readonly property real sinkVolume: root.sink?.audio?.volume ?? 0
	readonly property bool sinkMuted: root.sink?.audio?.muted ?? true

	readonly property real sourceVolume: root.source?.audio?.volume ?? 0
	readonly property bool sourceMuted: root.source?.audio?.muted ?? true

	// The input is enabled when a source exists and is not muted
	readonly property bool sourceEnabled: root.source?.audio ? !root.source.audio.muted : false

	function clamp(v) {
		return Math.max(0, Math.min(1, v));
	}

	function adjustSink(delta) {
		if (!root.sink?.audio) return;
		root.sink.audio.volume = clamp(root.sink.audio.volume + delta);
	}

	function adjustSource(delta) {
		if (!root.source?.audio) return;
		root.source.audio.volume = clamp(root.source.audio.volume + delta);
	}

	function toggleSinkMute() {
		if (root.sink?.audio) root.sink.audio.muted = !root.sink.audio.muted;
	}

	function toggleSourceMute() {
		if (root.source?.audio) root.source.audio.muted = !root.source.audio.muted;
	}
}
