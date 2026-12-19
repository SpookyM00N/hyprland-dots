import QtQuick
import ".."

// One clipboard entry: its preview, with an x to delete it. Clicking the row copies it.
Rectangle {
	id: row

	property string preview

	// Draws the row as the one that Enter would copy
	property bool highlighted: false

	signal copyRequested()
	signal removeRequested()

	height: 52
	radius: Theme.radius + 2
	color: Theme.capsule
	border.width: 1
	border.color: highlighted || rowArea.containsMouse ? Theme.accent : Theme.capsule

	Behavior on border.color {
		ColorAnimation { duration: 120 }
	}

	Text {
		anchors.left: parent.left
		anchors.leftMargin: 14
		anchors.right: removeArea.left
		anchors.rightMargin: 8
		anchors.verticalCenter: parent.verticalCenter
		text: row.preview
		color: Theme.text
		font.family: Theme.font
		font.pixelSize: Theme.fontSize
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
		anchors.verticalCenter: parent.verticalCenter
		width: 36
		height: parent.height
		hoverEnabled: true
		cursorShape: Qt.PointingHandCursor
		onClicked: row.removeRequested()

		Text {
			anchors.centerIn: parent
			text: "\uF00D"
			color: removeArea.containsMouse ? Theme.accent : Theme.text
			font.family: Theme.font
			font.pixelSize: 12
			renderType: Text.NativeRendering
		}
	}
}
