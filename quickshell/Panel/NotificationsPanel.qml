import QtQuick
import Quickshell
import ".."

PanelWindow {
	id: panel

	property bool open: false
	readonly property int panelHeight: 300
	property real slideY: -panelHeight

	//True while panel is shown and is sliding up.
	property bool shown: false

	anchors  {
		top: true
		right: true
	}

	margins {
		top: Theme.gap
		right: Theme.gap
	}

	implicitWidth: 380
	implicitHeight: panelHeight
	color: "transparent"
	exclusiveZone: 0
	visible: shown

	onOpenChanged: {
		if (open) {
			slideY = -Theme.gap;
			shown = true;
			slideOut.stop();
			slideIn.start();
		}
		else {
			slideIn.stop();
			slideOut.start();
		}
	}

	Item {
		anchors.fill: parent
		clip: true

		Rectangle {
			x: 0
			y: panel.slideY
			width: panel.implicitWidth
			height: panel.panelHeight
			radius: Theme.radius + 4
			color: Theme.base
			border.color: Theme.accent
			border.width: 1
		}
	}

	NumberAnimation {
		id: slideIn
		target: panel
		property: "slideY"
		to: 0
		duration: 220
		easing.type: Easing.OutCubic
	}

	NumberAnimation {
		id: slideOut
		target: panel
		property: "slideY"
		to: -panel.implicitHeight
		duration: 380
		easing.type: Easing.InCubic
		onFinished: panel.shown = false
	}
}
