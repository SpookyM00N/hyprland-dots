import QtQuick
import ".."

// Rounded pill that lays its children out in a row. Its fill is translucent so the
// bar's blur shows through; override `color` for a solid variant.
Rectangle {
	id: root

	default property alias content: row.data
	property alias spacing: row.spacing
	property int padding: 10

	implicitWidth: row.implicitWidth + padding * 2
	implicitHeight: Theme.capsuleHeight
	width: implicitWidth
	height: implicitHeight
	radius: height / 4
	color: Theme.capsuleExt

	Row {
		id: row
		anchors.centerIn: parent
		spacing: 8
	}
}
