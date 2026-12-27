import QtQuick
import ".."
import "../Components"

// The audio panel, drawn inside the shared PanelHost shape. A slim tab bar sits across the top:
// Playback, Output and Input. The selected tab's label is accented, and an underline the width of the
// tab slides under it. Each tab has its own PanelSection below, faded in when selected.
Item {
	id: audioPanel
	height: host.audioHeight

	// Set by PanelHost
	required property var host

	// The tabs, left to right, and the selected one
	readonly property var tabs: ["Playback", "Output", "Input"]
	property int currentTab: 0

	readonly property int stripHeight: 40
	readonly property int indicatorHeight: 3
	readonly property int sectionRadius: Theme.radius + 4
	readonly property int edgeInset: Theme.gap

	// The contents of each tab
	Component {
		id: playbackPage
		Playback {}
	}

	Component {
		id: outputPage
		Output {}
	}

	Component {
		id: inputPage
		Input {}
	}

	// Slim section holding the tabs
	PanelSection {
		id: tabStrip
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: parent.top
		anchors.margins: audioPanel.edgeInset
		height: audioPanel.stripHeight
		fillsHeight: true
		radius: audioPanel.sectionRadius

		Item {
			id: tabBar
			anchors.fill: parent
			// PanelSection pads its contents by 10px; this takes the tabs out to its edges
			anchors.margins: -10

			readonly property real tabWidth: width / audioPanel.tabs.length

			Row {
				anchors.fill: parent

				Repeater {
					model: audioPanel.tabs

					delegate: Item {
						id: tab
						required property string modelData
						required property int index
						readonly property bool selected: index === audioPanel.currentTab

						width: tabBar.tabWidth
						height: tabBar.height

						// Hover and press feedback
						Rectangle {
							anchors.fill: parent
							anchors.margins: 4
							radius: audioPanel.sectionRadius - 4
							color: Theme.text
							opacity: tabMouse.pressed ? 0.12 : tabMouse.containsMouse ? 0.06 : 0
						}

						Text {
							anchors.centerIn: parent
							text: tab.modelData
							color: tab.selected ? Theme.accent : Theme.text
							opacity: tab.selected ? 1 : 0.7
							font.family: Theme.font
							font.pixelSize: Theme.fontSize
							font.weight: Font.Medium // same weight always, so labels do not shift

							Behavior on color {
								ColorAnimation { duration: 150 }
							}
						}

						MouseArea {
							id: tabMouse
							anchors.fill: parent
							hoverEnabled: true
							cursorShape: Qt.PointingHandCursor
							onClicked: audioPanel.currentTab = tab.index
						}
					}
				}
			}

			// Indicator under the selected tab
			Rectangle {
				// Pulled in at both ends to clear the strip's rounded corners
				readonly property int inset: Math.round(audioPanel.sectionRadius * 0.75)

				width: tabBar.tabWidth - 2 * inset
				height: audioPanel.indicatorHeight
				x: audioPanel.currentTab * tabBar.tabWidth + inset
				y: tabBar.height - height
				topLeftRadius: height
				topRightRadius: height
				color: Theme.accent

				Behavior on x {
					NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
				}
			}
		}
	}

	// Content for each tab
	Item {
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: tabStrip.bottom
		anchors.bottom: parent.bottom
		anchors.margins: audioPanel.edgeInset

		Repeater {
			model: audioPanel.tabs

			delegate: PanelSection {
				id: page
				required property string modelData
				required property int index

				anchors.fill: parent
				fillsHeight: true
				radius: audioPanel.sectionRadius
				opacity: index === audioPanel.currentTab ? 1 : 0
				visible: opacity > 0

				Behavior on opacity {
					NumberAnimation { duration: 150 }
				}

				Loader {
					anchors.fill: parent
					anchors.margins: 6
					sourceComponent: [playbackPage, outputPage, inputPage][page.index]
				}
			}
		}
	}
}
