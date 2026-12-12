import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import ".."

PanelWindow {
	id: popups

	// Set from shell.qml
	required property var service

	// Live notification objects, keyed by id. Kept out of the model so that
	// changing the list never rebuilds the cards that are already showing.
	property var live: ({})

	// How long each popup stays on screen, in ms
	readonly property int popupDuration: 5000

	// Icon or image size; the icon column is a quarter of the popup width
	readonly property int iconSize: 48

	// Only the id goes into the model; each row updates independently
	ListModel {
		id: toastModel
	}

	function show(notification) {
		live[notification.id] = notification;
		toastModel.append({ notifId: notification.id });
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

	// The freedesktop "default" action is what a click on the notification means
	function defaultActionOf(n) {
		return Array.from(n.actions).find(a => a.identifier === "default") ?? null;
	}

	// Every action except the default one, which is shown as buttons
	function otherActionsOf(n) {
		return Array.from(n.actions).filter(a => a.identifier !== "default");
	}

	// Notification image first (website logo), then the app icon, then a generic icon
	function iconSourceOf(n) {
		if (n.image) return n.image;
		if (n.appIcon && n.appIcon.startsWith("/")) return "file://" + n.appIcon;
		if (n.appIcon) {
			const path = Quickshell.iconPath(n.appIcon, true);
			if (path) return path;
		}
		return Quickshell.iconPath("dialog-information", true);
	}

	// Sits just below the bar
	anchors {
		top: true
		right: true
	}
	margins {
		top: Theme.gap
		right: Theme.gap
	}

	implicitWidth: 360
	implicitHeight: column.implicitHeight
	color: "transparent"
	exclusiveZone: 0
	visible: toastModel.count > 0

	Connections {
		target: popups.service
		function onReceived(notification) {
			popups.show(notification);
		}
	}

	Column {
		id: column
		width: popups.implicitWidth
		spacing: 8

		Repeater {
			model: toastModel

			delegate: Item {
				id: slot
				required property int notifId

				// The live notification for this row
				readonly property var n: popups.live[notifId]

				width: popups.implicitWidth
				height: card.height

				// The app closed its own notification while the popup was still up
				Connections {
					target: slot.n
					function onClosed(reason) {
						// Already leaving because of a click or action: nothing more to do
						if (slideOut.running) return;
						const id = slot.notifId;
						// Expired and closed-by-app both count as expired; a plain dismiss does not
						if (reason !== NotificationCloseReason.Dismissed) popups.service.addExpired(slot.n, true);
						// Remove the row after this handler finishes, since it is destroyed with the row
						Qt.callLater(() => popups.hide(id));
					}
				}

				Rectangle {
					id: card
					width: slot.width
					implicitHeight: Math.max(content.implicitHeight, popups.iconSize) + 20
					height: implicitHeight
					radius: Theme.radius + 4
					color: Theme.base
					border.color: Theme.capsule
					border.width: 1

					// Suppression turned on (the panel opened): end this popup now.
					// It goes to the panel list through the normal expiry path.
					Connections {
						target: popups.service
						function onSuppressPopupsChanged() {
							if (popups.service.popupsSuppressed && !slideOut.running) card.expire();
						}
					}

					// Slides in from the right edge when created
					transform: Translate {
						id: slide
						x: card.width
					}

					NumberAnimation {
						id: slideIn
						target: slide
						property: "x"
						from: card.width
						to: 0
						duration: 250
						easing.type: Easing.OutCubic
					}

					// Start after a short delay, so the window has appeared before the slide begins
					Timer {
						interval: 80
						running: true
						onTriggered: slideIn.start()
					}

					// Slides out to the right, then removes the row
					NumberAnimation {
						id: slideOut
						target: slide
						property: "x"
						to: card.width
						duration: 200
						easing.type: Easing.InCubic
						onFinished: {
							if (card.expired) popups.service.addExpired(slot.n, false);
							popups.hide(slot.notifId);
						}
					}

					// True only when the popup timed out; clicks and actions leave it false
					property bool expired: false

					function leave() {
						if (!slideOut.running) slideOut.start();
					}

					function expire() {
						expired = true;
						leave();
					}

					// Time on screen, paused while hovered or leaving
					property int elapsed: 0

					Timer {
						id: clock
						interval: 33
						repeat: true
						running: !hover.containsMouse && !slideOut.running
						onTriggered: {
							card.elapsed += interval;
							if (card.elapsed >= popups.popupDuration) card.expire();
						}
					}

					// Progress line on the card's bottom edge, inset by the corner radius
					Rectangle {
						x: card.radius
						y: card.height - height - 1
						height: 4
						radius: height / 2
						width: (card.width - 2 * card.radius) * Math.max(0, 1 - card.elapsed / popups.popupDuration)
						color: Theme.accent

						Behavior on width {
							NumberAnimation { duration: 33 }
						}
					}

					// Clicking the card activates it (default action) and dismisses it
					MouseArea {
						id: hover
						anchors.fill: parent
						hoverEnabled: true
						acceptedButtons: Qt.LeftButton
						onClicked: {
							const d = popups.defaultActionOf(slot.n);
							card.leave();
							if (d) d.invoke();
							slot.n.dismiss();
						}
					}

					// Left quarter: the notification image (for example a website logo) or the app icon
					Item {
						id: iconArea
						x: 10
						y: 10
						width: popups.implicitWidth / 4 - 10
						height: popups.iconSize

						Image {
							anchors.horizontalCenter: parent.horizontalCenter
							width: popups.iconSize
							height: popups.iconSize
							sourceSize: Qt.size(popups.iconSize, popups.iconSize)
							fillMode: Image.PreserveAspectFit
							asynchronous: true
							source: popups.iconSourceOf(slot.n)
						}
					}

					// Right three quarters: the text
					Column {
						id: content
						anchors.left: iconArea.right
						anchors.right: parent.right
						anchors.top: parent.top
						anchors.topMargin: 10
						anchors.rightMargin: 10
						spacing: 4

						Text {
							text: slot.n.appName
							color: Theme.accent
							font.family: Theme.font
							font.pixelSize: Theme.fontSize - 2
							textFormat: Text.PlainText
						}

						Text {
							width: parent.width
							text: slot.n.summary
							color: Theme.text
							font.family: Theme.font
							font.pixelSize: Theme.fontSize
							font.bold: true
							wrapMode: Text.Wrap
							textFormat: Text.PlainText
						}

						Text {
							width: parent.width
							visible: text !== ""
							text: slot.n.body
							color: Theme.text
							font.family: Theme.font
							font.pixelSize: Theme.fontSize
							wrapMode: Text.Wrap
							textFormat: Text.PlainText
						}

						Row {
							spacing: 6

							Repeater {
								model: popups.otherActionsOf(slot.n)

								delegate: Rectangle {
									required property var modelData
									width: label.implicitWidth + 16
									height: label.implicitHeight + 8
									radius: Theme.radius
									color: Theme.surface

									Text {
										id: label
										anchors.centerIn: parent
										text: modelData.text
										color: Theme.text
										font.family: Theme.font
										font.pixelSize: Theme.fontSize
										textFormat: Text.PlainText
									}

									MouseArea {
										anchors.fill: parent
										onClicked: {
											card.leave();
											modelData.invoke();
										}
									}
								}
							}
						}
					}
				}
			}
		}
	}
}
