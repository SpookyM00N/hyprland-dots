import QtQuick
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.Common

// Media controls for the bar: a play/pause button, the track title, and the app
// playing it underneath in a faded colour. Always shown, even with nothing to play.
Row {
	id: media

	property int textWidth: 200 // fixed, so long and short titles take the same space

	// Visualizer: one bar height (0 to 100) per bar
	readonly property int barCount: 24
	property var levels: []

	// The player that is playing; otherwise the first one, so it can be resumed
	// playerctld only mirrors other players, so it is left out
	readonly property var players: Mpris.players.values.filter(p => !p.dbusName.endsWith(".playerctld"))
	readonly property var player: players.find(p => p.isPlaying) ?? players[0] ?? null

	spacing: 8

	// cava runs only while something is playing and prints one line per frame: "12;40;7;..."
	// Its config is passed on stdin, so there is no extra file to install
	Process {
		running: media.player?.isPlaying ?? false
		command: ["sh", "-c", `exec cava -p /dev/stdin <<EOF
[general]
bars = ${media.barCount}
framerate = 30
[output]
method = raw
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 100
channels = stereo
EOF`]
		stdout: SplitParser {
			onRead: line => media.levels = line.split(";").slice(0, media.barCount).map(Number)
		}
		onRunningChanged: if (!running) media.levels = []
	}

	Rectangle {
		anchors.verticalCenter: parent.verticalCenter
		width: 26
		height: 26
		radius: width / 2
		opacity: media.player ? 1 : 0.5 // dimmed when there is nothing to control
		color: Qt.alpha(Theme.text, buttonArea.containsMouse ? 0.16 : 0.08)

		Text {
			anchors.centerIn: parent
			text: media.player?.isPlaying ? "\uf04c" : "\uf04b"
			color: Theme.accent
			font.family: Theme.font
			font.pixelSize: 11
		}

		MouseArea {
			id: buttonArea
			anchors.fill: parent
			hoverEnabled: true
			enabled: media.player?.canTogglePlaying ?? false
			cursorShape: Qt.PointingHandCursor
			onClicked: media.player.togglePlaying()
		}
	}

	// Title and app name, with the visualizer behind them
	Item {
		id: display
		anchors.verticalCenter: parent.verticalCenter
		width: media.textWidth
		height: 32

		// Bars first, so the text is drawn on top. Each has a fixed x, so none shift sideways
		Repeater {
			model: media.barCount

			Rectangle {
				required property int index
				readonly property real slot: display.width / media.barCount

				x: index * slot + 1
				width: slot - 2
				anchors.bottom: parent.bottom
				height: display.height * Math.min(100, media.levels[index] ?? 0) / 100
				radius: 1
				color: Qt.alpha(Theme.accent, 0.3) // faint, so the text stays readable

				Behavior on height {
					NumberAnimation { duration: 60 }
				}
			}
		}

		Column {
			id: labels
			width: parent.width
			anchors.verticalCenter: parent.verticalCenter

			Text {
				width: parent.width
				text: !media.player ? "No Media Playing" : media.player.trackTitle || "Unknown title"
				color: Theme.text
				font.family: Theme.font
				font.pixelSize: Theme.fontSize - 1
				elide: Text.ElideRight
				maximumLineCount: 1
				textFormat: Text.PlainText
			}

			Text {
				visible: media.player !== null // no empty second line
				width: parent.width
				text: media.player?.identity ?? ""
				color: Theme.text
				opacity: 0.55
				font.family: Theme.font
				font.pixelSize: Theme.fontSize - 3
				elide: Text.ElideRight
				textFormat: Text.PlainText
			}
		}
	}
}
