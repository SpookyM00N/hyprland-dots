import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."
import "../Components"
// The notifications panel. Draws its three sections: profile, tools and notifications.
// Each section lives in its own file in this folder.
PanelWindow {
	id: panel
	WlrLayershell.namespace: "quickshell:notifications"

	property bool open: false
	required property var notifications
	required property var idle
	required property var brightness

	// Space left free below the panel, in bar heights
	readonly property int bottomReserve: 5 * Theme.barHeight
	readonly property int panelHeight: (screen ? screen.height : 1080) - Theme.barHeight - bottomReserve

	// 0 = hidden, 1 = fully open. It is animated, so opening and closing can interrupt each
	// other and always continue from wherever the panel currently is, instead of jumping.
	property real progress: open && ready ? 1 : 0

	// The window is mapped a little after `open` turns true. Animating straight away would
	// play most of the unroll before anything is on screen, so wait for the window first.
	property bool ready: false

	Timer {
		interval: 50
		running: panel.open && panel.backingWindowVisible && !panel.ready
		onTriggered: panel.ready = true
	}

	onShownChanged: if (!shown) ready = false

	Behavior on progress {
		NumberAnimation {
			duration: panel.open ? 400 : 260
			// Even start and finish, so the downward travel is easy to see
			easing.type: Easing.InOutCubic
		}
	}

	// The window exists while it is open or still animating
	readonly property bool shown: open || progress > 0

	// Set when the screenshot button was pressed: the screenshot starts once the panel is gone
	property bool screenshotPending: false

	// Emitted once the close animation has finished
	signal closeFinished()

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

	onProgressChanged: {
		if (progress === 0 && !open) closeFinished();
	}

	onCloseFinished: {
		if (screenshotPending) {
			screenshotPending = false;
			// A short wait, so the compositor has dropped the panel before the capture
			screenshotTimer.start();
		}
	}

	Timer {
		id: screenshotTimer
		interval: 60
		onTriggered: Quickshell.execDetached(["hyprshot", "-zm", "region"])
	}

	Item {
		id: body
		width: panel.implicitWidth
		// Unrolls downward from the bar, and rolls back up into it
		height: Math.round(panel.panelHeight * panel.progress)

		// Follows the unrolled height, so the bottom edge and border travel with it
		Rectangle {
			anchors.fill: parent
			radius: Theme.radius + 4
			color: Theme.base
			border.color: Theme.accent
			border.width: 1
		}

		// Window onto the contents, which stay still while it opens over them
		Item {
			x: 10
			y: 10
			width: body.width - 20
			height: Math.max(0, body.height - 20)
			clip: panel.progress < 1

			ColumnLayout {
				width: parent.width
				// Always full height, so the sections don't squash during the animation
				height: panel.panelHeight - 20
				spacing: 8

				ProfileSection {
					Layout.fillWidth: true
				}

				ToolsSection {
					idle: panel.idle
					brightness: panel.brightness
					onScreenshotRequested: {
						panel.screenshotPending = true;
						panel.open = false;
					}
					Layout.fillWidth: true
				}

				NotificationsSection {
					notifications: panel.notifications
					Layout.fillWidth: true
					Layout.fillHeight: true
				}
			}
		}
	}
}
