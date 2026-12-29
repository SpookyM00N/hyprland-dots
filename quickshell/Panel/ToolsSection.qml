import QtQuick
import QtQuick.Effects
import Quickshell
import ".."
import "../Bar"
import "../Components"
import "Tools"

// The tools section of the panel. Two rows, each with one raised medium extended FAB
// followed by two raised medium FABs. Extended FABs show an icon and label;
// medium FABs show their icon only.
PanelSection {
	id: tools
	radius: Theme.radius + 4

	// Idle inhibitor, owned by the shell and passed in by the panel
	required property var idle
	required property var brightness

	// Asks the panel to hide and then take a screenshot, so the panel is not in the picture
	signal screenshotRequested()

	// Audio state. This is its own instance; PipeWire keeps it in step with the bar's.
	Audio {
		id: audio
	}

	// Reading mode, through hyprsunset
	Reading {
		id: reading
	}

	// Whether a button's action is currently on
	function isOn(action) {
		switch (action) {
		case "idle": return idle.active;
		case "speaker": return !!audio.sink && audio.sinkMuted;
		case "mic": return !!audio.source && audio.sourceMuted;
		case "reading": return reading.active;
		default: return false;
		}
	}

	// The icon a button shows: the speaker and mic icons change with the mute state
	function iconOf(modelData) {
		if (modelData.action === "speaker") return audio.sinkMuted ? "\udb81\udd81" : "\udb81\udd7e";
		if (modelData.action === "mic") return audio.sourceMuted ? "\uF131" : "\uF130";
		return modelData.icon;
	}

	// Opens btop, or htop if btop is missing, in the terminal. If one is already running,
	// notifies instead of opening another. Notifies too if neither is installed.
	readonly property string taskScript: "if pgrep -x btop >/dev/null || pgrep -x htop >/dev/null; then notify-send Tasks 'Already open'; "
		+ "elif command -v btop >/dev/null 2>&1; then exec ${TERMINAL:-kitty} -e btop; "
		+ "elif command -v htop >/dev/null 2>&1; then exec ${TERMINAL:-kitty} -e htop; "
		+ "else notify-send Tasks 'Install btop or htop'; fi"

	// Runs a button's action when it is clicked
	function activate(action) {
		switch (action) {
		case "idle": idle.toggle(); break;
		case "speaker": audio.toggleSinkMute(); break;
		case "mic": audio.toggleSourceMute(); break;
		case "reading": reading.toggle(); break;
		case "tasks": Quickshell.execDetached(["sh", "-c", tools.taskScript]); break;
		case "screenshot": tools.screenshotRequested(); break;
		}
	}

	// Medium FAB face size, and the shadow padding around each button
	readonly property int fabSize: 60
	readonly property int shadowPad: 3

	// Width of the extended FAB: the section's content width, less the two medium FABs
	// and the padding of all three buttons. The section's content width is its width less 20.
	readonly property real extendedWidth: tools.width - 20 - 2 * (fabSize + 2 * shadowPad) - 2 * shadowPad

	// The rows. The first button in each row is the medium extended FAB, which shows its
	// icon and label. The medium FABs show their icon only.
	readonly property var rows: [
		[ { icon: "\udb80\udd76", label: "Idle-Inhibitor", extended: true, action: "idle" }, { icon: "\udb81\udd7e", action: "speaker" }, { icon: "\uF130", action: "mic" } ],
		[ { icon: "\udb80\ude08", label: "Reading-Mode", extended: true, action: "reading" }, { icon: "\udb83\ude51", action: "screenshot" }, { icon: "\uec19", action: "tasks" } ]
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
			readonly property string label: modelData.label ?? ""
			readonly property real faceWidth: extended ? tools.extendedWidth : tools.fabSize
			readonly property int faceHeight: tools.fabSize

			width: faceWidth + 2 * tools.shadowPad
			height: faceHeight + 2 * tools.shadowPad

			// The shadow is drawn on this item's layer. The padding gives it room to show,
			// so the blur is kept small enough to fit inside it. A wider blur is cut off
			// at the edge of the layer and shows as a hard line.
			layer.enabled: true
			layer.smooth: true
			layer.effect: MultiEffect {
				shadowEnabled: true
				shadowColor: "#000000"
				shadowOpacity: 0.4
				blurMax: 8
				shadowBlur: 0.6
				shadowVerticalOffset: 2
			}

			Rectangle {
				id: face
				anchors.centerIn: parent
				width: button.faceWidth
				height: button.faceHeight
				radius: Theme.radius
				color: button.checked ? Theme.accent : Theme.translucent(Theme.secondaryContainer)
				scale: area.pressed ? 0.96 : 1

				Behavior on color {
					ColorAnimation { duration: 150 }
				}

				Behavior on scale {
					NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
				}

				// State layer: a light overlay that appears on hover and deepens on press
				Rectangle {
					anchors.fill: parent
					radius: parent.radius
					color: button.checked ? Theme.accentText : Theme.secondaryContainerText
					opacity: area.pressed ? 0.16 : (area.containsMouse ? 0.08 : 0)

					Behavior on opacity {
						NumberAnimation { duration: 100 }
					}
				}

				// Medium FAB: icon only, centred
				Text {
					anchors.centerIn: parent
					visible: !button.extended
					text: button.shownIcon
					color: button.checked ? Theme.accentText : Theme.secondaryContainerText
					font.family: Theme.font
					font.pixelSize: 28
					renderType: Text.QtRendering

					Behavior on color {
						ColorAnimation { duration: 150 }
					}
				}

				// Medium extended FAB: icon and label side by side, centred
				Row {
					anchors.centerIn: parent
					width: implicitWidth
					height: implicitHeight
					spacing: 12
					visible: button.extended

					// Fixed icon slot, so every icon takes the same space and sits on the same centre
					Item {
						width: 28
						height: 28
						anchors.verticalCenter: parent.verticalCenter

						Text {
							anchors.centerIn: parent
							text: button.shownIcon
							color: button.checked ? Theme.accentText : Theme.secondaryContainerText
							font.family: Theme.font
							font.pixelSize: 24
							renderType: Text.QtRendering

							Behavior on color {
								ColorAnimation { duration: 150 }
							}
						}
					}

					Text {
						anchors.verticalCenter: parent.verticalCenter
						text: button.label
						color: button.checked ? Theme.accentText : Theme.secondaryContainerText
						font.family: Theme.font
						font.pixelSize: 18
						font.weight: Font.Medium
						renderType: Text.QtRendering
						textFormat: Text.PlainText

						Behavior on color {
							ColorAnimation { duration: 150 }
						}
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

	// Brightness icon, to the left of the slider. It sits in a fixed slot, so the slider doesn't
	// shift when the icon changes, and it is inset by the same padding as the buttons' faces.
	Item {
		id: brightnessIcon
		x: tools.shadowPad
		y: brightnessSlider.y + (brightnessSlider.height - height) / 2
		width: 28
		height: 28

		// The thermometer replaces the brightness icon while reading mode is on
		Text {
			anchors.centerIn: parent
			text: reading.active ? "\uF2C9" : "\uf522"
			color: Theme.accent
			font.family: Theme.font
			font.pixelSize: 24
			renderType: Text.QtRendering
		}
	}

	// The slider's level
	Text {
		anchors.right: parent.right
		anchors.rightMargin: tools.shadowPad
		anchors.verticalCenter: brightnessSlider.verticalCenter
		text: Math.round(brightnessSlider.value * 100) + "%"
		color: Theme.textMuted
		font.family: Theme.font
		font.pixelSize: Theme.fontSize
	}

	// Brightness slider, below the rows. Styled after the Material 3 expressive slider:
	// two rounded tracks with a thin tall handle between them and a gap on each side, and a
	// stop dot at the end. Its edges line up with the buttons' faces above.
	// Dragging or scrolling sets the screen brightness, which is saved and restored on restart.
	Item {
		id: brightnessSlider
		y: rowsColumn.y + rowsColumn.height + 12
		x: brightnessIcon.x + brightnessIcon.width + 12
		width: parent.width - x - tools.shadowPad - 46
		height: handleHeight

		// Value from 0 to 1: brightness normally, colour temperature while reading mode is on
		readonly property real value: reading.active ? reading.position : brightness.value

		readonly property int trackHeight: 30
		readonly property int handleWidth: 4
		readonly property int handleHeight: 40
		readonly property int gap: 4
		readonly property real travel: width - handleWidth

		// Corner radii: rounded at the outer ends, nearly square where a track meets the handle
		readonly property real outerRadius: trackHeight / 5
		readonly property real innerRadius: 2

		// Handle position. It glides when the value jumps (switching between brightness and
		// colour temperature, or a scroll step), but follows the pointer exactly while dragging.
		property real handleX: travel * value

		Behavior on handleX {
			enabled: !sliderArea.pressed
			NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
		}

		// Sets the slider to a value from 0 to 1
		function setValue(v) {
			const p = Math.max(0, Math.min(1, v));
			if (reading.active) reading.setPosition(p);
			else brightness.value = p;
		}

		// Moves the handle to a horizontal position within the slider
		function setFromX(mouseX) {
			setValue((mouseX - handleWidth / 2) / travel);
		}

		// Active track: from the left end up to the gap before the handle
		Rectangle {
			x: 0
			y: (brightnessSlider.height - height) / 2
			width: Math.max(0, brightnessSlider.handleX - brightnessSlider.gap)
			height: brightnessSlider.trackHeight
			visible: width > 0
			color: Theme.accent
			topLeftRadius: brightnessSlider.outerRadius
			bottomLeftRadius: brightnessSlider.outerRadius
			topRightRadius: brightnessSlider.innerRadius
			bottomRightRadius: brightnessSlider.innerRadius
		}

		// Inactive track: from the gap after the handle to the right end
		Rectangle {
			id: inactiveTrack
			x: brightnessSlider.handleX + brightnessSlider.handleWidth + brightnessSlider.gap
			y: (brightnessSlider.height - height) / 2
			width: Math.max(0, brightnessSlider.width - x)
			height: brightnessSlider.trackHeight
			visible: width > 0
			color: Theme.secondaryContainer
			topLeftRadius: brightnessSlider.innerRadius
			bottomLeftRadius: brightnessSlider.innerRadius
			topRightRadius: brightnessSlider.outerRadius
			bottomRightRadius: brightnessSlider.outerRadius

			// Stop dot at the far end, hidden when the track is too short to hold it
			Rectangle {
				visible: parent.width >= 20
				x: parent.width - width - 6
				y: (parent.height - height) / 2
				width: 4
				height: 4
				radius: 2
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
			color: Theme.accent
		}

		MouseArea {
			id: sliderArea
			anchors.fill: parent
			preventStealing: true
			onPressed: (mouse) => brightnessSlider.setFromX(mouse.x)
			onPositionChanged: (mouse) => {
				if (pressed) brightnessSlider.setFromX(mouse.x);
			}
			onWheel: (wheel) => brightnessSlider.setValue(brightnessSlider.value + (wheel.angleDelta.y > 0 ? 0.03 : -0.03))
		}
	}
}
