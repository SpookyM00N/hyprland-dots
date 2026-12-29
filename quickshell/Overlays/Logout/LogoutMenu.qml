import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Common

// The logout menu: a dimming overlay below the bar, with a centred panel that slides up from
// the bottom edge. The actions form a Material carousel where the focused item is widest.
// Arrows, Tab, the wheel and hovering move the focus. Enter, Space, a click or the action's
// letter runs it.
// Actions marked `confirm` must be activated twice.
PanelWindow {
	id: menu

	WlrLayershell.namespace: "quickshell:Logout"

	// ---- State ----

	// Opened and closed from the owner
	property bool open: false

	// True while the menu is on screen, including while it slides back down
	readonly property bool shown: open || progress > 0

	// 0 = tucked below the screen, 1 = fully shown
	property real progress: open ? 1 : 0

	property int currentIndex: middleIndex

	// The action waiting for its second activation, or -1
	property int armedIndex: -1

	// ---- Actions, left to right ----

	readonly property var actions: [
		{
			icon: "\uf456",
			label: "Lock",
			key: "L",
			confirm: false,
			command: ["sh", "-c", "pidof hyprlock || hyprlock"]
		},
		{
			icon: "\udb80\udf43",
			label: "Logout",
			key: "E",
			confirm: true,
			// uwsm sessions have to be stopped through uwsm
			command: ["sh", "-c", "if uwsm check is-active >/dev/null 2>&1; then uwsm stop; else hyprctl dispatch 'hl.dsp.exit()'; fi"]
		},
		{
			icon: "\u23fb",
			label: "Shutdown",
			key: "S",
			confirm: true,
			command: ["systemctl", "poweroff"]
		},
		{
			icon: "\uead2",
			label: "Restart",
			key: "R",
			confirm: true,
			command: ["systemctl", "reboot"]
		},
		{
			icon: "\uf28c",
			label: "Suspend",
			key: "U",
			confirm: false,
			command: ["systemctl", "suspend"]
		}
	]

	// ---- Sizes ----

	readonly property int focusedWidth: 300
	readonly property int nearWidth: 180
	readonly property int farBaseWidth: 104
	readonly property int itemSpacing: 6
	readonly property int carouselHeight: 210
	readonly property int carouselInset: 10
	readonly property int sectionMargin: 10

	readonly property int middleIndex: Math.floor(actions.length / 2)

	// The widest the row gets at any focus, so the panel never changes size
	readonly property int carouselWidth: Math.max(...actions.map((action, focus) => naturalWidthAt(focus)))

	// Items beside the focus (one at either end, two elsewhere), and the rest
	readonly property int nearCount: (currentIndex > 0 ? 1 : 0) + (currentIndex < actions.length - 1 ? 1 : 0)
	readonly property int farCount: actions.length - 1 - nearCount

	// Far items share the leftover width, so the row always fills the panel
	readonly property real farWidth: (carouselWidth - itemSpacing * (actions.length - 1)
		- focusedWidth - nearCount * nearWidth) / farCount

	readonly property int panelWidth: carouselWidth + 2 * (sectionMargin + carouselInset)
	readonly property int panelHeight: carouselHeight + 4 * sectionMargin

	// ---- Functions ----

	// Row width with the focus on `focus`, using the unstretched item widths
	function naturalWidthAt(focus) {
		let total = itemSpacing * (actions.length - 1);
		for (let i = 0; i < actions.length; i++) {
			const distance = Math.abs(i - focus);
			total += distance === 0 ? focusedWidth : (distance === 1 ? nearWidth : farBaseWidth);
		}
		return total;
	}

	function widthFor(distance) {
		return distance === 0 ? focusedWidth : (distance === 1 ? nearWidth : farWidth);
	}

	function focusAt(index) {
		// Wraps around at both ends
		currentIndex = (index % actions.length + actions.length) % actions.length;
	}

	function confirmText(label) {
		if (activity.running)
			return "Checking…";
		if (activity.warnings.length > 0)
			return label + " anyway?";
		return "Confirm " + label.toLowerCase() + "?";
	}

	function activate(index) {
		if (!open)
			return;

		focusAt(index);

		const action = actions[index];
		if (action.confirm && armedIndex !== index) {
			armedIndex = index;
			// The result from opening the menu may be out of date by now
			if (Date.now() - activity.checkedAt > 5000)
				activity.start();
			return;
		}

		// Don't let a quick second press skip the activity check
		if (action.confirm && activity.running)
			return;

		open = false;
		Quickshell.execDetached(action.command);
	}

	// ---- Window ----

	anchors {
		top: true
		bottom: true
		left: true
		right: true
	}

	// Leaves the bar clear
	margins.top: Theme.gap

	color: "transparent"
	exclusiveZone: 0
	visible: shown

	WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

	// Moving the focus or closing the menu cancels a pending confirmation
	onCurrentIndexChanged: armedIndex = -1
	onOpenChanged: {
		armedIndex = -1;
		if (open)
			activity.start();
	}

	onShownChanged: {
		if (shown) {
			currentIndex = middleIndex;
			Qt.callLater(() => keys.forceActiveFocus());
		}
	}

	Behavior on progress {
		NumberAnimation {
			duration: 300
			easing.type: menu.open ? Easing.OutCubic : Easing.InCubic
		}
	}

	ActivityCheck {
		id: activity
	}

	// Hyprland global shortcut. Bind it in the Hyprland config, for example:
	//   hl.bind("SUPER + SHIFT + E", hl.dsp.global("quickshell:logout"))
	GlobalShortcut {
		name: "logout"
		description: "Toggle the logout menu"
		onPressed: menu.open = !menu.open
	}

	// ---- Contents ----

	Item {
		id: keys
		anchors.fill: parent
		focus: true

		Keys.onPressed: (event) => {
			switch (event.key) {
			case Qt.Key_Left:
			case Qt.Key_Backtab:
				menu.focusAt(menu.currentIndex - 1);
				break;
			case Qt.Key_Right:
			case Qt.Key_Tab:
				menu.focusAt(menu.currentIndex + 1);
				break;
			case Qt.Key_Home:
				menu.focusAt(0);
				break;
			case Qt.Key_End:
				menu.focusAt(menu.actions.length - 1);
				break;
			case Qt.Key_Escape:
				menu.open = false;
				break;
			case Qt.Key_Return:
			case Qt.Key_Enter:
			case Qt.Key_Space:
				// A held key must not confirm by itself
				if (!event.isAutoRepeat)
					menu.activate(menu.currentIndex);
				break;
			default: {
				const letter = event.text.toUpperCase();
				const index = menu.actions.findIndex(action => action.key === letter);
				if (index < 0)
					return;
				if (!event.isAutoRepeat)
					menu.activate(index);
			}
			}
			event.accepted = true;
		}
	}

	// Dimming overlay. Clicking it closes the menu.
	Rectangle {
		anchors.fill: parent
		color: "transparent"
		opacity: 0.5 * menu.progress

		MouseArea {
			anchors.fill: parent
			onClicked: menu.open = false
		}
	}

	Rectangle {
		id: panel
		x: (menu.width - width) / 2
		y: menu.height - (menu.panelHeight + Theme.gap) * menu.progress
		width: menu.panelWidth
		height: menu.panelHeight
		radius: Theme.radius * 6
		color: Theme.baseFill
		border.color: Theme.outlineVariant
		border.width: 0.5

		// Keeps clicks from reaching the overlay, and scrolls the focus
		MouseArea {
			anchors.fill: parent
			onWheel: (wheel) => menu.focusAt(menu.currentIndex + (wheel.angleDelta.y < 0 ? 1 : -1))
		}

		PanelSection {
			anchors.fill: parent
			anchors.margins: menu.sectionMargin
			radius: Theme.radius * 6

			Row {
				anchors.horizontalCenter: parent.horizontalCenter
				height: menu.carouselHeight
				spacing: menu.itemSpacing

				Repeater {
					model: menu.actions

					delegate: LogoutItem {
						required property var modelData
						required property int index

						readonly property int distance: Math.abs(index - menu.currentIndex)

						width: menu.widthFor(distance)
						height: menu.carouselHeight
						focused: distance === 0
						armed: menu.armedIndex === index
						icon: modelData.icon
						hotkey: modelData.key
						label: menu.armedIndex === index ? menu.confirmText(modelData.label) : modelData.label

						onHovered: menu.focusAt(index)
						onActivated: menu.activate(index)
					}
				}
			}
		}
	}

	// What would be interrupted, shown above the panel while waiting for confirmation
	Rectangle {
		visible: menu.armedIndex >= 0 && activity.warnings.length > 0
		anchors.horizontalCenter: panel.horizontalCenter
		anchors.bottom: panel.top
		anchors.bottomMargin: Theme.gap
		width: warningText.implicitWidth + 32
		height: warningText.implicitHeight + 20
		radius: Theme.radius + 4
		color: Theme.dangerContainer
		border.color: Theme.danger
		border.width: 1

		Text {
			id: warningText
			anchors.centerIn: parent
			horizontalAlignment: Text.AlignHCenter
			text: activity.warnings.join("\n")
			color: Theme.dangerContainerText
			font.family: Theme.font
			font.pixelSize: Theme.fontSize
			textFormat: Text.PlainText
		}
	}
}
