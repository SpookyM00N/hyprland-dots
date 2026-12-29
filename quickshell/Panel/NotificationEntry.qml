import QtQuick
import Quickshell
import ".."
import "../Components"
// One notification card: a filled M3 list item with a leading icon. It slides in when new, slides out to the right when dismissed and then emits
// slideFinished(). The owner decides how the space it leaves is closed (collapseAndRemove()).
// Click to show the full text, right-click to copy it, middle-click to dismiss.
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
	property int gap: 2

	// Position in its group: outer corners are large, joined corners small
	property bool first: true
	property bool last: true

	// The slide-out has finished. The owner now closes the gap and removes the entry.
	signal slideFinished()

	property real slide: 0      // 0 = in place, 1 = fully slid out
	property real appear: 1     // runs 0 to 1 while a new notification slides in
	property real collapse: 1   // runs 1 to 0 while the space closes up
	property bool leaving: false
	property bool expanded: false // showing the full text

	// 2 is NotificationUrgency.Critical
	readonly property bool critical: entry.urgency === 2

	// For the relative time, refreshed while the card is on screen
	property double now: Date.now()

	Timer {
		interval: 30000
		running: root.visible
		repeat: true
		triggeredOnStart: true
		onTriggered: root.now = Date.now()
	}

	function age(time) {
		const minutes = Math.floor(Math.max(0, now - time) / 60000);
		if (minutes < 1) return "now";
		if (minutes < 60) return minutes + "m ago";
		if (minutes < 1440) return Math.floor(minutes / 60) + "h ago";
		return Qt.formatDateTime(new Date(time), "d MMM, HH:mm");
	}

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
			easing.type: Easing.BezierSpline; easing.bezierCurve: [0.3, 0, 0.8, 0.15, 1, 1]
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
		duration: 300
		easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1]
	}

	Rectangle {
		id: box
		x: root.slide * root.width * 0.5 + (1 - root.appear) * 40
		width: root.width
		implicitHeight: Math.max(textColumn.implicitHeight, iconArea.height) + 16
		height: implicitHeight
		opacity: (1 - root.slide) * root.appear
		topLeftRadius: root.first ? 20 : 4
		topRightRadius: topLeftRadius
		bottomLeftRadius: root.last ? 20 : 4
		bottomRightRadius: bottomLeftRadius
		color: root.critical ? Theme.translucent(Theme.dangerContainer) : Theme.capsuleFill
		readonly property color contentColor: root.critical ? Theme.dangerContainerText : Theme.text
		readonly property color supportColor: root.critical ? Theme.dangerContainerText : Theme.textMuted

		Behavior on topLeftRadius { NumberAnimation { duration: 200 } }
		Behavior on bottomLeftRadius { NumberAnimation { duration: 200 } }

		// State layer. It follows the card's corners, which can differ top and bottom.
		Rectangle {
			anchors.fill: parent
			topLeftRadius: box.topLeftRadius
			topRightRadius: box.topRightRadius
			bottomLeftRadius: box.bottomLeftRadius
			bottomRightRadius: box.bottomRightRadius
			color: box.contentColor
			opacity: cardHover.hovered ? 0.08 : 0

			Behavior on opacity { NumberAnimation { duration: 100 } }
		}

		HoverHandler { id: cardHover }

		// Declared first, so the buttons stay on top. On a stacked card the left button is
		// left alone, so that a click still opens the stack.
		MouseArea {
			anchors.fill: parent
			acceptedButtons: (root.collapsible ? Qt.LeftButton : Qt.NoButton) | Qt.RightButton | Qt.MiddleButton
			onClicked: (mouse) => {
				if (mouse.button === Qt.MiddleButton)
					root.leave(0);
				else if (mouse.button === Qt.RightButton)
					Quickshell.execDetached(["wl-copy", "--", root.entry.body || root.entry.summary]);
				else
					root.expanded = !root.expanded;
			}
		}

		// Leading image or app icon
		Item {
			id: iconArea
			x: 10
			y: 8
			width: 32
			height: 32

			// Shown when there is no icon
			Rectangle {
				anchors.fill: parent
				radius: 16
				visible: appIcon.status !== Image.Ready
				color: Theme.translucent(Theme.secondaryContainer)

				Text {
					anchors.centerIn: parent
					text: "\uF0F3"
					color: Theme.secondaryContainerText
					font.family: Theme.font
					font.pixelSize: 15
				}
			}

			Image {
				id: appIcon
				width: 32
				height: 32
				sourceSize: Qt.size(32, 32)
				fillMode: Image.PreserveAspectFit
				asynchronous: true
				source: root.notifications.iconSourceOf(root.entry)
			}
		}

		// Headline, time, body and actions
		Column {
			id: textColumn
			x: 52
			y: 8
			width: box.width - x - 44
			spacing: 2

			Row {
				width: textColumn.width
				spacing: 8

				Text {
					id: headline
					width: parent.width - timeText.width - parent.spacing
					text: root.entry.summary
					color: box.contentColor
					font.family: Theme.font
					font.pixelSize: Theme.fontSize
					font.weight: Font.Medium
					wrapMode: Text.Wrap
					textFormat: Text.PlainText
				}

				Text {
					id: timeText
					anchors.baseline: headline.baseline
					text: (root.critical ? "Urgent, " : "") + root.age(root.entry.timestamp)
					color: box.supportColor
					font.family: Theme.font
					font.pixelSize: Theme.fontSize - 2
				}
			}

			Text {
				width: textColumn.width
				visible: text !== ""
				text: root.entry.body
				color: box.supportColor
				font.family: Theme.font
				font.pixelSize: Theme.fontSize
				wrapMode: Text.Wrap
				maximumLineCount: root.expanded ? 30 : 2
				elide: Text.ElideRight
				textFormat: Text.PlainText
			}

			Flow {
				width: textColumn.width
				spacing: 6
				topPadding: 2
				visible: actionRepeater.count > 0

				Repeater {
					id: actionRepeater
					model: root.entry.actions

					delegate: Rectangle {
						id: actionButton
						required property var modelData

						// Actions only work while the live notification is still open
						enabled: root.notifications.isLive(root.entry.key)

						implicitWidth: actionButtonLabel.implicitWidth + 24
						implicitHeight: 26
						radius: actionButtonArea.pressed ? 8 : height / 2
						color: Theme.translucent(Theme.secondaryContainer)
						opacity: enabled ? 1 : 0.38

						Behavior on radius {
							NumberAnimation { duration: 150 }
						}

						Rectangle {
							anchors.fill: parent
							radius: parent.radius
							color: Theme.secondaryContainerText
							opacity: actionButtonArea.pressed ? 0.1 : actionButtonArea.containsMouse ? 0.08 : 0

							Behavior on opacity {
								NumberAnimation { duration: 100 }
							}
						}

						Text {
							id: actionButtonLabel
							anchors.centerIn: parent
							text: modelData.text
							color: Theme.secondaryContainerText
							font.family: Theme.font
							font.pixelSize: Theme.fontSize
							font.weight: Font.Medium
							textFormat: Text.PlainText
						}

						MouseArea {
							id: actionButtonArea
							anchors.fill: parent
							hoverEnabled: true
							cursorShape: Qt.PointingHandCursor
							onClicked: root.notifications.invoke(root.entry.key, modelData.identifier)
						}
					}
				}
			}
		}

		// Dismiss this card: a standard icon button
		Rectangle {
			anchors.top: box.top
			anchors.right: box.right
			anchors.margins: 4
			width: 26
			height: 26
			radius: 13
			color: "transparent"

			Rectangle {
				anchors.fill: parent
				radius: parent.radius
				color: box.contentColor
				opacity: dismissArea.pressed ? 0.1 : dismissArea.containsMouse ? 0.08 : 0

				Behavior on opacity {
					NumberAnimation { duration: 100 }
				}
			}

			Text {
				anchors.centerIn: parent
				text: "\udb84\udf98"
				color: box.supportColor
				font.family: Theme.font
				font.pixelSize: 14
			}

			MouseArea {
				id: dismissArea
				// A 40px target around the 32px button
				anchors.fill: parent
				anchors.margins: -4
				hoverEnabled: true
				onClicked: root.leave(0)
			}
		}
	}
}
