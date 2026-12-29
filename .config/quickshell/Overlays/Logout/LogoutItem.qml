import QtQuick
import qs.Common

// One action in the logout carousel: an icon, plus a label while focused
Rectangle {
	id: item

	property string icon
	property string label
	property string hotkey
	property bool focused: false
	property bool armed: false // waiting for the second press; only changes the colours

	// Material roles: what is drawn on the focused item, normal or waiting to be confirmed
	readonly property color onFill: armed ? Theme.dangerContainerText : Theme.accentText

	signal hovered()
	signal activated()

	radius: 28
	color: armed && focused ? Theme.dangerContainer
		: focused ? Theme.accent : Theme.translucent(Theme.containerHighest)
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
		color: item.focused ? item.onFill : Theme.textMuted
		opacity: item.focused ? 0.7 : 1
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
			color: item.focused ? item.onFill : Theme.textMuted
			font.family: Theme.font
			font.pixelSize: item.focused ? 44 : 30
			renderType: Text.QtRendering
		}

		Text {
			width: parent.width
			visible: item.focused
			horizontalAlignment: Text.AlignHCenter
			text: item.label
			color: item.onFill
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
