import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Common
import qs.Panels.Audio
import qs.Panels.Clipboard
import qs.Panels.ControlCenter
// One window for the notifications, clipboard and audio panels. Only one is open at a time. Switching
// between them morphs a single shared shape: its height animates to the new panel's height, and
// the contents cross-fade.
//
// Open it with toggle("notifications") or toggle("clipboard"), or with the global shortcuts
// below. Opening the panel that is already
// open closes it, and Escape or hide() closes it too.
PanelWindow {
	id: host

	// ---- Inputs, passed through to the notifications panel ----

	required property var notifications
	required property var idle
	required property var brightness

	// ---- State ----

	// The panel showing now: "notifications", "clipboard", or "" when none
	property string panel: ""

	// True while a panel is open
	property bool open: false

	// 0 = hidden, 1 = fully open
	property real progress: open && ready ? 1 : 0

	// The window is mapped a moment after `open` turns true. Waiting for it means the unroll
	// is seen, instead of starting before anything is on screen.
	property bool ready: false

	// True while the window exists: open, or still closing
	readonly property bool shown: open || progress > 0

	// Emitted once the close animation has finished
	signal closeFinished()

	// ---- Sizes and timing ----

	readonly property int panelWidth: 380

	// The audio panel is wider and taller than the others. The shared shape morphs to it.
	readonly property int audioWidth: 600
	readonly property int audioHeight: 440

	// The notifications panel fills the screen height less six bar heights, to leave room for
	// the bar and the space below the panel
	readonly property int notificationsHeight: (screen ? screen.height : 1080) - 6 * Theme.barHeight

	readonly property int openDuration: 400
	readonly property int closeDuration: 260
	readonly property int morphDuration: 300
	readonly property int fadeDuration: 200

	// ---- Functions ----

	// The height the shared shape takes for a panel
	function heightFor(name) {
		return name === "clipboard" ? clipboardContent.height
			: name === "audio" ? audioHeight
			: notificationsHeight;
	}

	// The width the shared shape takes for a panel
	function widthFor(name) {
		return name === "audio" ? audioWidth : panelWidth;
	}

	// Opens a panel, or closes it if it is already the one open
	function toggle(name) {
		if (open && panel === name)
			open = false;
		else
			openPanel(name);
	}

	// Opens a panel, or switches to it if another one is open
	function openPanel(name) {
		panel = name;
		open = true;
	}

	function hide() {
		open = false;
	}

	// Same as toggle(). Kept for callers that use the old name.
	function show(name) {
		toggle(name);
	}

	// Puts the keyboard focus where the open panel wants it
	function focusPanel() {
		if (panel === "clipboard")
			clipboardContent.focusSearch();
		else
			keys.forceActiveFocus();
	}

	// ---- Window ----

	WlrLayershell.namespace: "quickshell:panel"
	WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

	anchors {
		top: true
		right: true
	}

	margins {
		top: Theme.gap
		right: Theme.gap
	}

	implicitWidth: Math.max(panelWidth, audioWidth)
	implicitHeight: Math.max(notificationsHeight, clipboardContent.height, audioHeight)
	color: "transparent"
	exclusiveZone: 0
	visible: shown

	// Only the shape takes mouse input. The rest of the window lets clicks through to what is below.
	mask: Region {
		item: body
	}

	onOpenChanged: if (open) Qt.callLater(focusPanel)
	onPanelChanged: if (open) Qt.callLater(focusPanel)

	onShownChanged: {
		if (shown)
			return;
		ready = false;
		closeFinished();
	}

	Timer {
		interval: 50
		running: host.open && host.backingWindowVisible && !host.ready
		onTriggered: host.ready = true
	}

	Behavior on progress {
		NumberAnimation {
			duration: host.open ? host.openDuration : host.closeDuration
			easing.type: Easing.InOutCubic
		}
	}

	// The shared shape's height. It animates when the panel changes while the window is
	// showing, and jumps otherwise.
	property real shapeHeight: heightFor(panel)

	// The shared shape's width. It morphs the same way as the height.
	property real shapeWidth: widthFor(panel)

	Behavior on shapeWidth {
		enabled: host.shown

		NumberAnimation {
			duration: host.morphDuration
			easing.type: Easing.InOutCubic
		}
	}

	Behavior on shapeHeight {
		enabled: host.shown

		NumberAnimation {
			duration: host.morphDuration
			easing.type: Easing.InOutCubic
		}
	}

	// ---- Keybinds ----
	// Hyprland global shortcuts. Bind them in the Hyprland config, for example:
	//   hl.bind("SUPER + V", hl.dsp.global("quickshell:clipboard"))
	//   hl.bind("SUPER + N", hl.dsp.global("quickshell:notifications"))
	// Each one toggles its panel, and opening one while the other is open switches to it.

	GlobalShortcut {
		name: "clipboard"
		description: "Toggle the clipboard panel"
		onPressed: host.toggle("clipboard")
	}

	GlobalShortcut {
		name: "notifications"
		description: "Toggle the notifications panel"
		onPressed: host.toggle("notifications")
	}

	// ---- Contents ----

	// Escape closes the panel when nothing else has the focus
	Item {
		id: keys
		anchors.fill: parent
		focus: true

		Keys.onEscapePressed: host.hide()
	}

	// The shared shape: unrolls from the bar, with the panels inside it
	Item {
		id: body
		width: host.shapeWidth
		x: host.width - host.shapeWidth
		height: Math.round(host.shapeHeight * host.progress)
		clip: true

		Rectangle {
			anchors.fill: parent
			radius: Theme.radius + 4
			color: Theme.baseFill
			border.color: Theme.accent
			border.width: 1
		}

		ControlCenter {
			id: notificationsContent
			width: body.width
			host: host
			notifications: host.notifications
			idle: host.idle
			brightness: host.brightness
			enabled: host.panel === "notifications"
			opacity: enabled ? 1 : 0
			visible: enabled || opacity > 0

			Behavior on opacity {
				NumberAnimation { duration: host.fadeDuration }
			}
		}

		AudioPanel {
			id: audioContent
			width: body.width
			host: host
			enabled: host.panel === "audio"
			opacity: enabled ? 1 : 0
			visible: enabled || opacity > 0

			Behavior on opacity {
				NumberAnimation { duration: host.fadeDuration }
			}
		}

		ClipboardPanel {
			id: clipboardContent
			width: body.width
			host: host
			enabled: host.panel === "clipboard"
			opacity: enabled ? 1 : 0
			visible: enabled || opacity > 0

			Behavior on opacity {
				NumberAnimation { duration: host.fadeDuration }
			}
		}
	}
}
