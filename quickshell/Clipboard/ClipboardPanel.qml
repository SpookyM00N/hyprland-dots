import QtQuick
import Quickshell
import ".."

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

	readonly property int controlHeight: 34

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
		anchors.margins: 10
		spacing: 8

		// Title, and the Clear button, styled like the notifications Clear all button
		Item {
			width: parent.width
			height: panel.controlHeight

			Text {
				id: title
				anchors.left: parent.left
				anchors.verticalCenter: parent.verticalCenter
				text: "Clipboard"
				color: Theme.accent
				font.family: Theme.font
				font.pixelSize: Theme.fontSize + 5
				font.bold: true
			}

			Text {
				anchors.left: title.right
				anchors.leftMargin: 10
				anchors.baseline: title.baseline
				text: panel.matches.length + (panel.matches.length === 1 ? " item" : " items")
				color: Theme.text
				opacity: 0.6
				font.family: Theme.font
				font.pixelSize: Theme.fontSize - 2
			}

			Rectangle {
				id: clearButton

				// After the first press, the button asks "Sure?" until it is pressed again
				property bool armed: false

				anchors.right: parent.right
				anchors.verticalCenter: parent.verticalCenter
				width: armed ? clearLabel.implicitWidth + 24 : height
				height: panel.controlHeight
				radius: Theme.radius
				color: Theme.capsule
				border.color: (clearArea.containsMouse || armed) && enabled ? Theme.accent : Theme.capsule
				border.width: 1
				enabled: history.entries.length > 0
				opacity: enabled ? 1 : 0.4
				scale: clearArea.pressed ? 0.95 : 1

				Behavior on border.color {
					ColorAnimation { duration: 120 }
				}

				Behavior on opacity {
					NumberAnimation { duration: 150 }
				}

				Behavior on scale {
					NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
				}

				Timer {
					id: disarmTimer
					interval: 3000
					onTriggered: clearButton.armed = false
				}

				Text {
					id: clearLabel
					anchors.centerIn: parent
					text: clearButton.armed ? "Sure?" : "\udb83\udc62"
					color: Theme.text
					font.family: Theme.font
					font.pixelSize: clearButton.armed ? Theme.fontSize : 20
					font.bold: true
					renderType: Text.NativeRendering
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

		// Search box
		Rectangle {
			width: parent.width
			height: panel.controlHeight
			radius: Theme.radius
			color: Theme.capsule
			border.width: 1
			border.color: searchInput.activeFocus ? Theme.accent : Theme.capsule

			Behavior on border.color {
				ColorAnimation { duration: 120 }
			}

			Text {
				anchors.left: parent.left
				anchors.leftMargin: 12
				anchors.verticalCenter: parent.verticalCenter
				text: "\ue68f"
				color: Theme.accent
				font.family: Theme.font
				font.pixelSize: 13
			}

			TextInput {
				id: searchInput
				anchors.fill: parent
				anchors.leftMargin: 36
				anchors.rightMargin: 34
				verticalAlignment: TextInput.AlignVCenter
				clip: true
				color: Theme.text
				selectionColor: Theme.accent
				selectedTextColor: Theme.base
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
					text: "Search"
					color: Theme.text
					opacity: 0.5
					font: searchInput.font
				}
			}

			// Empties the search box
			MouseArea {
				anchors.right: parent.right
				anchors.verticalCenter: parent.verticalCenter
				width: 34
				height: parent.height
				visible: searchInput.text !== ""
				cursorShape: Qt.PointingHandCursor
				onClicked: searchInput.text = ""

				Text {
					anchors.centerIn: parent
					text: "\uF00D"
					color: Theme.text
					font.family: Theme.font
					font.pixelSize: 12
				}
			}
		}

		// The history, newest first, inside a section
		PanelSection {
			width: parent.width
			height: parent.height - 2 * (panel.controlHeight + parent.spacing) - hint.height - parent.spacing
			fillsHeight: true
			radius: Theme.radius + 4

			ListView {
				id: list
				anchors.fill: parent
				clip: true
				spacing: 8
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
				color: Theme.accent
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
			color: Theme.text
			opacity: 0.5
			font.family: Theme.font
			font.pixelSize: Theme.fontSize - 3
		}
	}
}
