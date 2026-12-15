import QtQuick
import ".."

Rectangle {
	default property alias content: row.data
	implicitWidth: row.implicitWidth + 20
	width: implicitWidth
	height: Theme.barHeight - 10
	radius: height / 4
	color: Theme.capsule

	Row {
		id: row
		anchors.centerIn: parent
		spacing: 8
	}
}
