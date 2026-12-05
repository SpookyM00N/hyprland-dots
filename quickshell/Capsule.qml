import QtQuick

Rectangle {
	default property alias content: row.data
	implicitWidth: row.implicitWidth + 20
	width: implicitWidth
	height: 28
	radius: Theme.radius
	color: Theme.capsule

	Row {
		id: row
		anchors.centerIn: parent
		spacing:6
	}
}
