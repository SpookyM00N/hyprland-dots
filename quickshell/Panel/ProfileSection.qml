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
	radius: Theme.radius * 4
	color: Theme.mantleFill
	border.width: 0.5
	border.color: Theme.capsule

	// Sized to the content, with no space above or below it
	implicitWidth: 380
	implicitHeight: profileRow.height

	// Profile data, read from the environment and standard files
	readonly property string username: Quickshell.env("USER") || ""
	property string hostname: ""
	property string distro: ""
	property string kernel: ""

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
		anchors.left: parent.left
		anchors.leftMargin: 10
		anchors.right: parent.right
		anchors.rightMargin: 10
		anchors.top: parent.top
		spacing: 8
		height: Math.max(iconText.implicitHeight, infoColumn.implicitHeight)

		// Icon box: as tall as the row, with the icon pinned to its top
		Item {
			id: iconBox
			width: iconText.implicitWidth
			height: profileRow.height

			Text {
				id: iconText
				anchors.top: parent.top
				text: "\uF2BE"
				color: Theme.accent
				font.family: Theme.font
				font.pixelSize: 40
				renderType: Text.NativeRendering
			}
		}

		// Text box: as tall as the row, with the text centred in it
		Item {
			id: infoBox
			width: profileRow.width - iconBox.width - profileRow.spacing
			height: profileRow.height

			Column {
				id: infoColumn
				width: infoBox.width
				height: implicitHeight
				y: (infoBox.height - height) / 2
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
					renderType: Text.NativeRendering
				}

				Text {
					width: parent.width
					text: profile.distro + "  " + profile.kernel
					color: Theme.text
					opacity: 0.6
					font.family: Theme.font
					font.pixelSize: Theme.fontSize - 2
					elide: Text.ElideRight
					textFormat: Text.PlainText
					renderType: Text.NativeRendering
				}
			}
		}
	}
}
