import QtQuick
import QtQuick.Layouts
import Quickshell
import "../Components"
import ".."

// The notifications content of the panel. It is drawn inside the shared PanelHost shape,
// which provides the window, the background and the open and close animation.
Item {
	id: panel

	// Set by PanelHost
	required property var host
	required property var notifications
	required property var idle
	required property var brightness

	// Set when the screenshot button was pressed: the screenshot starts once the panel is gone
	property bool screenshotPending: false

	height: host.notificationsHeight

	Connections {
		target: panel.host

		function onCloseFinished() {
			if (!panel.screenshotPending)
				return;
			panel.screenshotPending = false;
			// A short wait, so the compositor has dropped the panel before the capture
			screenshotTimer.start();
		}
	}

	Timer {
		id: screenshotTimer
		interval: 60
		onTriggered: Quickshell.execDetached(["hyprshot", "-zm", "region"])
	}

	// The sections, inset by 10px from the shape's edges. They keep their full height while the
	// shape unrolls, so they don't squash.
	ColumnLayout {
		anchors.fill: parent
		anchors.margins: 10
		spacing: 8

		ProfileSection {
			Layout.fillWidth: true
		}

		ToolsSection {
			idle: panel.idle
			brightness: panel.brightness
			Layout.fillWidth: true

			onScreenshotRequested: {
				panel.screenshotPending = true;
				panel.host.hide();
			}
		}

		NotificationsSection {
			notifications: panel.notifications
			Layout.fillWidth: true
			Layout.fillHeight: true
		}
	}
}
