import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common

// Popup stack in the top-right corner. Each toast is a NotificationCard that
// manages its own animation and timing; this file only tracks which exist.
PanelWindow {
	id: popups

	WlrLayershell.namespace : "quickshell:notifcard"
	// Set from shell.qml
	required property var service

	// Live notification objects, keyed by id. Kept out of the model so that
	// changing the list never rebuilds the cards that are already showing.
	property var live: ({})

	readonly property int cardWidth: 360
	// Cards slide out through this strip, so they leave from the true screen edge
	readonly property int edgeGap: Theme.gap

	// ── Window ────────────────────────────────────────────────────────────
	// The window is always mapped and always full height, and it never resizes
	// when toasts come and go. A window that appears or changes size at the
	// same moment a card starts moving swallows the start of the animation.
	// Input is limited to the cards through `mask`, so the empty area stays
	// click-through.
	anchors {
		top: true
		bottom: true
		right: true
	}
	margins.top: Theme.gap

	implicitWidth: cardWidth + edgeGap
	color: "transparent"
	exclusiveZone: 0
	mask: Region { item: column }

	// ── Model ─────────────────────────────────────────────────────────────
	// Only the id goes into the model; each card reads its own notification
	ListModel {
		id: toastModel
	}

	function show(notification) {
		const known = notification.id in live;
		live[notification.id] = notification;
		if (!known) toastModel.append({ notifId: notification.id });
	}

	function hide(id) {
		delete live[id];
		for (let i = 0; i < toastModel.count; ++i) {
			if (toastModel.get(i).notifId === id) {
				toastModel.remove(i);
				break;
			}
		}
	}

	Connections {
		target: popups.service
		function onReceived(notification) {
			popups.show(notification);
		}
	}

	// ── View ──────────────────────────────────────────────────────────────
	Column {
		id: column
		width: popups.cardWidth
		spacing: 6

		// Remaining cards glide up when one leaves instead of jumping
		move: Transition {
			NumberAnimation {
				properties: "y"
				duration: 200
				easing.type: Easing.BezierSpline
				easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
			}
		}

		Repeater {
			model: toastModel

			delegate: NotificationCard {
				required property int notifId

				width: popups.cardWidth
				notification: popups.live[notifId]
				service: popups.service
				slideDistance: popups.cardWidth + popups.edgeGap

				// Remove after this handler returns, since the card is destroyed with its row
				onFinished: {
					const id = notifId;
					Qt.callLater(() => popups.hide(id));
				}
			}
		}
	}
}
