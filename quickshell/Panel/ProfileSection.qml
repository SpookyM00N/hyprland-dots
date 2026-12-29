import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../Components"

// The profile section: a large user icon on the left, at the top. The user and host
// name are bold, with the distro and kernel below in a smaller, faded font. The text
// is centred vertically against the icon. Drawn as its own rectangle, with no vertical
// padding, so it sits tight around its content. Styled to match the other panel sections.
Rectangle {
	id: profile
	radius: Theme.radius + 4
	color: Theme.mantleFill
	border.width: 0.5
	border.color: Theme.outlineVariant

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
		height: 52
		spacing: 12

		// The picture from ~/Pictures/.profilepic, or a symbol if there is none
		Rectangle {
			id: avatar
			width: 52
			height: 52
			radius: Theme.radius
			color: Theme.accentContainer

			Text {
				anchors.centerIn: parent
				visible: face.status !== Image.Ready
				text: "\uF2BE"
				color: Theme.accentContainerText
				font.family: Theme.font
				font.pixelSize: 32
			}

			Image {
				id: face
				anchors.fill: parent
				anchors.margins: 3
				source: "file://" + Quickshell.env("HOME") + "/Pictures/.profilepic"
				sourceSize: Qt.size(96, 96)
				fillMode: Image.PreserveAspectCrop
				asynchronous: true
			}
		}

		Column {
			width: profileRow.width - avatar.width - profileRow.spacing
			anchors.verticalCenter: parent.verticalCenter
			spacing: 4

			Text {
				width: parent.width
				text: profile.username + "@" + profile.hostname
				color: Theme.text
				font.family: Theme.font
				font.pixelSize: Theme.fontSize + 3
				font.bold: true
				elide: Text.ElideRight
				textFormat: Text.PlainText
			}

			Text {
				width: parent.width
				text: [profile.distro, profile.kernel, profile.uptime].filter(part => part !== "").join("  ·  ")
				color: Theme.textMuted
				font.family: Theme.font
				font.pixelSize: Theme.fontSize - 2
				elide: Text.ElideRight
				textFormat: Text.PlainText
			}
		}
	}
}
