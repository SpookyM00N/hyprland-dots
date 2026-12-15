import Quickshell
import Quickshell.Hyprland
import QtQuick

import "Bar"
import "Notifications"
import "Panel"
import "Panel/Tools"

ShellRoot {
	Bar {
		id: bar
		notifications: notifications
		onNotificationsClicked: panel.open = !panel.open
	}

	Notifications {
		id: notifications
		popupsSuppressed: panel.open
	}

	NotificationPopups {
		service: notifications
	}

	NotificationsPanel {
		id: panel
		notifications: notifications
		idle: idle
	}

	HyprlandFocusGrab {
		windows: [panel, bar]
		active: panel.open
		onCleared: panel.open = false
	}

	PanelWindow{
		id: idleAnchor
		anchors {
			bottom: true
			left: true
		}
		implicitWidth: 1
		implicitHeight: 1
		color: "transparent"
	}

	IdleInhibit {
		id: idle
		window: idleAnchor
	}
}
