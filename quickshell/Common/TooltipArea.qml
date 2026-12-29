import QtQuick
import qs.Common

// A hover area that shows a tooltip through the Tooltips service. Place it above the item
// it describes. It does not accept clicks, so they reach the items underneath it.
MouseArea {
	id: area

	// The window this area is in, such as the bar or the panel
	required property var host

	// The tooltip text
	property string text: ""

	hoverEnabled: true
	acceptedButtons: Qt.NoButton

	onEntered: Tooltips.show(area.host, area, area.text)
	onExited: Tooltips.hide(area)

	// Closes the tooltip if this area goes away while it is open
	Component.onDestruction: Tooltips.hide(area)
}
