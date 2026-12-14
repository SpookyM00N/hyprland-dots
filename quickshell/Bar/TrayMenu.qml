import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."
Scope {
	id: trayMenu

	property var menu: null
	property real anchorX: 0
	property bool open: false

	function close() {
		open = false;
	}

	// Full-screen click catcher, on a lower layer than the menu
	PanelWindow {
		visible: trayMenu.open
		color: "transparent"
		anchors {
			top: true
			bottom: true
			left: true
			right: true
		}
		WlrLayershell.layer: WlrLayer.Top

		MouseArea {
			anchors.fill: parent
			onClicked: {
				console.log("dismiss clicked");
				trayMenu.close();
			}
		}
	}

	// The menu, on the Overlay layer so it sits above the click catcher
	PanelWindow {
		id: menuWin
		visible: trayMenu.open
		color: "transparent"
		implicitWidth: layout.implicitWidth + 8
		implicitHeight: layout.implicitHeight + 8

		anchors {
			top: true
			left: true
		}
		margins {
			top: Theme.gap 
			left: { 
				const scr = menuWin.screen ? menuWin.screen.width : 0;
				const centered = trayMenu.anchorX - menuWin.implicitWidth / 2;
				if (scr === 0) return Math.max(Theme.gap, centered);
				return Math.max(Theme.gap, Math.min(centered, scr - menuWin.implicitWidth - Theme.gap));
			}
		}

		WlrLayershell.layer: WlrLayer.Overlay
		WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

		onVisibleChanged: {
			if (visible)
				Qt.callLater(() => focusScope.forceActiveFocus());
		}

		Rectangle {
			anchors.fill: parent
			color: Theme.capsule
			radius: Theme.radius

			FocusScope {
				id: focusScope
				anchors.fill: parent
				focus: true

				Keys.onEscapePressed: trayMenu.close()

				QsMenuOpener {
					id: opener
					menu: trayMenu.menu
				}

				ColumnLayout {
					id: layout
					x: 4
					y: 4
					width: menuWin.implicitWidth - 8
					spacing: 2

					Repeater {
						model: opener.children

						delegate: Rectangle {
							id: item
							required property var modelData

							Layout.fillWidth: true
							Layout.preferredWidth: label.implicitWidth + 20
							Layout.preferredHeight: modelData.isSeparator ? 9 : 26
							radius: Theme.radius / 2
							color: hover.containsMouse && modelData.enabled && !modelData.isSeparator
								? Qt.alpha(Theme.accent, 0.25)
								: "transparent"

							Rectangle {
								visible: modelData.isSeparator
								anchors.verticalCenter: parent.verticalCenter
								anchors.left: parent.left
								anchors.right: parent.right
								anchors.leftMargin: 8
								anchors.rightMargin: 8
								height: 1
								color: Theme.base
							}

							Text {
								id: label
								visible: !modelData.isSeparator
								anchors.verticalCenter: parent.verticalCenter
								anchors.left: parent.left
								anchors.leftMargin: 10
								text: modelData.text
								color: Theme.text
								opacity: modelData.enabled ? 1.0 : 0.4
								font.family: Theme.font
								font.pixelSize: Theme.fontSize
							}

							MouseArea {
								id: hover
								anchors.fill: parent
								enabled: !modelData.isSeparator && modelData.enabled
								hoverEnabled: true
								onClicked: {
									console.log("menu item clicked:", modelData.text);
									modelData.triggered();
									trayMenu.close();
								}
							}
						}
					}
				}
			}
		}
	}
}
