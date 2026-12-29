import QtQuick
import ".."
import "../Components"
// The notifications section of the panel: Clear all, grouped entries, stacks
// and the empty state. Owns its own expand/collapse and Clear all state.
// Each card is a NotificationEntry.
//
// The notifications service (Notifications.qml) provides:
//   groups                    list of { key, appName, entries: [entry] }, newest group first.
//                             A new array on every change, so it is mirrored into a stable
//                             ListModel below (see syncGroups).
//   expired                   the entries: { key, appName, summary, body, appIcon, image,
//                             urgency, timestamp, actions: [{ identifier, text }] }
//   silent                    bool, read and write: mute notifications
//   clear(), remove(key)      drop everything, or one entry
//   isLive(key), invoke(key, actionIdentifier), iconSourceOf(entry)
PanelSection {
	id: section

	// The notifications service, set by the panel
	required property var notifications

	// Width of the notification list. Cards are sized from this, not from parent,
	// because a delegate's parent is already null while it is being removed.
	readonly property real listWidth: groupList.width

	// Groups the user has expanded, by group key. Reassigned on change so bindings update.
	property var expandedGroups: ({})

	// True while Clear all is playing its slide-outs
	property bool clearing: false

	// Timing in ms. Clear all waits for the slowest card, so it follows these.
	readonly property int slideDuration: 220
	readonly property int collapseDuration: 180
	readonly property int clearStagger: 160

	// Space kept under each card and under each group. It collapses with the item, so
	// removing something never makes the list jump.
	readonly property int entryGap: 2
	readonly property int groupGap: 12

	radius: 20
	fillsHeight: true

	// Expands a collapsed group, or collapses an expanded one
	function toggleGroup(key) {
		const next = Object.assign({}, expandedGroups);
		next[key] = !next[key];
		expandedGroups = next;
	}

	// The groups, by key. Each group keeps its object while its entries are unchanged,
	// so only the group that really changed rebuilds its cards.
	property var groupMap: ({})

	// One row per group, in display order. The service hands out a brand new array on every
	// change, which would rebuild the whole list and send the scroll position back to the
	// top. Rows here are added, removed and moved instead, so the list stays where it is.
	ListModel {
		id: groupModel
	}

	function sameEntries(a, b) {
		if (!a || a.entries.length !== b.entries.length) return false;
		for (let i = 0; i < a.entries.length; i++)
			if (a.entries[i].key !== b.entries[i].key) return false;
		return true;
	}

	// Brings groupModel in line with the service's groups
	function syncGroups() {
		const groups = notifications.groups;
		const old = groupMap;
		const next = {};
		for (const g of groups) next[g.key] = sameEntries(old[g.key], g) ? old[g.key] : g;

		// Groups that have left the service are dropped here. Their delegates keep
		// their last known data (see lastGroup) until their animations finish.
		groupMap = Object.assign({}, old, next);

		for (let i = groupModel.count - 1; i >= 0; i--)
			if (!next[groupModel.get(i).gkey]) groupModel.remove(i);

		for (let i = 0; i < groups.length; i++) {
			const key = groups[i].key;
			if (i < groupModel.count && groupModel.get(i).gkey === key) continue;
			let from = -1;
			for (let j = i + 1; j < groupModel.count; j++) {
				if (groupModel.get(j).gkey === key) {
					from = j;
					break;
				}
			}
			if (from >= 0) groupModel.move(from, i, 1);
			else groupModel.insert(i, { gkey: key });
		}

		groupMap = next;
	}

	Connections {
		target: section.notifications
		function onGroupsChanged() {
			section.syncGroups();
		}
	}

	Component.onCompleted: syncGroups()

	// Slides every card out, top to bottom, then clears the list once they have finished
	function clearAll() {
		if (clearing) return;
		clearing = true;
		clearTimer.restart();
	}

	Timer {
		id: clearTimer
		interval: section.slideDuration + section.clearStagger + 40
		onTriggered: {
			section.notifications.clear();
			section.clearing = false;
		}
	}

	// Title and count, level with the Clear all button
	Text {
		id: title
		anchors.left: parent.left
		anchors.leftMargin: 4
		anchors.verticalCenter: clearAllButton.verticalCenter
		text: "Notifications"
		color: Theme.text
		font.family: Theme.font
		font.pixelSize: Theme.fontSize + 2
		font.weight: Font.Medium
	}

	Text {
		anchors.left: title.right
		anchors.leftMargin: 8
		anchors.baseline: title.baseline
		visible: section.notifications.expired.length > 0
		text: section.notifications.expired.length
		color: Theme.textMuted
		font.family: Theme.font
		font.pixelSize: Theme.fontSize
	}

	Rectangle {
		id: clearAllButton
		anchors.top: parent.top
		anchors.right: parent.right
		enabled: section.notifications.expired.length > 0 && !section.clearing

		implicitWidth: clearAllButtonLabel.implicitWidth + 24
		implicitHeight: 28
		radius: clearAllButtonArea.pressed ? 8 : height / 2
		color: "transparent"
		opacity: enabled ? 1 : 0.38

		Behavior on radius {
			NumberAnimation { duration: 150 }
		}

		Rectangle {
			anchors.fill: parent
			radius: parent.radius
			color: Theme.accent
			opacity: clearAllButtonArea.pressed ? 0.1 : clearAllButtonArea.containsMouse ? 0.08 : 0

			Behavior on opacity {
				NumberAnimation { duration: 100 }
			}
		}

		Text {
			id: clearAllButtonLabel
			anchors.centerIn: parent
			text: "Clear all"
			color: Theme.accent
			font.family: Theme.font
			font.pixelSize: Theme.fontSize
			font.weight: Font.Medium
			textFormat: Text.PlainText
		}

		MouseArea {
			id: clearAllButtonArea
			anchors.fill: parent
			hoverEnabled: true
			cursorShape: Qt.PointingHandCursor
			onClicked: section.clearAll()
		}
	}

	// Mute row: a list item with an M3 switch
	Rectangle {
		id: muteRow
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.bottom: parent.bottom
		height: 40
		radius: 12
		color: Theme.capsuleFill
		readonly property bool on: section.notifications.silent

		Rectangle {
			anchors.fill: parent
			radius: parent.radius
			color: Theme.text
			opacity: muteArea.pressed ? 0.1 : muteArea.containsMouse ? 0.08 : 0

			Behavior on opacity {
				NumberAnimation { duration: 100 }
			}
		}

		Text {
			id: muteIcon
			anchors.left: parent.left
			anchors.leftMargin: 12
			anchors.verticalCenter: parent.verticalCenter
			width: 24
			text: muteRow.on ? "\uF1F6" : "\uF0F3"
			color: Theme.textMuted
			font.family: Theme.font
			font.pixelSize: 16
		}

		Text {
			anchors.left: muteIcon.right
			anchors.leftMargin: 10
			anchors.verticalCenter: parent.verticalCenter
			text: "Mute notifications"
			color: Theme.text
			font.family: Theme.font
			font.pixelSize: Theme.fontSize
		}

		Rectangle {
			id: muteTrack
			anchors.right: parent.right
			anchors.rightMargin: 10
			anchors.verticalCenter: parent.verticalCenter
			width: 40
			height: 24
			radius: 12
			color: muteRow.on ? Theme.accent : Theme.translucent(Theme.containerHighest)
			border.width: muteRow.on ? 0 : 2
			border.color: Theme.outline

			Behavior on color { ColorAnimation { duration: 200 } }

			Rectangle {
				anchors.verticalCenter: parent.verticalCenter
				width: muteArea.pressed ? 20 : muteRow.on ? 18 : 12
				height: width
				radius: width / 2
				x: (muteRow.on ? 28 : 12) - width / 2
				color: muteRow.on ? Theme.accentText : Theme.outline

				Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
				Behavior on width { NumberAnimation { duration: 150 } }
				Behavior on color { ColorAnimation { duration: 200 } }
			}
		}

		MouseArea {
			id: muteArea
			anchors.fill: parent
			hoverEnabled: true
			cursorShape: Qt.PointingHandCursor
			onClicked: section.notifications.silent = !section.notifications.silent
		}
	}

	ListView {
		id: groupList
		anchors.top: clearAllButton.bottom
		anchors.topMargin: 6
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.bottom: muteRow.top
		anchors.bottomMargin: 6
		clip: true
		model: groupModel

		// Spacing between groups lives inside each delegate (see groupGap), so a group can
		// close its own gap when it goes away.
		spacing: 0

		// New groups fade in, and the others glide aside instead of snapping
		add: Transition {
			NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
		}

		displaced: Transition {
			NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutCubic }
		}

		delegate: Item {
			id: groupItem
			required property string gkey

			// This group's live data. It becomes undefined once the service drops the group,
			// but the delegate may still be animating, so the last known value is kept as a fallback.
			property var liveGroup: section.groupMap[gkey]
			property var lastGroup: section.groupMap[gkey] ?? ({ appName: "", entries: [] })
			readonly property var group: liveGroup ?? lastGroup

			onLiveGroupChanged: {
				if (liveGroup) lastGroup = liveGroup;
			}

			// Runs 1 to 0 when the last entry of the group is dismissed
			property real collapse: 1
			property string pendingKey: ""
			property var pendingKeys: [] // set when the whole group is dismissed

			function dismissGroup() {
				if (section.clearing || groupCollapse.running) return;
				pendingKeys = group.entries.map(e => e.key);
				groupCollapse.start();
			}

			// Stacked: more than two entries, and not expanded
			readonly property bool bunched: group.entries.length > 2 && !section.expandedGroups[gkey]

			// The card the stack shows, and its height
			property Item topCard: null
			readonly property real cardHeight: topCard ? topCard.boxHeight : 0

			width: groupList.width
			height: (groupColumn.height + section.groupGap) * collapse
			clip: collapse < 1

			// A card has finished sliding out. Close the space it leaves: the whole group
			// if it was the last entry, otherwise just the card.
			function retire(card) {
				if (section.clearing) return; // Clear all removes everything itself
				if (group.entries.length <= 1) {
					pendingKey = card.entry.key;
					groupCollapse.start();
				} else {
					card.collapseAndRemove();
				}
			}

			NumberAnimation {
				id: groupCollapse
				target: groupItem
				property: "collapse"
				to: 0
				duration: section.collapseDuration
				easing.type: Easing.OutCubic
				onFinished: {
					const keys = groupItem.pendingKeys.length > 0 ? groupItem.pendingKeys : [groupItem.pendingKey];
					groupItem.pendingKeys = [];
					keys.forEach(key => section.notifications.remove(key));
				}
			}

			// One card. Used by both views, so a card looks the same stacked or expanded.
			Component {
				id: cardDelegate

				NotificationEntry {
					id: card
					required property var modelData
					required property int index
					first: groupItem.bunched || index === 0
					last: groupItem.bunched || index === groupItem.group.entries.length - 1
					entry: modelData
					notifications: section.notifications
					width: section.listWidth
					clearing: section.clearing
					staggerRef: groupList
					collapsible: !groupItem.bunched
					gap: section.entryGap
					slideDuration: section.slideDuration
					collapseDuration: section.collapseDuration
					clearStagger: section.clearStagger
					onSlideFinished: groupItem.retire(card)
				}
			}

			Column {
				id: groupColumn
				width: groupItem.width
				spacing: 4
				opacity: groupItem.collapse

				Item {
					width: groupColumn.width
					height: 24
					opacity: section.clearing ? 0 : 1

					Behavior on opacity {
						NumberAnimation { duration: 200 }
					}

					Text {
						id: groupHeader
						anchors.left: parent.left
						anchors.leftMargin: 4
						anchors.right: groupClear.left
						anchors.rightMargin: 8
						anchors.verticalCenter: parent.verticalCenter
						readonly property int count: groupItem.group.entries.length
						text: (groupItem.group.appName || "No App Name")
							+ (count > 2 ? (groupItem.bunched ? "  " + (count - 1) + " more  \uF078" : "  \uF077")
								: "")
						color: Theme.textMuted
						font.family: Theme.font
						font.pixelSize: Theme.fontSize
						font.weight: Font.Medium
						elide: Text.ElideRight
						textFormat: Text.PlainText

						// Clicking the header expands or collapses the group
						MouseArea {
							anchors.fill: parent
							enabled: groupHeader.count > 2
							cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
							onClicked: section.toggleGroup(groupItem.gkey)
						}
					}

					// Dismisses every notification from this app
					Rectangle {
						id: groupClear
						anchors.right: parent.right
						anchors.verticalCenter: parent.verticalCenter
						visible: groupItem.group.entries.length > 1

						implicitWidth: groupClearLabel.implicitWidth + 24
						implicitHeight: 26
						radius: groupClearArea.pressed ? 8 : height / 2
						color: "transparent"
						opacity: enabled ? 1 : 0.38

						Behavior on radius {
							NumberAnimation { duration: 150 }
						}

						Rectangle {
							anchors.fill: parent
							radius: parent.radius
							color: Theme.accent
							opacity: groupClearArea.pressed ? 0.1 : groupClearArea.containsMouse ? 0.08 : 0

							Behavior on opacity {
								NumberAnimation { duration: 100 }
							}
						}

						Text {
							id: groupClearLabel
							anchors.centerIn: parent
							text: "Clear"
							color: Theme.accent
							font.family: Theme.font
							font.pixelSize: Theme.fontSize
							font.weight: Font.Medium
							textFormat: Text.PlainText
						}

						MouseArea {
							id: groupClearArea
							anchors.fill: parent
							hoverEnabled: true
							cursorShape: Qt.PointingHandCursor
							onClicked: groupItem.dismissGroup()
						}
					}
				}

				// Holds whichever view is showing. Its height animates between the stack
				// and the expanded list, and clip hides the part that is changing.
				Item {
					id: groupBody
					width: groupColumn.width
					clip: true

					// The expanded list ends with the gap of its last card, which is not wanted here
					height: groupItem.bunched ? bunchView.height : Math.max(0, expandedList.implicitHeight - section.entryGap)

					Behavior on height {
						NumberAnimation {
							duration: 300
							easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
						}
					}

					// Stacked view: newest entry on top, two cards peeking out behind it
					Item {
						id: bunchView
						y: groupItem.bunched ? 0 : 6
						width: groupBody.width
						height: groupItem.cardHeight + 12
						opacity: groupItem.bunched ? 1 : 0
						visible: opacity > 0

						Behavior on opacity {
							NumberAnimation { duration: 180 }
						}

						Behavior on y {
							NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
						}

						// Clicking the stack expands the group. Declared first, so cards on top
						// still receive their own clicks (dismiss, actions).
						MouseArea {
							anchors.fill: bunchView
							onClicked: section.toggleGroup(groupItem.gkey)
						}

						Rectangle {
							x: 12
							y: groupItem.cardHeight + 0
							width: bunchView.width - 24
							height: 6
							bottomLeftRadius: 6
							bottomRightRadius: 6
							color: Theme.capsuleFill
							opacity: section.clearing ? 0 : 1

							Behavior on opacity {
								NumberAnimation { duration: 200 }
							}
						}

						Rectangle {
							x: 24
							y: groupItem.cardHeight + 6
							width: bunchView.width - 48
							height: 6
							bottomLeftRadius: 6
							bottomRightRadius: 6
							color: Theme.translucent(Theme.container)
							opacity: section.clearing ? 0 : 1

							Behavior on opacity {
								NumberAnimation { duration: 200 }
							}
						}

						Repeater {
							model: groupItem.group.entries.slice(0, 1)
							delegate: cardDelegate
							onItemAdded: (index, item) => groupItem.topCard = item
						}
					}

					// Expanded view: every entry, newest first. It is always built, so
					// switching views never waits for it and never pops.
					Column {
						id: expandedList
						y: groupItem.bunched ? -6 : 0
						width: groupBody.width
						spacing: 0
						opacity: groupItem.bunched ? 0 : 1
						visible: opacity > 0

						Behavior on opacity {
							NumberAnimation { duration: 180 }
						}

						Behavior on y {
							NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
						}

						Repeater {
							model: groupItem.group.entries
							delegate: cardDelegate
						}
					}
				}
			}
		}
	}

	// Shown when there is nothing to list. Follows the list itself, so it can never
	// appear on top of entries.
	Column {
		anchors.centerIn: groupList
		spacing: 8
		opacity: groupList.count === 0 ? 1 : 0
		visible: opacity > 0

		Behavior on opacity {
			NumberAnimation { duration: 250 }
		}

		Rectangle {
			anchors.horizontalCenter: parent.horizontalCenter
			width: 64
			height: 64
			radius: 32
			color: Theme.translucent(Theme.secondaryContainer)

			Text {
				anchors.centerIn: parent
				text: section.notifications.silent ? "\uF1F6" : "\uF0F3"
				color: Theme.secondaryContainerText
				font.family: Theme.font
				font.pixelSize: 28
			}
		}

		Text {
			anchors.horizontalCenter: parent.horizontalCenter
			text: "No notifications"
			color: Theme.textMuted
			font.family: Theme.font
			font.pixelSize: Theme.fontSize + 2
		}
	}
}
