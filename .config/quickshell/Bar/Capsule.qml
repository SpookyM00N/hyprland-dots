import QtQuick
import qs.Common

// Softly rounded rectangle that lays its children out in a row. Its fill is translucent so the
// bar's blur shows through; override `color` for a solid variant.
// Children are top-aligned by the Row: if their heights differ, give each one
// `anchors.verticalCenter: parent.verticalCenter`.
Rectangle {
	id: root

	default property alias content: row.data
	property alias spacing: row.spacing
	property int padding: 10

	implicitWidth: row.implicitWidth + padding * 2
	implicitHeight: Theme.capsuleHeight
	radius: 8
	color: Qt.alpha(Theme.secondaryContainer, 0.4)

	Row {
		id: row
		anchors.centerIn: parent
		spacing: 8
	}
}
