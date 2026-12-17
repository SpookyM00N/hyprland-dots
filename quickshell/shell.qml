import Quickshell
import Quickshell.Hyprland
import QtQuick

import "Bar"
import "Notifications"
import "Panel"
import "Panel/Tools"
import "Osd"
import "Logout"

ShellRoot {
	Bar {
		id: bar
		notifications: notifications
		onNotificationsClicked: panel.open = !panel.open
		onLogoutClicked: logout.open = !logout.open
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
		brightness:brightness
	}

	LogoutMenu {
		id: logout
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

	Brightness {
		id: brightness
	}

	Osd {
		brightness: brightness
	}
}
