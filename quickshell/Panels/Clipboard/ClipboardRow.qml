import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common

// One clipboard entry, drawn as an M3 list item: a type symbol or image thumbnail, its preview, and an x to delete it.
// Clicking the row copies it.
Rectangle {
	id: row

	property string entryId
	property string preview
	property string thumbDir

	// Draws the row as the one that Enter would copy
	property bool selected: false

	// Position in the list: the outer corners are large, joined corners small
	property bool first: false
	property bool last: false

	signal copyRequested()
	signal removeRequested()

	// cliphist shows images as "[[ binary data 12 KiB png 800x600 ]]"
	readonly property var image: preview.match(/^\[\[ binary data (.+?) (png|jpe?g|bmp|gif|webp) (\d+x\d+) \]\]$/)
	readonly property bool isImage: image !== null
	readonly property bool isLink: /^https?:\/\/\S+$/.test(preview.trim())
	readonly property color foreground: selected ? Theme.secondaryContainerText : Theme.text

	// Set once the thumbnail has been written
	property string thumbSource: ""

	height: isImage ? 64 : 44
	topLeftRadius: first || selected ? 16 : 4
	topRightRadius: topLeftRadius
	bottomLeftRadius: last || selected ? 16 : 4
	bottomRightRadius: bottomLeftRadius
	color: selected ? Theme.translucent(Theme.secondaryContainer) : Theme.capsuleFill

	Behavior on topLeftRadius {
		NumberAnimation { duration: 150 }
	}

	Behavior on bottomLeftRadius {
		NumberAnimation { duration: 150 }
	}

	// Hover and press state layer
	Rectangle {
		anchors.fill: parent
		topLeftRadius: row.topLeftRadius
		topRightRadius: row.topRightRadius
		bottomLeftRadius: row.bottomLeftRadius
		bottomRightRadius: row.bottomRightRadius
		color: row.foreground
		opacity: rowArea.pressed ? 0.1 : rowArea.containsMouse || removeArea.containsMouse ? 0.08 : 0
	}

	Component.onCompleted: {
		if (isImage && thumbDir !== "" && /^\d+$/.test(entryId))
			decode.running = true;
	}

	// The id and paths are passed as arguments, never built into the script
	Process {
		id: decode
		command: ["sh", "-c", "umask 077; mkdir -p \"$1\" && cliphist decode \"$2\" > \"$1/$2\"",
			"sh", row.thumbDir, row.entryId]
		onExited: (exitCode) => {
			if (exitCode === 0)
				row.thumbSource = "file://" + row.thumbDir + "/" + row.entryId;
		}
	}

	// Type symbol, or the thumbnail for images
	Item {
		id: leading
		anchors.left: parent.left
		anchors.leftMargin: 10
		anchors.verticalCenter: parent.verticalCenter
		width: row.isImage ? 72 : 28
		height: row.isImage ? 52 : 28

		// Circle behind the type symbol
		Rectangle {
			anchors.centerIn: parent
			width: 28
			height: 28
			radius: 14
			visible: thumb.status !== Image.Ready
			color: row.selected ? Theme.accent : Theme.translucent(Theme.secondaryContainer)
		}

		Text {
			anchors.centerIn: parent
			visible: thumb.status !== Image.Ready
			text: row.isImage ? "\uf03e" : row.isLink ? "\uf0c1" : "\uf036"
			color: row.selected ? Theme.accentText : Theme.secondaryContainerText
			font.family: Theme.font
			font.pixelSize: 13
		}

		Image {
			id: thumb
			anchors.fill: parent
			source: row.thumbSource
			sourceSize: Qt.size(160, 120)
			fillMode: Image.PreserveAspectFit
			asynchronous: true
			cache: false // ids are reused after the history is cleared
		}
	}

	Text {
		anchors.left: leading.right
		anchors.leftMargin: 10
		anchors.right: removeArea.left
		anchors.rightMargin: 6
		anchors.verticalCenter: parent.verticalCenter
		text: row.isImage ? "Image\n" + row.image[3] + " · " + row.image[1] : row.preview.trim()
		color: row.foreground
		font.family: Theme.font
		font.pixelSize: Theme.fontSize
		wrapMode: Text.Wrap
		maximumLineCount: 2
		elide: Text.ElideRight
		textFormat: Text.PlainText
	}

	MouseArea {
		id: rowArea
		anchors.fill: parent
		hoverEnabled: true
		cursorShape: Qt.PointingHandCursor
		onClicked: row.copyRequested()
	}

	// Declared after the row's area, so it sits on top of it
	MouseArea {
		id: removeArea
		anchors.right: parent.right
		anchors.rightMargin: 6
		anchors.verticalCenter: parent.verticalCenter
		width: 28
		height: 28
		hoverEnabled: true
		cursorShape: Qt.PointingHandCursor
		onClicked: row.removeRequested()

		Rectangle {
			anchors.fill: parent
			radius: width / 2
			color: row.foreground
			opacity: removeArea.pressed ? 0.1 : removeArea.containsMouse ? 0.08 : 0
		}

		Text {
			anchors.centerIn: parent
			text: "\uF00D"
			color: row.selected ? row.foreground : Theme.textMuted
			font.family: Theme.font
			font.pixelSize: 12
			renderType: Text.NativeRendering
		}
	}
}
