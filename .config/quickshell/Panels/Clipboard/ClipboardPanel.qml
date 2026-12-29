import QtQuick
import Quickshell
import qs.Common
import qs.Services

// The clipboard content of the panel, drawn inside the shared PanelHost shape. It lists the
// clipboard history in a section, with a search box. Clicking an entry copies it and closes the
// panel, and so does Enter, which copies the selected one. Up, Down, PageUp and PageDown move the
// selection. The x or Shift+Delete deletes an entry, and the Clear button empties the history
// after a second press to confirm. Escape clears the search, and closes the panel when the
// search is already empty.
Item {
	id: panel

	// Set by PanelHost
	required property var host

	// The panel is on screen and showing the clipboard
	readonly property bool showing: host.open && host.panel === "clipboard"

	// What the search box asks for, and the entries that match it
	readonly property string query: searchInput.text.trim().toLowerCase()
	readonly property var matches: query === ""
		? history.entries
		: history.entries.filter(entry => entry.preview.toLowerCase().includes(query))

	// Shown instead of the list when there is nothing to list
	readonly property string emptyText: {
		if (!history.loaded)
			return "";
		if (history.failed)
			return "Couldn't read the clipboard history.\nAre cliphist and wl-clipboard installed?";
		if (history.entries.length === 0)
			return "Clipboard history is empty.\nIs 'wl-paste --watch cliphist store' running?";
		if (matches.length === 0)
			return "Nothing matches your search.";
		return "";
	}

	readonly property int headerHeight: 28
	readonly property int searchHeight: 40

	implicitHeight: 462
	height: implicitHeight

	// Moves the selection, looping at both ends
	function move(step) {
		const count = matches.length;
		if (count === 0) return;
		list.currentIndex = ((list.currentIndex + step) % count + count) % count;
		list.positionViewAtIndex(list.currentIndex, ListView.Contain);
	}

	function resetSelection() {
		list.currentIndex = 0;
		list.positionViewAtBeginning();
	}

	// Deletes an entry and keeps the selection at the same place in the list
	function removeEntry(entry) {
		const index = list.currentIndex;
		history.remove(entry);
		list.currentIndex = Math.max(0, Math.min(index, matches.length - 1));
	}

	onQueryChanged: Qt.callLater(resetSelection)

	// Newly copied entries arrive above the old ones, so select the top once the reload lands
	property bool awaitingEntries: false
	onMatchesChanged: {
		if (!awaitingEntries) return;
		awaitingEntries = false;
		Qt.callLater(resetSelection);
	}

	function focusSearch() {
		searchInput.forceActiveFocus();
	}

	// Copies an entry, then closes the panel
	function copyEntry(entry) {
		history.copy(entry);
		host.hide();
	}

	// Reads the history afresh each time the clipboard is shown, including when it is
	// switched to from the notifications while the panel stays open
	onShowingChanged: {
		searchInput.text = "";
		clearButton.armed = false;
		if (showing) {
			resetSelection();
			awaitingEntries = true;
			history.reload();
		}
	}

	ClipboardHistory {
		id: history
	}

	Column {
		anchors.fill: parent
		anchors.margins: 8
		spacing: 6

		// Title, and the Clear all button, styled like the one in notifications
		Item {
			width: parent.width
			height: panel.headerHeight

			Text {
				id: title
				anchors.left: parent.left
				anchors.leftMargin: 4
				anchors.verticalCenter: parent.verticalCenter
				text: "Clipboard"
				color: Theme.text
				font.family: Theme.font
				font.pixelSize: Theme.fontSize + 2
				font.weight: Font.Medium
			}

			Text {
				anchors.left: title.right
				anchors.leftMargin: 8
				anchors.baseline: title.baseline
				text: panel.matches.length + (panel.matches.length === 1 ? " item" : " items")
				color: Theme.textMuted
				font.family: Theme.font
				font.pixelSize: Theme.fontSize - 2
			}

			// M3 text button. Once armed it fills with the danger container.
			Rectangle {
				id: clearButton

				// After the first press, the button asks to confirm until it is pressed again
				property bool armed: false

				anchors.right: parent.right
				anchors.verticalCenter: parent.verticalCenter
				width: clearLabel.implicitWidth + 24
				height: panel.headerHeight
				radius: clearArea.pressed ? 8 : height / 2
				color: armed ? Theme.translucent(Theme.dangerContainer) : "transparent"
				enabled: history.entries.length > 0
				opacity: enabled ? 1 : 0.38

				Behavior on color {
					ColorAnimation { duration: 150 }
				}

				Behavior on radius {
					NumberAnimation { duration: 150 }
				}

				Timer {
					id: disarmTimer
					interval: 3000
					onTriggered: clearButton.armed = false
				}

				// State layer
				Rectangle {
					anchors.fill: parent
					radius: parent.radius
					color: clearLabel.color
					opacity: clearArea.pressed ? 0.1 : clearArea.containsMouse ? 0.08 : 0
				}

				Text {
					id: clearLabel
					anchors.centerIn: parent
					text: clearButton.armed ? "Confirm clear" : "Clear all"
					color: clearButton.armed ? Theme.dangerContainerText : Theme.accent
					font.family: Theme.font
					font.pixelSize: Theme.fontSize
					font.weight: Font.Medium
				}

				MouseArea {
					id: clearArea
					anchors.fill: parent
					hoverEnabled: true
					cursorShape: Qt.PointingHandCursor
					enabled: clearButton.enabled

					onClicked: {
						if (!clearButton.armed) {
							clearButton.armed = true;
							disarmTimer.restart();
						} else {
							clearButton.armed = false;
							history.clear();
						}
					}
				}
			}
		}

		// M3 search bar
		Rectangle {
			width: parent.width
			height: panel.searchHeight
			radius: height / 2
			color: Theme.capsuleFill

			Text {
				anchors.left: parent.left
				anchors.leftMargin: 14
				anchors.verticalCenter: parent.verticalCenter
				text: "\ue68f"
				color: Theme.textMuted
				font.family: Theme.font
				font.pixelSize: 13
			}

			TextInput {
				id: searchInput
				anchors.fill: parent
				anchors.leftMargin: 40
				anchors.rightMargin: 40
				verticalAlignment: TextInput.AlignVCenter
				clip: true
				color: Theme.text
				selectionColor: Theme.accent
				selectedTextColor: Theme.accentText
				font.family: Theme.font
				font.pixelSize: Theme.fontSize

				onAccepted: {
					const entry = panel.matches[list.currentIndex];
					if (entry)
						panel.copyEntry(entry);
				}

				Keys.onPressed: (event) => {
					if (event.key === Qt.Key_Up)
						panel.move(-1);
					else if (event.key === Qt.Key_Down)
						panel.move(1);
					else if (event.key === Qt.Key_PageUp)
						panel.move(-Math.min(5, list.currentIndex));
					else if (event.key === Qt.Key_PageDown)
						panel.move(Math.min(5, panel.matches.length - 1 - list.currentIndex));
					else if (event.key === Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier)
							&& panel.matches[list.currentIndex])
						panel.removeEntry(panel.matches[list.currentIndex]);
					else
						return;
					event.accepted = true;
				}

				Keys.onEscapePressed: {
					if (text !== "")
						text = "";
					else
						panel.host.hide();
				}

				Text {
					anchors.fill: parent
					verticalAlignment: Text.AlignVCenter
					visible: searchInput.text === ""
					text: "Search clipboard"
					color: Theme.textMuted
					font: searchInput.font
				}
			}

			// Empties the search box
			MouseArea {
				id: resetArea
				anchors.right: parent.right
				anchors.rightMargin: 6
				anchors.verticalCenter: parent.verticalCenter
				width: 28
				height: 28
				visible: searchInput.text !== ""
				hoverEnabled: true
				cursorShape: Qt.PointingHandCursor
				onClicked: searchInput.text = ""

				Rectangle {
					anchors.fill: parent
					radius: width / 2
					color: Theme.text
					opacity: resetArea.pressed ? 0.1 : resetArea.containsMouse ? 0.08 : 0
				}

				Text {
					anchors.centerIn: parent
					text: "\uF00D"
					color: Theme.textMuted
					font.family: Theme.font
					font.pixelSize: 12
				}
			}
		}

		// The history, newest first, inside a section
		PanelSection {
			width: parent.width
			height: parent.height - panel.headerHeight - panel.searchHeight - hint.height - 3 * parent.spacing
			fillsHeight: true
			radius: 20

			ListView {
				id: list
				anchors.fill: parent
				clip: true
				spacing: 2
				boundsBehavior: Flickable.StopAtBounds
				model: ScriptModel { values: panel.matches }

				delegate: ClipboardRow {
					required property var modelData
					required property int index

					width: ListView.view.width
					entryId: modelData.id
					preview: modelData.preview
					thumbDir: history.thumbDir
					selected: ListView.isCurrentItem
					first: index === 0
					last: index === ListView.view.count - 1

					onCopyRequested: panel.copyEntry(modelData)
					onRemoveRequested: panel.removeEntry(modelData)
				}
			}

			// Shown when there is nothing to list
			Text {
				anchors.centerIn: parent
				visible: panel.emptyText !== ""
				width: parent.width - 20
				horizontalAlignment: Text.AlignHCenter
				wrapMode: Text.Wrap
				text: panel.emptyText
				color: Theme.textMuted
				font.family: Theme.font
				font.pixelSize: Theme.fontSize
			}
		}

		Text {
			id: hint
			width: parent.width
			horizontalAlignment: Text.AlignHCenter
			elide: Text.ElideRight
			text: "↑↓ select  ·  Enter copy  ·  Shift+Del delete"
			color: Theme.textMuted
			font.family: Theme.font
			font.pixelSize: Theme.fontSize - 3
		}
	}
}
