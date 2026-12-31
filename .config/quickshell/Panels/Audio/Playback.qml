import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.Bar
import qs.Common

// Playback tab functionality. At the top, the system sounds slider sets the default output's
// volume. Below it, every app that is playing audio is listed with its icon, the output it
// plays on, and its own volume slider.
Item {
	id: playback

	// The default output, from the same Audio service the bar uses
	AudioButton {
		id: audio
	}

	// Apps playing audio. Quickshell marks playback streams as sinks; recording streams are not.
	readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream && n.isSink && n.audio)

	// Keeps the stream and sink properties live, so volumes and names update
	PwObjectTracker {
		objects: playback.streams.concat([audio.sink]).filter(o => o)
	}

	// The name shown for an app, from the first of these that is set
	function appName(node) {
		return node.properties["application.name"] || node.nickname || node.description
			|| node.name || "Unknown app";
	}

	// What the stream is playing (often the tab or track title). Some apps only report a
	// generic name; if such an app has several streams, they are numbered instead.
	function streamTitle(node) {
		const title = (node.properties["media.name"] || "").trim();
		const app = appName(node);
		const generic = ["playback", "audiostream", "audio stream", "playback stream", app.toLowerCase()];
		if (title && !generic.includes(title.toLowerCase())) return title;

		const same = streams.filter(n => appName(n) === app);
		return same.length > 1 ? "Stream " + (same.indexOf(node) + 1) : "";
	}

	// "App · title", or just the app name when there is nothing to add
	function streamLabel(node) {
		const title = streamTitle(node);
		return title ? appName(node) + " · " + title : appName(node);
	}

	// The app's icon, or "" when none is found
	function appIcon(node) {
		const props = node.properties;
		const ids = [props["application.process.binary"], props["application.name"], node.name]
			.filter(id => id);
		const icons = [props["application.icon-name"]]
			.concat(ids.map(id => DesktopEntries.heuristicLookup(id)?.icon), ids);

		for (const icon of icons) {
			if (!icon) continue;
			if (icon.startsWith("/")) return "file://" + icon;
			const path = Quickshell.iconPath(icon, true);
			if (path !== "") return path;
		}
		return "";
	}

	// The device the app's stream is connected to
	function outputName(node) {
		const link = Pipewire.linkGroups.values.find(group => group.source === node);
		const target = link?.target;
		return target ? (target.description || target.nickname || target.name) : "Not connected";
	}

	// System sounds: the label and the slider for the default output
	Text {
		id: systemLabel
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: parent.top
		text: "System sounds"
		color: Theme.accent
		font.family: Theme.font
		font.pixelSize: Theme.fontSize
		font.bold: true
		elide: Text.ElideRight
		textFormat: Text.PlainText
	}

	VolumeSlider {
		id: systemSlider
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: systemLabel.bottom
		anchors.topMargin: 6
		enabled: audio.sink !== null
		value: audio.sinkVolume
		onMoved: (v) => {
			if (audio.sink) audio.sink.audio.volume = v;
		}
	}

	// Divider between system sounds and the apps
	Rectangle {
		id: sectionDivider
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: systemSlider.bottom
		anchors.topMargin: 12
		height: 1
		color: Qt.alpha(Theme.text, 0.2)
	}

	// Apps playing audio: the label, then a slider for each app
	Text {
		id: appsLabel
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: sectionDivider.bottom
		anchors.topMargin: 12
		text: playback.streams.length > 0 ? "Apps playing audio" : "Nothing is playing"
		color: Theme.accent
		font.family: Theme.font
		font.pixelSize: Theme.fontSize
		font.bold: true
		elide: Text.ElideRight
		textFormat: Text.PlainText
	}

	ListView {
		id: appList
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: appsLabel.bottom
		anchors.topMargin: 6
		anchors.bottom: parent.bottom
		clip: true
		spacing: 21
		model: playback.streams

		delegate: Item {
			id: row
			required property var modelData
			required property int index

			width: ListView.view.width
			height: details.height

			// Divider above every app but the first, in the middle of the gap between rows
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

				Image {
					id: appImage
					anchors.fill: parent
					sourceSize: Qt.size(32, 32)
					fillMode: Image.PreserveAspectFit
					source: playback.appIcon(row.modelData)
				}

				// Letter shown when there is no usable icon
				Rectangle {
					anchors.fill: parent
					visible: appImage.source.toString() === "" || appImage.status === Image.Error
					radius: 8
					color: Theme.capsule

					Text {
						anchors.centerIn: parent
						text: playback.appName(row.modelData).charAt(0).toUpperCase()
						color: Theme.accent
						font.family: Theme.font
						font.pixelSize: 16
						textFormat: Text.PlainText
					}
				}
			}

			Column {
				id: details
				anchors.left: iconBox.right
				anchors.leftMargin: 10
				anchors.right: parent.right
				spacing: 2

				Text {
					width: parent.width
					text: playback.streamLabel(row.modelData)
					color: Theme.text
					font.family: Theme.font
					font.pixelSize: Theme.fontSize
					elide: Text.ElideRight
					textFormat: Text.PlainText
				}

				Text {
					width: parent.width
					text: "Playing on " + playback.outputName(row.modelData)
					color: Theme.text
					opacity: 0.6
					font.family: Theme.font
					font.pixelSize: Theme.fontSize - 2
					elide: Text.ElideRight
					textFormat: Text.PlainText
				}

				VolumeSlider {
					width: parent.width
					value: row.modelData.audio.volume
					onMoved: (v) => {
						row.modelData.audio.volume = v;
					}
				}
			}
		}
	}
}
