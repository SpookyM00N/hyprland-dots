import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Wayland
import qs.Bar
import qs.Common

// On-screen display for volume, brightness and media. Keybinds are Hyprland global shortcuts
// registered as osd:<name>: each one changes the value and shows the result. Volume uses the
// same Audio service as the bar.
// Brightness uses the shared Brightness object, so the panel's slider stays in step.
// Media shows the active player's track and whether it is playing.
PanelWindow {
	id: osd

	WlrLayershell.namespace: "quickshell:osd"
	// Overlay sits above fullscreen windows, so the OSD is never hidden behind them
	WlrLayershell.layer: WlrLayer.Overlay

	// The shared brightness object, set from shell.qml
	required property var brightness

	// What the display shows: "volume", "brightness" or "media"
	property string kind: ""
	property string glyph: ""
	property string label: ""
	property real level: 0
	property bool showBar: false

	// True while the volume display is showing a muted output
	property bool muted: false
	property bool shown: false

	// Material Symbols codepoints
	readonly property string glyphVolumeUp: "\udb81\udd7e"
	readonly property string glyphVolumeOff: "\udb81\udd81"
	readonly property string glyphBrightness: "\uf522"
	readonly property string glyphPlay: "\uf04b"
	readonly property string glyphPause: "\uf04c"
	readonly property string glyphPrevious: "\uf048"
	readonly property string glyphNext: "\uf051"
	readonly property string symbolFont: "CaskaydiaCove Nerd Font Propo ExtraBold"
	// The skip icon to show until the track change arrives; empty when none is pending
	property string skipGlyph: ""

	// The audio service, the same one the bar uses
	AudioButton {
		id: audio
	}

	anchors {
		bottom: true
	}
	margins {
		bottom: 170
	}

	implicitWidth: osd.showBar ? 260 : 340
	implicitHeight: 64
	color: "transparent"
	exclusiveZone: 0
	visible: body.opacity > 0

	// Shows the display with the given content, and restarts its hide timer
	function present(newGlyph, newLabel, newLevel, newShowBar) {
		glyph = newGlyph;
		label = newLabel;
		level = newLevel;
		showBar = newShowBar;
		shown = true;
		hideTimer.restart();
	}

	Timer {
		id: hideTimer
		interval: 1600
		onTriggered: osd.shown = false
	}

	// Media changes arrive a moment after a command, so the display waits briefly before reading them
	Timer {
		id: mediaRefresh
		interval: 250
		onTriggered: osd.showMedia()
	}

	// Refreshes the volume display when the sink changes while it is showing
	Connections {
		target: audio
		function onSinkVolumeChanged() {
			if (osd.shown && osd.kind === "volume") osd.showVolume();
		}
		function onSinkMutedChanged() {
			if (osd.shown && osd.kind === "volume") osd.showVolume();
		}
	}

	// Volume
	function volumeUp() {
		audio.adjustSink(0.05);
		showVolume();
	}

	function volumeDown() {
		audio.adjustSink(-0.05);
		showVolume();
	}

	function volumeMute() {
		audio.toggleSinkMute();
		showVolume();
	}

	function showVolume() {
		kind = "volume";
		if (!audio.sink) {
			present(glyphVolumeOff, "No output device", 0, false);
			return;
		}

		const pct = Math.round(audio.sinkVolume * 100);
		muted = audio.sinkMuted;
		if (audio.sinkMuted) {
			present(glyphVolumeOff, "Muted", audio.sinkVolume, true);
		} else {
			present(pct === 0 ? glyphVolumeOff : glyphVolumeUp, "Volume " + pct + "%", audio.sinkVolume, true);
		}
	}

	// Brightness
	function brightnessUp() {
		brightness.value = Math.min(1, brightness.value + 0.05);
		showBrightness();
	}

	function brightnessDown() {
		brightness.value = Math.max(0, brightness.value - 0.05);
		showBrightness();
	}

	function showBrightness() {
		kind = "brightness";
		muted = false;
		const pct = Math.round(brightness.value * 100);
		present(glyphBrightness, "Brightness " + pct + "%", brightness.value, true);
	}

	// Media
	function activePlayer() {
		const players = Mpris.players.values;
		return players.find(p => p.isPlaying) ?? players[0] ?? null;
	}

	function mediaPlayPause() {
		const p = activePlayer();
		if (!p) return showNoMedia();
		p.togglePlaying();
		mediaRefresh.restart();
	}

	function mediaNext() {
		const p = activePlayer();
		if (!p) return showNoMedia();
		skipGlyph = glyphNext;
		p.next();
		mediaRefresh.restart();
	}

	function mediaPrevious() {
		const p = activePlayer();
		if (!p) return showNoMedia();
		skipGlyph = glyphPrevious;
		p.previous();
		mediaRefresh.restart();
	}

	function showNoMedia() {
		kind = "media";
		present(glyphPlay, "No media player", 0, false);
	}

	function showMedia() {
		const p = activePlayer();
		if (!p) return showNoMedia();

		kind = "media";
		const title = p.trackTitle || "Unknown title";
		const icon = skipGlyph !== "" ? skipGlyph : (p.isPlaying ? glyphPlay : glyphPause);
		skipGlyph = "";
		present(icon, title, 0, false);
	}

	// Hyprland global shortcuts. Bind them with: global, osd:<name>
	GlobalShortcut {
		appid: "osd"
		name: "volume-up"
		description: "Volume up"
		onPressed: osd.volumeUp()
	}

	GlobalShortcut {
		appid: "osd"
		name: "volume-down"
		description: "Volume down"
		onPressed: osd.volumeDown()
	}

	GlobalShortcut {
		appid: "osd"
		name: "volume-mute"
		description: "Toggle mute"
		onPressed: osd.volumeMute()
	}

	GlobalShortcut {
		appid: "osd"
		name: "brightness-up"
		description: "Brightness up"
		onPressed: osd.brightnessUp()
	}

	GlobalShortcut {
		appid: "osd"
		name: "brightness-down"
		description: "Brightness down"
		onPressed: osd.brightnessDown()
	}

	GlobalShortcut {
		appid: "osd"
		name: "media-play-pause"
		description: "Play or pause media"
		onPressed: osd.mediaPlayPause()
	}

	GlobalShortcut {
		appid: "osd"
		name: "media-next"
		description: "Next track"
		onPressed: osd.mediaNext()
	}

	GlobalShortcut {
		appid: "osd"
		name: "media-previous"
		description: "Previous track"
		onPressed: osd.mediaPrevious()
	}

	// The display: an icon on the left and, for volume and brightness, a thick level bar on the right.
	// Media and messages show their text after the icon instead.
	Rectangle {
		id: body
		anchors.fill: parent
		radius: Theme.radius + 6
		color: Theme.baseFill
		border.width: 0
		opacity: osd.shown ? 1 : 0

		Behavior on opacity {
			NumberAnimation { duration: 150 }
		}

		Text {
			id: glyphText
			anchors.left: parent.left
			anchors.leftMargin: 18
			anchors.verticalCenter: parent.verticalCenter
			text: osd.glyph
			color: osd.muted && osd.kind === "volume" ? Theme.textMuted : Theme.accent
			font.family: osd.symbolFont
			font.pixelSize: 26
			renderType: Text.QtRendering
		}

		// Text, for media and messages. Hidden for volume and brightness.
		Text {
			anchors.left: glyphText.right
			anchors.leftMargin: 12
			anchors.right: parent.right
			anchors.rightMargin: 18
			anchors.verticalCenter: parent.verticalCenter
			visible: !osd.showBar
			text: osd.label
			color: Theme.text
			font.family: Theme.font
			font.pixelSize: Theme.fontSize
			elide: Text.ElideRight
			textFormat: Text.PlainText
		}

		// Thick level bar, for volume and brightness. The fill is clipped rather than sized,
		// so its rounded ends stay round at low values.
		Rectangle {
			id: levelTrack
			visible: osd.showBar
			anchors.left: glyphText.right
			anchors.leftMargin: 14
			anchors.right: parent.right
			anchors.rightMargin: 18
			anchors.verticalCenter: parent.verticalCenter
			height: 8
			radius: height / 2
			color: Theme.containerHighest

			Item {
				width: levelTrack.width * Math.max(0, Math.min(1, osd.level))
				height: levelTrack.height
				clip: true

				Rectangle {
					width: levelTrack.width
					height: levelTrack.height
					radius: height / 2
					color: osd.muted ? Theme.outline : Theme.accent

					Behavior on color {
						ColorAnimation { duration: 150 }
					}
				}
			}
		}
	}
}
