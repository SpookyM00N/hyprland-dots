import QtQuick
import ".."

// One action in the logout carousel: an icon, plus a label while focused
Rectangle {
	id: item

	property string icon
	property string label
	property string hotkey
	property bool focused: false

	signal hovered()
	signal activated()

	radius: 28
	color: focused ? Theme.accent : Theme.capsuleFill
	scale: area.pressed ? 0.97 : 1

	Behavior on width {
		NumberAnimation {
			duration: 220
			easing.type: Easing.OutCubic
		}
	}
	Behavior on color {
		ColorAnimation { duration: 120 }
	}
	Behavior on scale {
		NumberAnimation { duration: 90 }
	}

	// The action's shortcut key
	Text {
		anchors.horizontalCenter: parent.horizontalCenter
		anchors.bottom: parent.bottom
		anchors.bottomMargin: 14
		text: item.hotkey
		color: item.focused ? Theme.base : Theme.text
		opacity: 0.6
		font.family: Theme.font
		font.pixelSize: Theme.fontSize - 2
	}

	Column {
		anchors.centerIn: parent
		width: item.width - 16
		spacing: 8

		Text {
			width: parent.width
			horizontalAlignment: Text.AlignHCenter
			text: item.icon
			color: item.focused ? Theme.base : Theme.accent
			font.family: Theme.font
			font.pixelSize: item.focused ? 44 : 30
			renderType: Text.QtRendering
		}

		Text {
			width: parent.width
			visible: item.focused
			horizontalAlignment: Text.AlignHCenter
			text: item.label
			color: Theme.base
			font.family: Theme.font
			font.pixelSize: Theme.fontSize
			elide: Text.ElideRight
			textFormat: Text.PlainText
		}
	}

	MouseArea {
		id: area
		anchors.fill: parent
		hoverEnabled: true
		cursorShape: Qt.PointingHandCursor
		onEntered: item.hovered()
		onClicked: item.activated()
	}
}
