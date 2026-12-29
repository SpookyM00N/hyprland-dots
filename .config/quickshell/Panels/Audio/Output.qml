import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.Common

// Output tab. Every output device is listed with its icon, status and volume slider. The radio
// button, or a click on the name, makes a device the default output. Devices whose sound card
// profile has no output are greyed out; the Profile box turns a device's output on or off.
// Card profiles come from pactl.
Item {
	id: output

	// Output devices: audio sinks that are not app streams
	readonly property var sinks: Pipewire.nodes.values.filter(n => !n.isStream && n.isSink && n.audio)

	// Sound cards and their profiles, as reported by pactl
	property var cards: []

	// The profile each card had before it was turned off here
	property var lastProfile: ({})

	// One row per active hardware output, then one per card whose output is turned off
	readonly property var rows: {
		// Sinks without a sound card (virtual devices) are left out
		const active = sinks.map(node => ({ node: node, card: cardFor(node) }))
			.filter(row => row.card !== null);
		const disabled = cards
			.filter(card => outputProfiles(card).length > 0 && !hasOutput(card)
				&& !active.some(row => row.card.name === card.name))
			.map(card => ({ node: null, card: card }));
		return active.concat(disabled);
	}

	// Keeps the device properties live, so volumes and names update
	PwObjectTracker {
		objects: output.sinks
	}

	Process {
		id: listCards
		command: ["pactl", "-f", "json", "list", "cards"]
		environment: ({ LC_ALL: "C" })
		stdout: StdioCollector {
			onStreamFinished: {
				try {
					output.cards = JSON.parse(text);
				} catch (e) {
					console.warn("output: could not read sound cards:", e);
				}
			}
		}
	}

	// Refreshes when a card changes, including changes made by other programs
	Process {
		command: ["pactl", "subscribe"]
		environment: ({ LC_ALL: "C" })
		running: output.visible
		stdout: SplitParser {
			onRead: line => {
				if (line.includes(" on card ")) refreshDelay.restart();
			}
		}
	}

	Timer {
		id: refreshDelay
		interval: 150
		onTriggered: listCards.running = true
	}

	onVisibleChanged: if (visible) refreshDelay.restart()
	Component.onCompleted: refreshDelay.restart()

	// The card a sink belongs to, or null if it has none
	function cardFor(node) {
		const id = node.properties["device.id"];
		const address = (node.name || "").replace(/:/g, "_");
		return cards.find(card => {
			if (id && String(card.properties["object.id"]) === String(id)) return true;
			const suffix = card.name.slice(card.name.indexOf(".") + 1).replace(/:/g, "_");
			return address.includes("_output." + suffix);
		}) ?? null;
	}

	// Names of a card's profiles that provide an output, best first
	function outputProfiles(card) {
		const profiles = card.profiles;
		return Object.keys(profiles)
			.filter(name => profiles[name].sinks > 0)
			.sort((a, b) => (profiles[b].available !== false) - (profiles[a].available !== false)
				|| profiles[b].priority - profiles[a].priority);
	}

	function hasOutput(card) {
		return (card.profiles[card.active_profile]?.sinks ?? 0) > 0;
	}

	// Picks a profile that changes this direction only, leaving the other as it is
	function setEnabled(card, enabled) {
		const profiles = card.profiles;
		const otherOn = (profiles[card.active_profile]?.sources ?? 0) > 0;
		const matches = name => name !== undefined && profiles[name] !== undefined
			&& (profiles[name].sources > 0) === otherOn;
		let target;

		if (enabled) {
			const previous = lastProfile[card.name];
			const candidates = outputProfiles(card);
			target = matches(previous) ? previous : candidates.find(matches) ?? candidates[0];
		} else {
			lastProfile[card.name] = card.active_profile;
			// Without a profile for the other direction alone, the whole card is switched off
			target = Object.keys(profiles)
				.filter(name => profiles[name].sinks === 0 && matches(name)
					&& profiles[name].available !== false)
				.sort((a, b) => profiles[b].priority - profiles[a].priority)[0] ?? "off";
		}

		if (target)
			Quickshell.execDetached(["pactl", "set-card-profile", card.name, target]);
	}

	function deviceName(row) {
		if (row.node)
			return row.node.description || row.node.nickname || row.node.name || "Unknown device";
		return row.card.properties["device.description"] || row.card.name;
	}

	// The device's icon from the icon theme, or "" when none is found
	function deviceIcon(row) {
		const props = row.node ? row.node.properties : row.card.properties;
		const icon = props["device.icon-name"] || props["device.icon_name"];
		return icon ? Quickshell.iconPath(icon, true) : "";
	}

	Text {
		id: label
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: parent.top
		text: output.rows.length > 0 ? "Output devices" : "No output devices found"
		color: Theme.accent
		font.family: Theme.font
		font.pixelSize: Theme.fontSize
		font.bold: true
		elide: Text.ElideRight
		textFormat: Text.PlainText
	}

	ListView {
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: label.bottom
		anchors.topMargin: 6
		anchors.bottom: parent.bottom
		clip: true
		spacing: 21
		model: output.rows

		delegate: Item {
			id: row
			required property var modelData
			required property int index
			readonly property var node: modelData.node
			readonly property var card: modelData.card
			readonly property bool deviceOn: node !== null
			readonly property bool isDefault: deviceOn && node === Pipewire.defaultAudioSink

			width: ListView.view.width
			height: details.height

			// Divider above every device but the first
			Rectangle {
				visible: row.index > 0
				y: -11
				width: parent.width
				height: 1
				color: Qt.alpha(Theme.text, 0.2)
			}

			Item {
				id: iconBox
				width: 32
				height: 32
				anchors.left: parent.left
				anchors.top: parent.top
				opacity: row.deviceOn ? 1 : 0.4

				Image {
					id: deviceImage
					anchors.fill: parent
					sourceSize: Qt.size(32, 32)
					fillMode: Image.PreserveAspectFit
					source: output.deviceIcon(row.modelData)
				}

				// Speaker symbol shown when there is no usable icon
				Rectangle {
					anchors.fill: parent
					visible: deviceImage.source.toString() === "" || deviceImage.status === Image.Error
					radius: 8
					color: Theme.capsule

					Text {
						anchors.centerIn: parent
						text: "\uf028"
						color: Theme.accent
						font.family: Theme.font
						font.pixelSize: 16
					}
				}
			}

			Column {
				id: details
				anchors.left: iconBox.right
				anchors.leftMargin: 10
				anchors.right: parent.right
				spacing: 2

				// Name, status and radio button. Clicking any of them selects the device.
				Item {
					width: parent.width
					height: names.height
					opacity: row.deviceOn ? 1 : 0.4

					Column {
						id: names
						anchors.left: parent.left
						anchors.right: radio.left
						anchors.rightMargin: 10
						spacing: 2

						Text {
							width: parent.width
							text: output.deviceName(row.modelData)
							color: Theme.text
							font.family: Theme.font
							font.pixelSize: Theme.fontSize
							elide: Text.ElideRight
							textFormat: Text.PlainText
						}

						Text {
							width: parent.width
							text: !row.deviceOn ? "Disabled" : row.isDefault ? "Default output" : "Available"
							color: row.isDefault ? Theme.accent : Theme.text
							opacity: row.isDefault ? 1 : 0.6
							font.family: Theme.font
							font.pixelSize: Theme.fontSize - 2
						}
					}

					// Material 3 radio button
					Rectangle {
						id: radio
						anchors.right: parent.right
						anchors.rightMargin: 2
						anchors.verticalCenter: parent.verticalCenter
						width: 20
						height: 20
						radius: 10
						color: "transparent"
						border.width: 2
						border.color: row.isDefault ? Theme.accent : Qt.alpha(Theme.text, 0.6)

						Rectangle {
							anchors.centerIn: parent
							width: 10
							height: 10
							radius: 5
							color: Theme.accent
							visible: row.isDefault
						}
					}

					MouseArea {
						anchors.fill: parent
						enabled: row.deviceOn
						cursorShape: Qt.PointingHandCursor
						onClicked: Pipewire.preferredDefaultAudioSink = row.node
					}
				}

				VolumeSlider {
					width: parent.width
					enabled: row.deviceOn
					opacity: row.deviceOn ? 1 : 0.4
					value: row.node?.audio?.volume ?? 0
					onMoved: (v) => {
						if (row.node) row.node.audio.volume = v;
					}
				}

				// Turns this device's output on or off
				Item {
					width: profileRow.width
					height: 24

					Row {
						id: profileRow
						anchors.verticalCenter: parent.verticalCenter
						spacing: 8

						Text {
							anchors.verticalCenter: parent.verticalCenter
							text: "Profile:"
							color: Theme.text
							font.family: Theme.font
							font.pixelSize: Theme.fontSize - 2
						}

						// Material 3 checkbox
						Rectangle {
							anchors.verticalCenter: parent.verticalCenter
							width: 18
							height: 18
							radius: 3
							color: row.deviceOn ? Theme.accent : "transparent"
							border.width: 2
							border.color: row.deviceOn ? Theme.accent : Qt.alpha(Theme.text, 0.6)

							Text {
								anchors.centerIn: parent
								visible: row.deviceOn
								text: "\uf00c"
								color: Theme.base
								font.family: Theme.font
								font.pixelSize: 11
							}
						}

						Text {
							anchors.verticalCenter: parent.verticalCenter
							text: row.deviceOn ? "Enabled" : "Disabled"
							color: Theme.text
							opacity: 0.6
							font.family: Theme.font
							font.pixelSize: Theme.fontSize - 2
						}
					}

					MouseArea {
						anchors.fill: parent
						cursorShape: Qt.PointingHandCursor
						onClicked: output.setEnabled(row.card, !row.deviceOn)
					}
				}
			}
		}
	}
}
