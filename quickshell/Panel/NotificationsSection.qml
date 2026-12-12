import QtQuick
import ".."

// The notifications section of the panel: Clear all, grouped entries, stacks
// and the empty state. Owns its own expand/collapse and Clear all state.
PanelSection {
	id: section

	// The notifications service, set by the panel
	required property var notifications

	// Width of the notification list. Entries are sized from this, not from parent,
	// because a delegate's parent is already null while it is being removed.
	readonly property real listWidth: groupList.width

	// Groups the user has expanded, by group key. Reassigned on change so bindings update.
	property var expandedGroups: ({})

	// True while Clear all is playing its slide-outs
	property bool clearing: false

	radius: Theme.radius * 4
	fillsHeight: true
	border.width: 0.5
	border.color: Theme.capsule

	// Expands a collapsed group, or collapses an expanded one
	function toggleGroup(key) {
		const next = Object.assign({}, expandedGroups);
		next[key] = !next[key];
		expandedGroups = next;
	}

	// Slides every entry out, then clears the list once the slides have finished
	function clearAll() {
		clearing = true;
		clearTimer.restart();
	}

	Timer {
		id: clearTimer
		interval: 220
		onTriggered: {
			section.notifications.clear();
			section.clearing = false;
		}
	}

	// Faint bell in the background. Declared first, so everything else draws over it.
	Text {
		id: notifBackground
		anchors.centerIn: parent
		text: "\uF0F3"
		color: Theme.accent
		opacity: 0.25
		font.family: Theme.font
		font.pixelSize: 96
	}

	// One notification entry, drawn the same way as a popup: icon on the left
	// quarter, text on the rest. Slides out to the right when dismissed or cleared,
	// using the same timing as the popups.
	// Sized and positioned by ids, not parent, so it stays valid while removed.
	Component {
		id: entryDelegate

		Item {
			id: entryRoot
			required property var modelData
			width: section.listWidth
			height: entryBox.height

			// Slides this entry out to the right
			function leave() {
				if (!entryOut.running) entryOut.start();
			}

			// Clear all started: slide this entry out too
			Connections {
				target: section
				function onClearingChanged() {
					if (section.clearing) entryRoot.leave();
				}
			}

			// Same timing as the popup's slide-out
			NumberAnimation {
				id: entryOut
				target: entryTranslate
				property: "x"
				to: entryRoot.width
				duration: 280
				easing.type: Easing.InCubic
				onFinished: {
					// Dismissed: remove now. Cleared: Clear all removes the list itself.
					if (!section.clearing) section.notifications.remove(entryRoot.modelData.key);
				}
			}

			Rectangle {
				id: entryBox
				width: entryRoot.width
				implicitHeight: Math.max(entryColumn.implicitHeight, iconArea.height) + 16
				height: implicitHeight
				radius: Theme.radius + 2
				color: Theme.base
				border.width: 0.5
				border.color: Theme.capsule

				transform: Translate {
					id: entryTranslate
					x: 0
				}

				// Left quarter: image or app icon
				Item {
					id: iconArea
					x: 8
					y: 8
					width: entryBox.width / 4 - 8
					height: 48

					Image {
						x: (iconArea.width - width) / 2
						width: 48
						height: 48
						sourceSize: Qt.size(48, 48)
						fillMode: Image.PreserveAspectFit
						asynchronous: true
						source: section.notifications.iconSourceOf(entryRoot.modelData)
					}
				}

				// Right three quarters: text
				Column {
					id: entryColumn
					x: iconArea.width + 16
					y: 8
					width: entryBox.width - (iconArea.width + 16) - 36
					spacing: 3

					Text {
						id: summaryText
						width: entryColumn.width
						text: entryRoot.modelData.summary
						color: Theme.text
						font.family: Theme.font
						font.pixelSize: Theme.fontSize
						font.bold: true
						wrapMode: Text.Wrap
						textFormat: Text.PlainText
					}

					Text {
						id: bodyText
						width: entryColumn.width
						visible: text !== ""
						text: entryRoot.modelData.body
						color: Theme.text
						font.family: Theme.font
						font.pixelSize: Theme.fontSize
						wrapMode: Text.Wrap
						textFormat: Text.PlainText
					}

					Text {
						text: Qt.formatTime(new Date(entryRoot.modelData.timestamp), "HH:mm")
						color: Theme.accent
						font.family: Theme.font
						font.pixelSize: Theme.fontSize - 2
					}

					Row {
						spacing: 6

						Repeater {
							model: entryRoot.modelData.actions

							delegate: Rectangle {
								id: actionBox
								required property var modelData
								width: actionLabel.implicitWidth + 16
								height: actionLabel.implicitHeight + 8
								radius: Theme.radius
								color: Theme.capsule
								opacity: enabled ? 1 : 0.4
								// Actions only work while the live notification is still open
								enabled: section.notifications.isLive(entryRoot.modelData.key)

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
									anchors.fill: actionBox
									enabled: actionBox.enabled
									onClicked: section.notifications.invoke(entryRoot.modelData.key, actionBox.modelData.identifier)
								}
							}
						}
					}
				}

				// Dismiss this entry. Only this box removes it, not the rest of the entry.
				Rectangle {
					id: dismissBox
					anchors.top: entryBox.top
					anchors.right: entryBox.right
					anchors.margins: 6
					width: 22
					height: 22
					radius: height / 2
					color: Theme.capsule

					Text {
						x: (dismissBox.width - width) / 2
						y: (dismissBox.height - height) / 2
						text: "\udb84\udf98"
						color: Theme.accent
						font.family: Theme.font
						font.pixelSize: 12
						font.bold: true
						renderType: Text.NativeRendering
					}

					MouseArea {
						anchors.fill: dismissBox
						onClicked: entryRoot.leave()
					}
				}
			}
		}
	}

	Rectangle {
		id: clearAllButton
		anchors.top: parent.top
		anchors.left: parent.left
		width: clearRow.implicitWidth + 38
		height: 34
		radius: Theme.radius * 2
		color: Theme.capsule
		border.color: clearArea.containsMouse && clearAllButton.enabled ? Theme.accent : Theme.capsule
		border.width: 1
		opacity: enabled ? 1 : 0.4
		enabled: section.notifications.expired.length > 0 && !section.clearing

		Row {
			id: clearRow
			anchors.centerIn: parent
			spacing: 6

			Text {
				text: "\udb83\udc62"
				color: Theme.text
				font.family: Theme.font
				font.pixelSize: 20
				font.bold: true
				renderType: Text.NativeRendering
			}
		}

		MouseArea {
			id: clearArea
			anchors.fill: clearAllButton
			hoverEnabled: true
			enabled: clearAllButton.enabled
			onClicked: section.clearAll()
		}
	}

	// Mute row, at the bottom: label on the left, Material-style switch on the right
	Item {
		id: muteRow
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.bottom: parent.bottom
		height: 44

		Rectangle {
			anchors.fill: parent
			radius: Theme.radius * 4
			color: Theme.base
			border.width: 0.5
			border.color: Theme.capsule
		}

		Text {
			id: muteLabel
			anchors.left: parent.left
			anchors.leftMargin: 14
			anchors.verticalCenter: parent.verticalCenter
			text: "Mute notifications"
			color: Theme.text
			font.family: Theme.font
			font.pixelSize: Theme.fontSize
			textFormat: Text.PlainText
		}

		// Track: filled with the accent colour when on, outlined when off
		Rectangle {
			id: muteTrack
			anchors.right: parent.right
			anchors.rightMargin: 14
			anchors.verticalCenter: parent.verticalCenter
			width: 46
			height: 26
			radius: height / 2
			color: section.notifications.silent ? Theme.accent : Theme.capsule
			border.width: 2
			border.color: Theme.accent

			// Thumb: slides to the right when on, and grows slightly
			Rectangle {
				id: muteThumb
				anchors.verticalCenter: parent.verticalCenter
				width: section.notifications.silent ? 22 : 16
				height: width
				radius: width / 2
				x: section.notifications.silent ? muteTrack.width - width - 5 : 5
				color: section.notifications.silent ? Theme.base : Theme.accent

				Behavior on x {
					NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
				}

				Behavior on width {
					NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
				}
			}
		}

		MouseArea {
			anchors.fill: parent
			onClicked: section.notifications.silent = !section.notifications.silent
		}
	}

	ListView {
		id: groupList
		anchors.top: clearAllButton.bottom
		anchors.topMargin: 10
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.bottom: muteRow.top
		anchors.bottomMargin: 10
		clip: true
		spacing: 12
		model: section.notifications.groups

		delegate: Column {
			id: groupColumn
			required property var modelData
			width: groupList.width
			spacing: 6

			// Stacked: more than two entries, and not expanded
			readonly property bool bunched: modelData.entries.length > 2 && !section.expandedGroups[modelData.key]

			// Height of the newest entry, which is the card the stack shows
			readonly property real cardHeight: bunchRepeater.count > 0 && bunchRepeater.itemAt(0) ? bunchRepeater.itemAt(0).height : 0

			Text {
				id: groupHeader
				width: groupColumn.width
				text: groupColumn.modelData.appName !== ""
					? groupColumn.modelData.appName + "  (" + groupColumn.modelData.entries.length + ")"
					: "No App Name"
				color: Theme.accent
				font.family: Theme.font
				font.pixelSize: Theme.fontSize
				font.bold: true
				elide: Text.ElideRight
				textFormat: Text.PlainText

				// Clicking the header collapses an expanded group
				MouseArea {
					anchors.fill: groupHeader
					enabled: groupColumn.modelData.entries.length > 2
					onClicked: section.toggleGroup(groupColumn.modelData.key)
				}
			}

			// Holds whichever view is showing. Its height animates between the stack
			// and the expanded list, and clip hides the part that is changing.
			Item {
				id: groupBody
				width: groupColumn.width
				height: groupColumn.bunched ? bunchView.height : expandedList.implicitHeight
				clip: true

				Behavior on height {
					NumberAnimation {
						duration: 300
						easing.type: Easing.OutCubic
					}
				}

				// Stacked view: newest entry on top, two cards peeking out behind it
				Item {
					id: bunchView
					width: groupBody.width
					height: groupColumn.cardHeight + 12
					opacity: groupColumn.bunched ? 1 : 0
					visible: opacity > 0

					Behavior on opacity {
						NumberAnimation { duration: 180 }
					}

					// Clicking the stack expands the group. Declared first, so entries on top
					// still receive their own clicks (dismiss, actions).
					MouseArea {
						anchors.fill: bunchView
						onClicked: section.toggleGroup(groupColumn.modelData.key)
					}

					Rectangle {
						x: 12
						y: 12
						width: bunchView.width - 24
						height: groupColumn.cardHeight
						radius: Theme.radius + 2
						color: Theme.base
						border.width: 0.5
						border.color: Theme.accent
						opacity: 0.4
					}

					Rectangle {
						x: 6
						y: 6
						width: bunchView.width - 12
						height: groupColumn.cardHeight
						radius: Theme.radius + 2
						color: Theme.base
						border.width: 0.5
						border.color: Theme.accent
						opacity: 0.7
					}

					Repeater {
						id: bunchRepeater
						model: groupColumn.modelData.entries.slice(0, 1)
						delegate: entryDelegate
					}
				}

				// Expanded view: every entry, newest first
				Column {
					id: expandedList
					width: groupBody.width
					spacing: 6
					opacity: groupColumn.bunched ? 0 : 1
					visible: opacity > 0

					Behavior on opacity {
						NumberAnimation { duration: 180 }
					}

					Repeater {
						model: groupColumn.modelData.entries
						delegate: entryDelegate
					}
				}
			}
		}
	}

	// Shown when there is nothing to list
	Text {
		anchors.centerIn: groupList
		visible: section.notifications.expired.length === 0
		text: "No notifications"
		color: Theme.accent
		font.family: Theme.font
		font.pixelSize: Theme.fontSize
	}
}
