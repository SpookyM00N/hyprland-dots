import QtQuick
import QtQuick.Effects
import Quickshell
import ".."
import "../Bar"
import "Tools"

// The tools section of the panel. Two rows, each with one raised medium extended FAB
// followed by two raised medium FABs. Extended FABs show an icon and label;
// medium FABs show their icon only.
PanelSection {
	id: tools
	radius: Theme.radius * 4

	// Idle inhibitor, owned by the shell and passed in by the panel
	required property var idle

	// Audio service, the same one the bar uses
	Audio {
		id: audio
	}

	// Reading mode, through hyprsunset
	Reading {
		id: reading
	}

	// Screen brightness, driven by the slider below and saved between restarts
	Brightness {
		id: brightness
	}

	// Whether a button's action is currently on
	function isOn(action) {
		return (action === "idle" && idle.active) || (action === "speaker" && audio.sinkMuted) || (action === "mic" && audio.sourceMuted) || (action === "reading" && reading.active);
	}

	// The icon a button shows: the speaker icon changes with the mute state
	function iconOf(modelData) {
		if (modelData.action === "speaker") return audio.sinkMuted ? "\udb81\udd7e" : "\udb81\udd81";
		if (modelData.action === "mic") return audio.sourceMuted ? "\uF130" : "\uF131";
		return modelData.icon;
	}

	// Opens btop, or htop if btop is missing, in the terminal. If one is already running,
	// notifies instead of opening another. Notifies too if neither is installed.
	readonly property string taskScript: "if pgrep -x btop >/dev/null || pgrep -x htop >/dev/null; then notify-send Tasks 'Already open'; "
		+ "elif command -v btop >/dev/null 2>&1; then exec ${TERMINAL:-kitty} -e btop; "
		+ "elif command -v htop >/dev/null 2>&1; then exec ${TERMINAL:-kitty} -e htop; "
		+ "else notify-send Tasks 'Install btop or htop'; fi"

	// Asks the panel to hide before a screenshot, so it is not in the picture
	signal hideRequested()

	// Waits for the panel's 380ms slide-out to finish, then starts the screenshot
	Timer {
		id: screenshotTimer
		interval: 420
		onTriggered: Quickshell.execDetached(["hyprshot", "-zm", "region"])
	}

	// Runs a button's action when it is clicked
	function activate(action) {
		if (action === "idle") idle.toggle();
		else if (action === "speaker") audio.toggleSinkMute();
		else if (action === "mic") audio.toggleSourceMute();
		else if (action === "reading") reading.toggle();
		else if (action === "tasks") Quickshell.execDetached(["sh", "-c", tools.taskScript]);
		else if (action === "screenshot") {
			tools.hideRequested();
			screenshotTimer.restart();
		}
	}

	// Medium FAB face size, and the shadow padding around each button
	readonly property int fabSize: 60
	readonly property int shadowPad: 3

	// Width of the extended FAB: the section's content width, less the two medium FABs
	// and the padding of all three buttons. The section's content width is its width less 20.
	readonly property real extendedWidth: tools.width - 20 - 2 * (fabSize + 2 * shadowPad) - 2 * shadowPad

	// The rows. The first button in each row is the medium extended FAB, which shows its label.
	// The medium FABs show their icon only.
	readonly property var rows: [
		[ { icon: "\udb80\udd76" + " " + "Idle-Inhibitor", extended: true, action: "idle" }, { icon: "\udb81\udd7e", action: "speaker" }, { icon: "\uF130", action: "mic" } ],
		[ { icon: "\udb80\ude08 Reading-Mode", extended: true, action: "reading" }, { icon: "\udb83\ude51", action: "screenshot" }, { icon: "\uec19", action: "tasks" } ]
	]

	// One button: a medium FAB, or a medium extended FAB when extended is true
	Component {
		id: fab

		Item {
			id: button
			required property var modelData

			readonly property bool extended: modelData.extended === true
			readonly property bool checked: tools.isOn(modelData.action)
			readonly property string shownIcon: tools.iconOf(modelData)
			readonly property real faceWidth: extended ? tools.extendedWidth : tools.fabSize
			readonly property int faceHeight: tools.fabSize

			width: faceWidth + 2 * tools.shadowPad
			height: faceHeight + 2 * tools.shadowPad

			// The shadow is drawn on this item's layer. The padding gives it room to show.
			layer.enabled: true
			layer.effect: MultiEffect {
				shadowEnabled: true
				shadowColor: "#000000"
				shadowOpacity: 0.4
				shadowBlur: 0.8
				shadowVerticalOffset: 2
			}

			Rectangle {
				id: face
				anchors.centerIn: parent
				width: button.faceWidth
				height: button.faceHeight
				radius: 14
				color: button.checked ? Theme.accent : Theme.base

				// State layer: a light overlay that appears on hover and deepens on press
				Rectangle {
					anchors.fill: parent
					radius: parent.radius
					color: Theme.accent
					opacity: area.pressed ? 0.16 : (area.containsMouse ? 0.08 : 0)
				}

				// Medium FAB: icon only, centred
				Text {
					anchors.centerIn: parent
					visible: !button.extended
					text: button.shownIcon
					color: button.checked ? Theme.base : Theme.accent
					font.family: Theme.font
					font.pixelSize: 28
					renderType: Text.NativeRendering
				}

				// Medium extended FAB: icon and label side by side, centred
				Row {
					anchors.centerIn: parent
					width: implicitWidth
					height: implicitHeight
					spacing: 10
					visible: button.extended

					Text {
						text: button.shownIcon
						color: button.checked ? Theme.base : Theme.accent
						font.family: Theme.font
						font.pixelSize: 20
						renderType: Text.NativeRendering
					}
				}

				MouseArea {
					id: area
					anchors.fill: parent
					hoverEnabled: true
					onClicked: tools.activate(button.modelData.action)
				}
			}
		}
	}

	// The two rows, centred in the section
	Column {
		id: rowsColumn
		width: parent.width

		Repeater {
			model: tools.rows

			delegate: Item {
				id: rowItem
				required property var modelData
				width: parent.width
				height: buttonRow.height

				Row {
					id: buttonRow
					x: (rowItem.width - width) / 2
					width: implicitWidth
					height: implicitHeight
					spacing: 0

					Repeater {
						model: rowItem.modelData
						delegate: fab
					}
				}
			}
		}
	}

	// Brightness icon, to the left of the slider
	Text {
		id: brightnessIcon
		x: 0
		y: brightnessSlider.y + (brightnessSlider.height - height) / 2
		text: reading.active ? "\uF2C9" : "\uF185"
		color: Theme.accent
		font.family: Theme.font
		font.pixelSize: 22
		renderType: Text.NativeRendering
	}

	// Brightness slider, below the rows. Styled after the Material 3 expressive slider:
	// a rounded track, a thin tall handle with a gap on each side, and a stop dot at the end.
	// Dragging sets the screen brightness, which is saved and restored on restart.
	Item {
		id: brightnessSlider
		y: rowsColumn.y + rowsColumn.height + 12
		x: brightnessIcon.width + 12
		width: parent.width - x
		height: handleHeight

		// Value from 0 to 1: brightness normally, colour temperature while reading mode is on
		readonly property real value: reading.active ? reading.position : brightness.value

		readonly property int trackHeight: 30
		readonly property int handleWidth: 4
		readonly property int handleHeight: 40
		readonly property int gap: 4
		readonly property real travel: width - handleWidth
		readonly property real handleX: travel * value

		// Moves the handle to a horizontal position within the slider
		function setFromX(mouseX) {
			const p = Math.max(0, Math.min(1, (mouseX - handleWidth / 2) / travel));
			if (reading.active) reading.setPosition(p);
			else brightness.value = p;
		}

		// Inactive track: the full length, so both ends are always rounded
		Rectangle {
			id: inactiveTrack
			x: 0
			y: (brightnessSlider.height - height) / 2
			width: brightnessSlider.width
			height: brightnessSlider.trackHeight
			radius: height / 4
			color: Theme.capsule

			// Stop dot at the far end
			Rectangle {
				visible: brightnessSlider.value < 1
				x: parent.width - width - 6
				y: (parent.height - height) / 2
				width: 4
				height: 4
				radius: 2
				color: Theme.text
			}
		}

		// Active track: a clip up to the handle, with a full-length rounded fill inside.
		// The clip cuts the inner end square, and the fill's rounding is never reduced,
		// so the track stays round at 0 and 100.
		Item {
			id: activeClip
			x: 0
			y: (brightnessSlider.height - height) / 2
			width: Math.max(0, brightnessSlider.handleX - brightnessSlider.gap)
			height: brightnessSlider.trackHeight
			clip: true

			Rectangle {
				x: 0
				y: 0
				width: brightnessSlider.width
				height: brightnessSlider.trackHeight
				radius: height / 4
				color: Theme.accent
			}
		}

		// Handle
		Rectangle {
			x: brightnessSlider.handleX
			y: (brightnessSlider.height - height) / 2
			width: brightnessSlider.handleWidth
			height: brightnessSlider.handleHeight
			radius: width / 2
			color: Theme.text
		}

		MouseArea {
			anchors.fill: parent
			onPressed: (mouse) => brightnessSlider.setFromX(mouse.x)
			onPositionChanged: (mouse) => {
				if (pressed) brightnessSlider.setFromX(mouse.x);
			}
		}
	}
}
