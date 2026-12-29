import QtQuick
import QtQuick.Layouts
import qs.Common

Rectangle {
	id: section

	property string title: ""
	property bool fillsHeight: false

	default property alias content: area.data

	implicitWidth: layout.implicitWidth + 20
	implicitHeight: layout.implicitHeight + 20

	radius: Theme.radius + 4
	color: Theme.mantleFill

	ColumnLayout {
		id: layout
		anchors.fill: parent
		anchors.margins: 10
		spacing: 6

		Text {
			Layout.fillWidth: true
			visible: section.title !== ""
			text: section.title
			color: Theme.accent
			font.family: Theme.font
			font.pixelSize: Theme.fontSize
			font.bold: true
			textFormat: Text.PlainText
		}

		Item {
			id: area
			Layout.fillWidth: true
			Layout.fillHeight: true
			implicitHeight: section.fillsHeight ? 0 : childrenRect.height
		}
	}
}
