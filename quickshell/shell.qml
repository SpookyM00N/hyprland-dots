//@ pragma IconTheme Tela-circle-blue-dark
import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.Bar
import qs.Common
import qs.Overlays.Logout
import qs.Overlays.Notifications
import qs.Overlays.Osd
import qs.Overlays.Wallpaper
import qs.Panels.ControlCenter
import qs.Panels.Launcher
import qs.Services


ShellRoot {
	Bar {
		id: bar
		notifications: notifications
		onNotificationsClicked: host.show("notifications")
		onLogoutClicked: logout.open = !logout.open
		onClipboardClicked: host.show("clipboard")
		onAudioClicked: host.show("audio")
	}

	NotificationService {
		id: notifications
		popupsSuppressed: host.open
	}

	NotificationPopups {
		service: notifications
	}

	// One window for the notifications and clipboard panels
	PanelHost {
		id: host
		notifications: notifications
		idle: idle
		brightness: brightness
	}

	LogoutMenu {
		id: logout
	}

	HyprlandFocusGrab {
		windows: [host, bar]
		active: host.open
		onCleared: host.hide()
	}

	PanelWindow {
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

	LauncherPanel {}

	WallpaperSelector {}
}
