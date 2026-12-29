import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import ".."
import "../Components"

// The profile section: a round avatar beside the user and host name, with the distro,
// kernel and uptime below. An M3 filled card, styled to match the other panel sections.
Rectangle {
	id: profile
	radius: 20
	color: Theme.mantleFill

	// Sized to the content, with no space above or below it
	implicitWidth: 380
	implicitHeight: profileRow.height + 20

	// Profile data, read from the environment and standard files
	readonly property string username: Quickshell.env("USER") || ""
	property string hostname: ""
	property string distro: ""
	property string kernel: ""
	property string uptime: ""

	FileView {
		id: uptimeFile
		path: "/proc/uptime"
		onLoaded: {
			const s = parseFloat(text());
			const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
			profile.uptime = "up " + (d > 0 ? d + "d " : "") + (h > 0 ? h + "h " : "") + m + "m";
		}
	}

	Timer {
		interval: 60000
		running: profile.visible
		repeat: true
		triggeredOnStart: true
		onTriggered: uptimeFile.reload()
	}

	// The kernel's hostname always exists. /etc/hostname is missing on some systems.
	FileView {
		path: "/proc/sys/kernel/hostname"
		onLoaded: profile.hostname = text().trim()
	}

	FileView {
		path: "/etc/os-release"
		onLoaded: {
			const m = text().match(/^PRETTY_NAME="?([^"\n]+)"?/m);
			profile.distro = m ? m[1] : "";
		}
	}

	FileView {
		path: "/proc/sys/kernel/osrelease"
		onLoaded: profile.kernel = text().trim()
	}

	Row {
		id: profileRow
		x: 10
		y: 10
		width: parent.width - 20
		height: Math.max(avatar.height, details.implicitHeight)
		spacing: 12

		// The picture from ~/Pictures/.profilepic, or a symbol if there is none
		Rectangle {
			id: avatar
			anchors.verticalCenter: parent.verticalCenter
			width: 40
			height: 40
			radius: width / 2
			color: Theme.translucent(Theme.secondaryContainer)

			Text {
				anchors.centerIn: parent
				visible: face.status !== Image.Ready
				text: "\uF2BE"
				color: Theme.secondaryContainerText
				font.family: Theme.font
				font.pixelSize: 24
			}

			// Hidden: it is drawn through the circular mask below
			Image {
				id: face
				anchors.fill: parent
				visible: false
				source: "file://" + Quickshell.env("HOME") + "/Pictures/.profilepic"
				sourceSize: Qt.size(112, 112)
				fillMode: Image.PreserveAspectCrop
				asynchronous: true
			}

			Rectangle {
				id: faceMask
				anchors.fill: parent
				radius: width / 2
				visible: false
				layer.enabled: true
			}

			MultiEffect {
				anchors.fill: parent
				visible: face.status === Image.Ready
				source: face
				maskEnabled: true
				maskSource: faceMask
				maskThresholdMin: 0.5
				maskSpreadAtMin: 1
			}
		}

		Column {
			id: details
			width: profileRow.width - avatar.width - profileRow.spacing
			anchors.verticalCenter: parent.verticalCenter
			spacing: 2

			Text {
				width: parent.width
				text: profile.username + "@" + profile.hostname
				color: Theme.text
				font.family: Theme.font
				font.pixelSize: Theme.fontSize + 2
				font.weight: Font.Medium
				elide: Text.ElideRight
				textFormat: Text.PlainText
			}

			Text {
				width: parent.width
				text: [profile.distro, profile.kernel, profile.uptime].filter(part => part !== "").join("  ·  ")
				color: Theme.textMuted
				font.family: Theme.font
				font.pixelSize: Theme.fontSize - 2
				wrapMode: Text.Wrap
				maximumLineCount: 1
				elide: Text.ElideRight
				textFormat: Text.PlainText
			}
		}
	}
}
