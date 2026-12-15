import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "../Components"
// The notifications panel. Draws its three sections: profile, tools and notifications.
// Each section lives in its own file in this folder.
PanelWindow {
	id: panel

	property bool open: false
	required property var notifications
	required property var idle

	// Space left free below the panel, in bar heights
	readonly property int bottomReserve: 5 * Theme.barHeight
	readonly property int panelHeight: (screen ? screen.height : 1080) - Theme.barHeight - bottomReserve

	// How far the panel drifts while it fades. Set to panelHeight for a full slide from the bar.
	readonly property int slideOffset: 24

	// 0 = hidden, 1 = fully open. It is animated, so opening and closing can interrupt each
	// other and always continue from wherever the panel currently is, instead of jumping.
	property real progress: open ? 1 : 0

	Behavior on progress {
		NumberAnimation {
			duration: panel.open ? 260 : 180
			easing.type: panel.open ? Easing.OutCubic : Easing.InCubic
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
		height: panel.panelHeight

		// Fade, drift down and grow slightly from the top right corner
		opacity: panel.progress
		y: (1 - panel.progress) * -panel.slideOffset
		scale: 0.97 + 0.03 * panel.progress
		transformOrigin: Item.TopRight

		// Flatten the panel into one texture while it animates, so overlapping parts
		// fade as one surface instead of showing through each other
		layer.enabled: panel.progress > 0 && panel.progress < 1
		layer.smooth: true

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
