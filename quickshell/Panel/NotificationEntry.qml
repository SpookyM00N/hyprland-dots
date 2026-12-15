import QtQuick
import ".."
import "../Components"
// One notification card, drawn the same way as a popup: icon on the left quarter, text on
// the rest. It slides in when new, slides out to the right when dismissed and then emits
// slideFinished(). The owner decides how the space it leaves is closed (collapseAndRemove()).
//
// Sized by its own width, never by its parent, so it stays valid while it is being removed.
Item {
	id: root

	// The notifications service, and the entry this card shows:
	// { key, summary, body, timestamp, actions: [{ text, identifier }] }
	required property var notifications
	required property var entry

	// Set by the owner while Clear all is running: the card then slides out on its own
	property bool clearing: false

	// An item inside the list, used to cascade Clear all from the top down. Optional.
	property Item staggerRef: null

	// Whether the space under the card closes up when it is removed. Off for the top card of
	// a stack, whose slot keeps its size.
	property bool collapsible: true

	// Timing in ms, set by the owner so Clear all and single dismissals agree
	property int slideDuration: 220
	property int collapseDuration: 180
	property int clearStagger: 160

	// Space kept under the card. It collapses together with the card, so nothing jumps
	// when the card is finally removed from the model.
	property int gap: 6

	// The slide-out has finished. The owner now closes the gap and removes the entry.
	signal slideFinished()

	property real slide: 0      // 0 = in place, 1 = fully slid out
	property real appear: 1     // runs 0 to 1 while a new notification slides in
	property real collapse: 1   // runs 1 to 0 while the space closes up
	property bool leaving: false

	// Height of the card itself, without the gap
	readonly property real boxHeight: box.height

	height: (box.height + gap) * collapse

	// Slides this card out, optionally after a delay
	function leave(delay) {
		if (leaving) return;
		leaving = true;
		leaveDelay.duration = delay || 0;
		leaveAnim.start();
	}

	// Closes the space under the card, then removes the entry from the service
	function collapseAndRemove() {
		if (!collapsible) {
			notifications.remove(entry.key);
			return;
		}
		collapseAnim.start();
	}

	// Brings a card back after a Clear all that did not remove it (a live notification)
	function reset() {
		leaveAnim.stop();
		leaving = false;
		slide = 0;
	}

	onClearingChanged: {
		if (clearing) {
			const y = staggerRef ? root.mapToItem(staggerRef, 0, 0).y : 0;
			leave(Math.max(0, Math.min(clearStagger, y * 0.25)));
		} else if (leaving) {
			reset();
		}
	}

	// Only cards that have just arrived animate in. Cards rebuilt later, such as when a
	// group is expanded, appear without a replay.
	Component.onCompleted: {
		if (Date.now() - entry.timestamp < 600) appearAnim.start();
	}

	SequentialAnimation {
		id: leaveAnim

		PauseAnimation {
			id: leaveDelay
		}

		NumberAnimation {
			target: root
			property: "slide"
			from: 0
			to: 1
			duration: root.slideDuration
			easing.type: Easing.InQuad
		}

		ScriptAction {
			script: root.slideFinished()
		}
	}

	NumberAnimation {
		id: collapseAnim
		target: root
		property: "collapse"
		to: 0
		duration: root.collapseDuration
		easing.type: Easing.OutCubic
		onFinished: root.notifications.remove(root.entry.key)
	}

	NumberAnimation {
		id: appearAnim
		target: root
		property: "appear"
		from: 0
		to: 1
		duration: 260
		easing.type: Easing.OutCubic
	}

	Rectangle {
		id: box
		x: root.slide * root.width * 0.5 + (1 - root.appear) * 40
		width: root.width
		implicitHeight: Math.max(textColumn.implicitHeight, iconArea.height) + 16
		height: implicitHeight
		opacity: (1 - root.slide) * root.appear
		radius: Theme.radius + 2
		color: Theme.base
		border.width: 0.5
		border.color: Theme.capsule

		// Left quarter: image or app icon
		Item {
			id: iconArea
			x: 8
			y: 8
			width: box.width / 4 - 8
			height: 48

			Image {
				x: (iconArea.width - width) / 2
				width: 48
				height: 48
				sourceSize: Qt.size(48, 48)
				fillMode: Image.PreserveAspectFit
				asynchronous: true
				source: root.notifications.iconSourceOf(root.entry)
			}
		}

		// Right three quarters: text, time and actions
		Column {
			id: textColumn
			x: iconArea.width + 16
			y: 8
			width: box.width - (iconArea.width + 16) - 36
			spacing: 3

			Text {
				width: textColumn.width
				text: root.entry.summary
				color: Theme.text
				font.family: Theme.font
				font.pixelSize: Theme.fontSize
				font.bold: true
				wrapMode: Text.Wrap
				textFormat: Text.PlainText
			}

			Text {
				width: textColumn.width
				visible: text !== ""
				text: root.entry.body
				color: Theme.text
				font.family: Theme.font
				font.pixelSize: Theme.fontSize
				wrapMode: Text.Wrap
				maximumLineCount: 6
				elide: Text.ElideRight
				textFormat: Text.PlainText
			}

			Text {
				text: Qt.formatTime(new Date(root.entry.timestamp), "HH:mm")
				color: Theme.accent
				font.family: Theme.font
				font.pixelSize: Theme.fontSize - 2
			}

			Row {
				spacing: 6
				visible: actionRepeater.count > 0

				Repeater {
					id: actionRepeater
					model: root.entry.actions

					delegate: Rectangle {
						id: actionBox
						required property var modelData
						width: actionLabel.implicitWidth + 16
						height: actionLabel.implicitHeight + 8
						radius: Theme.radius
						color: Theme.capsule
						opacity: enabled ? 1 : 0.4

						// Actions only work while the live notification is still open
						enabled: root.notifications.isLive(root.entry.key)

						Behavior on opacity {
							NumberAnimation { duration: 120 }
						}

						// Hover and press feedback
						Rectangle {
							anchors.fill: parent
							radius: parent.radius
							color: Theme.accent
							opacity: actionArea.pressed ? 0.25 : (actionArea.containsMouse ? 0.12 : 0)

							Behavior on opacity {
								NumberAnimation { duration: 100 }
							}
						}

						Text {
							id: actionLabel
							x: (actionBox.width - width) / 2
							y: (actionBox.height - height) / 2
							text: actionBox.modelData.text
							color: Theme.text
							font.family: Theme.font
							font.pixelSize: Theme.fontSize
							textFormat: Text.PlainText
						}

						MouseArea {
							id: actionArea
							anchors.fill: actionBox
							enabled: actionBox.enabled
							hoverEnabled: true
							onClicked: root.notifications.invoke(root.entry.key, actionBox.modelData.identifier)
						}
					}
				}
			}
		}

		// Dismiss this card. Only this button removes it, not the rest of the card.
		Rectangle {
			id: dismissBox
			anchors.top: box.top
			anchors.right: box.right
			anchors.margins: 6
			width: 22
			height: 22
			radius: height / 2
			color: dismissArea.containsMouse ? Theme.accent : Theme.capsule

			Behavior on color {
				ColorAnimation { duration: 120 }
			}

			Text {
				x: (dismissBox.width - width) / 2
				y: (dismissBox.height - height) / 2
				text: "\udb84\udf98"
				color: dismissArea.containsMouse ? Theme.base : Theme.accent
				font.family: Theme.font
				font.pixelSize: 12
				font.bold: true
				renderType: Text.NativeRendering

				Behavior on color {
					ColorAnimation { duration: 120 }
				}
			}

			MouseArea {
				id: dismissArea
				// A little larger than the button, so it is easier to hit
				anchors.fill: dismissBox
				anchors.margins: -4
				hoverEnabled: true
				onClicked: root.leave(0)
			}
		}
	}
}
