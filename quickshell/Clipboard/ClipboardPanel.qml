import QtQuick
import ".."

// The clipboard content of the panel, drawn inside the shared PanelHost shape. It lists the
// clipboard history in a section, with a search box. Clicking an entry copies it and closes the
// panel, and so does Enter, which copies the first match. The x deletes an entry, and the Clear
// button empties the history after a second press to confirm. Escape clears the search, and
// closes the panel when the search is already empty.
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
		if (showing)
			history.reload();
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
				anchors.left: parent.left
				anchors.verticalCenter: parent.verticalCenter
				text: "Clipboard"
				color: Theme.accent
				font.family: Theme.font
				font.pixelSize: Theme.fontSize + 5
				font.bold: true
			}

			Rectangle {
				id: clearButton

				// After the first press, the button asks "Sure?" until it is pressed again
				property bool armed: false

				anchors.right: parent.right
				anchors.verticalCenter: parent.verticalCenter
				width: clearLabel.implicitWidth + 38
				height: panel.controlHeight
				radius: Theme.radius * 2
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
			radius: Theme.radius * 2
			color: Theme.capsule
			border.width: 1
			border.color: searchInput.activeFocus ? Theme.accent : Theme.capsule

			Behavior on border.color {
				ColorAnimation { duration: 120 }
			}

			TextInput {
				id: searchInput
				anchors.fill: parent
				anchors.leftMargin: 14
				anchors.rightMargin: 14
				verticalAlignment: TextInput.AlignVCenter
				clip: true
				color: Theme.text
				selectionColor: Theme.accent
				selectedTextColor: Theme.base
				font.family: Theme.font
				font.pixelSize: Theme.fontSize

				onAccepted: {
					if (panel.matches.length > 0)
						panel.copyEntry(panel.matches[0]);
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
		}

		// The history, newest first, inside a section
		PanelSection {
			width: parent.width
			height: parent.height - 2 * (panel.controlHeight + parent.spacing)
			fillsHeight: true
			radius: Theme.radius * 4

			ListView {
				anchors.fill: parent
				clip: true
				spacing: 10
				model: panel.matches

				delegate: ClipboardRow {
					required property var modelData
					required property int index

					width: ListView.view.width
					preview: modelData.preview
					highlighted: index === 0 && panel.query !== ""

					onCopyRequested: panel.copyEntry(modelData)
					onRemoveRequested: history.remove(modelData)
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
	}
}
