import QtQuick
import Quickshell.Wayland

// Keeps the screen awake through Quickshell's native idle inhibitor. The inhibitor is
// attached to a window, which must be always present, so it is owned by the shell.
Item {
	id: root
	width: 0
	height: 0

	// Always-present window the inhibitor is attached to
	required property var window

	// On/off state
	property bool active: false

	function toggle() {
		active = !active;
	}

	IdleInhibitor {
		window: root.window
		enabled: root.active
	}
}
