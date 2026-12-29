pragma Singleton
import QtQuick
import Quickshell
import qs.Common

// Tooltip service for the whole config. Only one tooltip shows at a time. It opens after
// a short delay, or at once if another tooltip was just open. It closes when its owner is
// left or destroyed, or when its window is hidden. Use it through TooltipArea, or call
// show() and hide() directly.
Item {
	id: root
	width: 0
	height: 0

	// Delay before a tooltip opens, in ms
	readonly property int showDelay: 500

	// After a tooltip closes, the next one opens at once for this long, in ms
	readonly property int warmTime: 800

	// The open tooltip: its owner item, the window it is shown in, its text and its anchor point
	property var owner: null
	property var host: null
	property string text: ""
	property real anchorX: 0
	property real anchorY: 0
	property bool open: false

	// A request waiting for the delay
	property var pending: null

	// True for a short time after a tooltip closes
	property bool warm: false

	// Asks for a tooltip on an item, shown in the given window
	function show(hostWindow, item, message) {
		if (message === "" || !hostWindow || !item) return;

		const p = item.mapToItem(null, 0, 0);
		pending = {
			owner: item,
			host: hostWindow,
			text: message,
			x: p.x + item.width / 2,
			y: p.y + item.height
		};

		if (open || warm) commit();
		else showTimer.restart();
	}

	// Closes the tooltip for an item, if that item asked for it
	function hide(item) {
		if (pending && pending.owner === item) {
			showTimer.stop();
			pending = null;
		}
		if (owner === item) close();
	}

	// Closes whatever is showing or waiting
	function dismiss() {
		if (pending) {
			showTimer.stop();
			pending = null;
		}
		if (open) close();
	}

	function commit() {
		showTimer.stop();
		host = pending.host;
		owner = pending.owner;
		text = pending.text;
		anchorX = pending.x;
		anchorY = pending.y;
		pending = null;
		warm = false;
		open = true;
	}

	function close() {
		open = false;
		owner = null;
		host = null;
		warm = true;
		warmTimer.restart();
	}

	Timer {
		id: showTimer
		interval: root.showDelay
		onTriggered: {
			if (root.pending) root.commit();
		}
	}

	Timer {
		id: warmTimer
		interval: root.warmTime
		onTriggered: root.warm = false
	}

	// A tooltip closes if the window it is shown in is hidden
	Connections {
		target: root.host
		function onVisibleChanged() {
			if (root.host && !root.host.visible) root.dismiss();
		}
	}

	PopupWindow {
		id: popup
		visible: root.open
		color: "transparent"
		anchor.window: root.host
		anchor.edges: Edges.Bottom
		anchor.rect: Qt.rect(root.anchorX - bubble.implicitWidth / 2, root.anchorY + 4, 1, 1)
		implicitWidth: bubble.implicitWidth
		implicitHeight: bubble.implicitHeight

		Rectangle {
			id: bubble
			anchors.fill: parent
			implicitWidth: label.implicitWidth + 16
			implicitHeight: label.implicitHeight + 10
			radius: Theme.radius + 2
			color: Theme.capsule
			border.width: 1
			border.color: Theme.accent

			Text {
				id: label
				anchors.centerIn: parent
				text: root.text
				color: Theme.text
				font.family: Theme.font
				font.pixelSize: Theme.fontSize - 1
				textFormat: Text.PlainText
			}
		}
	}
}
