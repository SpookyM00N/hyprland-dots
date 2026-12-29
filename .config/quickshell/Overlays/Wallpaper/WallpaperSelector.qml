import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Common

// Material 3 Expressive wallpaper carousel. The wallset script does the applying.
// Arrows, Tab or scroll move; a click brings a preview to the middle; Enter, Apply or a click on
// the middle one applies it; R picks at random; Escape closes.
// Toggled by the global shortcut quickshell:wallpaper.
PanelWindow {
	id: selector

	// Keep these two in step with the script
	readonly property string wallpaperDir: Quickshell.env("HOME") + "/Pictures/Wallpapers/PC_wallpapers"
	readonly property string script: Quickshell.env("HOME") + "/.local/bin/wallset"

	// Sizes. Widths are for the middle preview, its neighbours and the outer pair.
	readonly property var slotWidths: [320, 220, 124, 0] // middle is 16:9
	readonly property int slotGap: 8
	readonly property int previewHeight: 180
	readonly property int panelWidth: 1072
	readonly property int panelHeight: 296
	readonly property int corner: 24

	// Material 3 Expressive spatial motion: a slight overshoot, then settle
	readonly property var springCurve: [0.38, 1.21, 0.22, 1.0, 1.0, 1.0]
	readonly property int springDuration: 380

	property bool open: false
	property var files: []
	property string current: ""
	property int selected: 0
	property bool animate: false // off while the list is being filled
	property int lastStep: 1     // direction and size of the latest move
	property real progress: open ? 1 : 0

	// Wraps around at both ends
	function step(amount) {
		const n = files.length;
		if (n === 0) return;
		lastStep = amount;
		selected = ((selected + amount) % n + n) % n;
	}

	function shuffle() {
		if (files.length < 2) return;
		step(1 + Math.floor(Math.random() * (files.length - 1)));
	}

	// Shortest signed distance from the middle, going either way around
	function offsetOf(index) {
		const n = files.length;
		const half = Math.floor(n / 2);
		return ((index - selected + half) % n + n) % n - half;
	}

	// Width and left edge (from the middle of the carousel) of a whole-numbered slot.
	// Slot 3 has no width and sits at the outer edge.
	function widthAt(slot) {
		return slotWidths[Math.min(Math.abs(slot), 3)];
	}

	function leftAt(slot) {
		const distance = Math.min(Math.abs(slot), 3);
		if (distance === 0) return -slotWidths[0] / 2;
		let edge = slotWidths[0] / 2 + slotGap;
		for (let i = 1; i < distance; i++)
			edge += slotWidths[i] + slotGap;
		return slot > 0 ? edge : -edge - widthAt(slot);
	}

	// The same for a card part of the way between two slots
	function between(position, measure) {
		const low = Math.floor(position);
		const part = position - low;
		return measure(low) * (1 - part) + measure(low + 1) * part;
	}

	function apply(name) {
		if (!name) return;
		Quickshell.execDetached(["bash", script, "-a", name]);
		open = false;
	}

	WlrLayershell.namespace: "quickshell:wallpaper"
	WlrLayershell.layer: WlrLayer.Overlay
	WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

	anchors.bottom: true
	implicitWidth: Math.min(panelWidth, screen ? screen.width - 2 * Theme.gap : panelWidth)
	implicitHeight: panelHeight + Theme.gap
	mask: Region { item: body }
	color: "transparent"
	exclusiveZone: 0
	visible: progress > 0

	onOpenChanged: {
		if (!open) return;
		animate = false;
		lister.running = true;
		Qt.callLater(() => body.forceActiveFocus());
	}

	Behavior on progress {
		NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
	}

	GlobalShortcut {
		name: "wallpaper"
		description: "Toggle the wallpaper selector"
		onPressed: selector.open = !selector.open
	}

	HyprlandFocusGrab {
		windows: [selector]
		active: selector.open && selector.backingWindowVisible
		onCleared: selector.open = false
	}

	// First line: the current wallpaper. The rest: the same list the script uses.
	Process {
		id: lister
		command: ["sh", "-c", "cat \"$1/.current_wall\" 2>/dev/null || echo; find \"$1\" -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' \\) -printf '%f\\n' | sort",
			"sh", selector.wallpaperDir]
		stdout: StdioCollector {
			onStreamFinished: {
				const lines = text.split("\n");
				selector.current = lines.shift();
				selector.files = lines.filter(line => line !== "");
				selector.selected = Math.max(0, selector.files.indexOf(selector.current));
				Qt.callLater(() => selector.animate = true);
			}
		}
	}

	Rectangle {
		id: body
		width: parent.width
		height: selector.panelHeight
		y: selector.height - (height + Theme.gap) * selector.progress
		radius: selector.corner
		color: Theme.baseFill
		border.width: 1
		border.color: Qt.alpha(Theme.accent, 0.4)
		focus: true

		Keys.onPressed: (event) => {
			switch (event.key) {
			case Qt.Key_Left:
			case Qt.Key_Backtab:
				selector.step(-1);
				break;
			case Qt.Key_Right:
			case Qt.Key_Tab:
				selector.step(1);
				break;
			case Qt.Key_Return:
			case Qt.Key_Enter:
				selector.apply(selector.files[selector.selected]);
				break;
			case Qt.Key_R:
				selector.shuffle();
				break;
			case Qt.Key_Escape:
				selector.open = false;
				break;
			default:
				return;
			}
			event.accepted = true;
		}

		MouseArea {
			anchors.fill: parent
			onWheel: (wheel) => selector.step(wheel.angleDelta.y < 0 ? 1 : -1)
		}

		// Header: title and position
		Text {
			x: 20
			y: 14
			text: "Wallpapers"
			color: Theme.text
			font.family: Theme.font
			font.pixelSize: Theme.fontSize + 5
			font.bold: true
		}

		Rectangle {
			anchors.right: parent.right
			anchors.rightMargin: 20
			y: 12
			width: counter.implicitWidth + 20
			height: 28
			radius: 14
			color: Theme.capsule
			visible: selector.files.length > 0

			Text {
				id: counter
				anchors.centerIn: parent
				text: (selector.selected + 1) + " / " + selector.files.length
				color: Theme.text
				font.family: Theme.font
				font.pixelSize: Theme.fontSize
			}
		}

		Item {
			id: carousel
			x: 16
			y: 52
			width: parent.width - 32
			height: selector.previewHeight
			clip: true

			Text {
				anchors.centerIn: parent
				visible: selector.files.length === 0
				text: "No wallpapers found"
				color: Theme.text
				opacity: 0.6
				font.family: Theme.font
				font.pixelSize: Theme.fontSize
			}

			Repeater {
				model: selector.files

				delegate: ClippingRectangle {
					id: card
					required property string modelData
					required property int index

					readonly property int offset: selector.offsetOf(index)
					readonly property bool middle: offset === 0

					// Where the card is now, in slots. Position and width both follow it, so an
					// incoming card grows from the outer edge on either side.
					property real position: 0
					property int lastOffset: 0

					function moveTo(target) {
						const wrapped = Math.abs(target - lastOffset) > selector.files.length / 2;
						lastOffset = target;
						slide.stop();
						if (!selector.animate) {
							position = target;
							return;
						}
						// A card that wraps around enters from the side it is heading away from
						if (wrapped)
							position = Math.max(-3, Math.min(3, target + selector.lastStep));
						slide.from = position;
						slide.to = target;
						slide.start();
					}

					onOffsetChanged: moveTo(offset)
					Component.onCompleted: {
						lastOffset = offset;
						position = offset;
					}

					NumberAnimation {
						id: slide
						target: card
						property: "position"
						duration: selector.springDuration
						easing.type: Easing.BezierSpline
						easing.bezierCurve: selector.springCurve
					}

					x: carousel.width / 2 + selector.between(position, selector.leftAt)
					width: Math.max(0, selector.between(position, selector.widthAt))
					height: carousel.height
					visible: width > 0
					radius: middle ? selector.corner : 20
					color: Theme.capsule

					Behavior on radius {
						NumberAnimation { duration: 200 }
					}

					// Always as wide as the middle slot, so the card reveals more of the
					// picture as it grows instead of rescaling it
					Image {
						anchors.centerIn: parent
						width: selector.slotWidths[0]
						height: parent.height
						// Only previews in or near view are loaded
						source: Math.abs(card.offset) <= 3
							? "file://" + selector.wallpaperDir + "/" + encodeURIComponent(card.modelData) : ""
						sourceSize.width: selector.slotWidths[0] * 2
						fillMode: Image.PreserveAspectCrop
						asynchronous: true
					}

					// State layer
					Rectangle {
						anchors.fill: parent
						color: Theme.text
						opacity: cardArea.pressed ? 0.12 : cardArea.containsMouse && !card.middle ? 0.08 : 0
					}

					// Name chip on the middle preview
					Rectangle {
						x: 10
						y: parent.height - height - 10
						width: Math.min(nameText.implicitWidth + 28, parent.width - 28)
						height: 28
						radius: 14
						color: Theme.base
						opacity: card.middle ? 0.92 : 0
						visible: opacity > 0

						Behavior on opacity {
							NumberAnimation { duration: 180 }
						}

						Text {
							id: nameText
							anchors.centerIn: parent
							width: parent.width - 28
							horizontalAlignment: Text.AlignHCenter
							text: card.modelData.replace(/\.[^.]+$/, "")
								+ (card.modelData === selector.current ? "  \uf00c" : "")
							color: Theme.text
							font.family: Theme.font
							font.pixelSize: Theme.fontSize
							elide: Text.ElideMiddle
							textFormat: Text.PlainText
						}
					}

					MouseArea {
						id: cardArea
						anchors.fill: parent
						hoverEnabled: true
						cursorShape: Qt.PointingHandCursor
						onClicked: {
							if (card.middle)
								selector.apply(card.modelData);
							else
								selector.step(card.offset);
						}
					}
				}
			}
		}

		// Button group. The buttons change shape when pressed.
		Row {
			anchors.horizontalCenter: parent.horizontalCenter
			anchors.bottom: parent.bottom
			anchors.bottomMargin: 12
			spacing: 8

			Repeater {
				model: [
					{ name: "previous", icon: "\uf053", label: "", size: 40 },
					{ name: "shuffle", icon: "\uf074", label: "Shuffle", size: 110 },
					{ name: "apply", icon: "\uf00c", label: "Apply", size: 130 },
					{ name: "next", icon: "\uf054", label: "", size: 40 }
				]

				delegate: Rectangle {
					id: button
					required property var modelData
					readonly property bool primary: modelData.name === "apply"
					readonly property color foreground: primary ? Theme.accentText : Theme.text

					width: modelData.size + (buttonArea.pressed ? 12 : 0)
					height: 40
					radius: buttonArea.pressed ? 10 : 20
					color: primary ? Theme.accent : Theme.capsule

					Behavior on width {
						NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: selector.springCurve }
					}
					Behavior on radius {
						NumberAnimation { duration: 120 }
					}

					Rectangle {
						anchors.fill: parent
						radius: parent.radius
						color: button.foreground
						opacity: buttonArea.pressed ? 0.12 : buttonArea.containsMouse ? 0.08 : 0
					}

					Row {
						anchors.centerIn: parent
						spacing: 10

						Text {
							anchors.verticalCenter: parent.verticalCenter
							text: button.modelData.icon
							color: button.foreground
							font.family: Theme.font
							font.pixelSize: 16
						}

						Text {
							anchors.verticalCenter: parent.verticalCenter
							visible: text !== ""
							text: button.modelData.label
							color: button.foreground
							font.family: Theme.font
							font.pixelSize: Theme.fontSize + 1
							font.weight: Font.Medium
						}
					}

					MouseArea {
						id: buttonArea
						anchors.fill: parent
						hoverEnabled: true
						cursorShape: Qt.PointingHandCursor
						onClicked: {
							if (button.modelData.name === "previous")
								selector.step(-1);
							else if (button.modelData.name === "next")
								selector.step(1);
							else if (button.modelData.name === "shuffle")
								selector.shuffle();
							else
								selector.apply(selector.files[selector.selected]);
						}
					}
				}
			}
		}
	}
}
