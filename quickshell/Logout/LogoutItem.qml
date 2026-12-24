import QtQuick
import ".."

// One action in the logout carousel: an icon, plus a label while focused
Rectangle {
	id: item

	property string icon
	property string label
	property bool focused: false

	signal hovered()
	signal activated()

	radius: 28
	color: focused ? Theme.accent : Theme.capsuleFill

	Behavior on width {
		NumberAnimation {
			duration: 260
			easing.type: Easing.OutCubic
		}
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
		anchors.fill: parent
		hoverEnabled: true
		cursorShape: Qt.PointingHandCursor
		onEntered: item.hovered()
		onClicked: item.activated()
	}
}
