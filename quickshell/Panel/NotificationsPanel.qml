import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// The notifications panel. Draws its three sections: profile, tools and notifications.
// Each section lives in its own file in this folder.
PanelWindow {
	id: panel

	property bool open: false
	required property var notifications
	required property var idle
	readonly property int panelHeight: (screen ? screen.height : 1080) - Theme.barHeight - 5 * Theme.barHeight
	property real slideY: -panelHeight
	property bool shown: false

	anchors {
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
			shown = true;
			slideOut.stop();
			slideIn.start();
		} else {
			slideIn.stop();
			slideOut.start();
		}
	}

	Item {
		id: body
		x: 0
		y: panel.slideY
		width: panel.implicitWidth
		height: panel.panelHeight

		Rectangle {
			anchors.fill: parent
			radius: Theme.radius + 4
			color: Theme.base
			border.color: Theme.accent
			border.width: 1
		}

		ColumnLayout {
			anchors.fill: parent
			anchors.margins: 10
			spacing: 8

			ProfileSection {
				Layout.fillWidth: true
			}

			ToolsSection {
				idle: panel.idle
				onHideRequested: panel.open = false
				Layout.fillWidth: true
			}

			NotificationsSection {
				notifications: panel.notifications
				Layout.fillWidth: true
				Layout.fillHeight: true
			}
		}
	}

	NumberAnimation {
		id: slideIn
		target: panel
		property: "slideY"
		from: -panel.panelHeight
		to: 0
		duration: 380
		easing.type: Easing.OutCubic
	}

	NumberAnimation {
		id: slideOut
		target: panel
		property: "slideY"
		to: -panel.implicitHeight
		duration: 300
		easing.type: Easing.InCubic
		onFinished: panel.shown = false
	}
}
