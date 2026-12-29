import QtQuick
import qs.Common

// Material 3 horizontal slider: a thick rounded track, a bar handle with a gap on each side, and a
// stop dot at the end. A speaker symbol sits before it and the percentage after it.
// value runs from 0 to 1. While it is dragged, moved(value) fires with the new position. The slider
// never overwrites value itself, so a binding to value, such as a stream's volume, keeps working.
Item {
	id: slider
	implicitWidth: 200
	implicitHeight: 32

	// The value shown when the slider is not being dragged
	property real value: 0

	// The value shown while dragging
	property real dragValue: 0
	readonly property bool dragging: area.pressed
	readonly property real shown: dragging ? dragValue : value
	readonly property int percent: Math.round(shown * 100)

	signal moved(real value)

	readonly property int trackHeight: 16
	readonly property int handleWidth: dragging ? 2 : 4 // narrows while pressed
	readonly property int handleHeight: 30
	readonly property int handleGap: 5
	readonly property int innerRadius: 2 // track corners next to the handle
	readonly property int iconWidth: 24
	readonly property int percentWidth: 44
	readonly property color inactiveColor: Qt.alpha(Theme.accent, 0.24)

	readonly property real travel: track.width - handleWidth
	readonly property real handleX: travel * Math.max(0, Math.min(1, shown))

	// Moves the handle to a horizontal position within the track, and reports it
	function setFromX(x) {
		const v = Math.max(0, Math.min(1, (x - handleWidth / 2) / travel));
		dragValue = v;
		moved(v);
	}

	// Speaker symbol, changing with the level
	Text {
		id: speaker
		width: slider.iconWidth
		anchors.left: parent.left
		anchors.verticalCenter: parent.verticalCenter
		text: slider.percent === 0 ? "\uf026" : slider.percent < 50 ? "\uf027" : "\uf028"
		color: Theme.accent
		font.family: Theme.font
		font.pixelSize: 16
	}

	Text {
		id: percentLabel
		width: slider.percentWidth
		anchors.right: parent.right
		anchors.verticalCenter: parent.verticalCenter
		horizontalAlignment: Text.AlignRight
		text: slider.percent + "%"
		color: Theme.text
		font.family: Theme.font
		font.pixelSize: Theme.fontSize
	}

	Item {
		id: track
		anchors.left: speaker.right
		anchors.leftMargin: 6
		anchors.right: percentLabel.left
		anchors.rightMargin: 6
		height: parent.height

		// Active track
		Rectangle {
			y: (track.height - height) / 2
			width: Math.max(0, slider.handleX - slider.handleGap)
			height: slider.trackHeight
			topLeftRadius: height / 2
			bottomLeftRadius: height / 2
			topRightRadius: slider.innerRadius
			bottomRightRadius: slider.innerRadius
			color: Theme.accent
		}

		// Inactive track
		Rectangle {
			id: inactive
			x: slider.handleX + slider.handleWidth + slider.handleGap
			y: (track.height - height) / 2
			width: Math.max(0, track.width - x)
			height: slider.trackHeight
			topLeftRadius: slider.innerRadius
			bottomLeftRadius: slider.innerRadius
			topRightRadius: height / 2
			bottomRightRadius: height / 2
			color: slider.inactiveColor

			// Stop indicator
			Rectangle {
				visible: inactive.width > 12
				anchors.right: parent.right
				anchors.rightMargin: 6
				anchors.verticalCenter: parent.verticalCenter
				width: 4
				height: 4
				radius: 2
				color: Theme.accent
			}
		}

		// Handle
		Rectangle {
			x: slider.handleX
			y: (track.height - height) / 2
			width: slider.handleWidth
			height: slider.handleHeight
			radius: width / 2
			color: Theme.accent
		}

		MouseArea {
			id: area
			anchors.fill: parent
			enabled: slider.enabled
			cursorShape: Qt.PointingHandCursor
			preventStealing: true // keeps a drag from scrolling the app list
			onPressed: (mouse) => slider.setFromX(mouse.x)
			onPositionChanged: (mouse) => {
				if (pressed) slider.setFromX(mouse.x);
			}
		}
	}
}
