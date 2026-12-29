import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Common

// Draws a system tray item's menu. The bar sets menu, anchorX and open.
// Submenus open in place with a Back row. Escape or a click outside closes the menu.
Scope {
	id: trayMenu

	property var menu: null
	property real anchorX: 0
	property bool open: false

	readonly property int minWidth: 180
	readonly property int maxWidth: 340
	readonly property int rowHeight: 28
	readonly property int padding: 4

	// One opener per submenu entered. Parents stay open, so their entries remain valid.
	property var levels: []
	readonly property var entries: levels.length > 0
		? levels[levels.length - 1].children.values
		: rootOpener.children.values
	// The window stays hidden until the entries have arrived, so it opens at its final size
	property bool ready: false
	// What is drawn. Keeps the previous list while a submenu is still loading.
	property var shownEntries: []

	// Leave room for icons and check marks only when the menu has some
	readonly property bool hasLeading: shownEntries.some(e => e.icon !== "" || e.buttonType !== QsMenuButtonType.None)

	function close() {
		open = false;
	}

	function enter(entry) {
		levels = [...levels, openerComponent.createObject(trayMenu, { menu: entry })];
	}

	function back() {
		const next = levels.slice();
		const last = next.pop();
		levels = next;
		last.destroy();
	}

	// Returns to the top level
	function reset() {
		shownEntries = [];
		const old = levels;
		levels = [];
		old.forEach(level => level.destroy());
	}

	onEntriesChanged: {
		if (entries.length === 0) return;
		shownEntries = entries;
		if (open && !ready) settle.restart();
	}
	onOpenChanged: {
		if (open) {
			fallback.restart();
			if (entries.length > 0) {
				shownEntries = entries;
				settle.restart();
			}
		} else {
			settle.stop();
			fallback.stop();
			ready = false;
			reset();
		}
	}
	onMenuChanged: {
		ready = false;
		reset();
		if (open) fallback.restart();
		if (!menu) close(); // the tray item went away
	}

	// Restarts while entries keep arriving, then shows the menu
	Timer {
		id: settle
		interval: 40
		onTriggered: trayMenu.ready = true
	}

	// Shows the menu anyway if no entries ever arrive
	Timer {
		id: fallback
		interval: 400
		onTriggered: trayMenu.ready = true
	}

	QsMenuOpener {
		id: rootOpener
		menu: trayMenu.open ? trayMenu.menu : null
	}

	Component {
		id: openerComponent
		QsMenuOpener {}
	}

	PanelWindow {
		id: menuWin

		readonly property real maxHeight: screen ? screen.height * 0.7 : 600

		visible: trayMenu.open && trayMenu.ready
		color: "transparent"
		exclusiveZone: 0
		implicitWidth: Math.max(trayMenu.minWidth, Math.min(trayMenu.maxWidth, column.implicitWidth)) + 2 * trayMenu.padding
		implicitHeight: Math.max(trayMenu.rowHeight, Math.min(maxHeight, column.implicitHeight)) + 2 * trayMenu.padding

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

		WlrLayershell.namespace: "quickshell:traymenu"
		WlrLayershell.layer: WlrLayer.Overlay
		WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

		// Closes on a click anywhere else, including on the bar
		HyprlandFocusGrab {
			windows: [menuWin]
			active: trayMenu.open && menuWin.backingWindowVisible
			onCleared: trayMenu.close()
		}

		onVisibleChanged: {
			if (!visible) {
				surface.opacity = 0; // so the next opening does not flash
				return;
			}
			appear.restart();
			Qt.callLater(() => keys.forceActiveFocus());
		}

		// Short fade and drop as the menu appears
		ParallelAnimation {
			id: appear
			NumberAnimation { target: surface; property: "opacity"; from: 0; to: 1; duration: 140; easing.type: Easing.OutCubic }
			NumberAnimation { target: drop; property: "y"; from: -6; to: 0; duration: 140; easing.type: Easing.OutCubic }
		}

		Rectangle {
			id: surface
			anchors.fill: parent
			color: Theme.capsule
			radius: Theme.radius
			opacity: 0
			transform: Translate { id: drop }

			Item {
				id: keys
				anchors.fill: parent
				focus: true
				Keys.onEscapePressed: trayMenu.levels.length > 0 ? trayMenu.back() : trayMenu.close()

				// Scrolls when the menu is taller than the screen allows
				Flickable {
					anchors.fill: parent
					anchors.margins: trayMenu.padding
					contentHeight: column.implicitHeight
					boundsBehavior: Flickable.StopAtBounds
					clip: true

					ColumnLayout {
						id: column
						width: menuWin.implicitWidth - 2 * trayMenu.padding
						spacing: 2

						// Back row, inside submenus
						Rectangle {
							visible: trayMenu.levels.length > 0
							Layout.fillWidth: true
							Layout.preferredHeight: trayMenu.rowHeight
							radius: Theme.radius / 2
							color: backArea.containsMouse ? Qt.alpha(Theme.accent, 0.25) : "transparent"

							Text {
								anchors.verticalCenter: parent.verticalCenter
								x: 10
								text: "‹  Back"
								color: Theme.text
								font.family: Theme.font
								font.pixelSize: Theme.fontSize
							}

							MouseArea {
								id: backArea
								anchors.fill: parent
								hoverEnabled: true
								onClicked: trayMenu.back()
							}
						}

						Repeater {
							model: trayMenu.shownEntries

							delegate: Rectangle {
								id: item
								required property var modelData

								readonly property bool separator: modelData.isSeparator
								readonly property bool usable: !separator && modelData.enabled
								readonly property bool checked: modelData.checkState === Qt.Checked
								readonly property int leading: trayMenu.hasLeading ? 24 : 0

								// Asks the column for enough width to show the whole label
								implicitWidth: separator ? 0 : label.implicitWidth + leading + (modelData.hasChildren ? 40 : 20)
								Layout.fillWidth: true
								Layout.preferredWidth: implicitWidth
								Layout.preferredHeight: separator ? 9 : trayMenu.rowHeight
								radius: Theme.radius / 2
								color: hover.containsMouse && usable ? Qt.alpha(Theme.accent, 0.25) : "transparent"

								Rectangle {
									visible: item.separator
									anchors.verticalCenter: parent.verticalCenter
									x: 8
									width: parent.width - 16
									height: 1
									color: Qt.alpha(Theme.text, 0.2)
								}

								Image {
									visible: !item.separator && item.modelData.buttonType === QsMenuButtonType.None
									anchors.verticalCenter: parent.verticalCenter
									x: 10
									width: 16
									height: 16
									sourceSize: Qt.size(32, 32)
									fillMode: Image.PreserveAspectFit
									source: item.modelData.icon
								}

								// Check box or radio button
								Rectangle {
									visible: !item.separator && item.modelData.buttonType !== QsMenuButtonType.None
									anchors.verticalCenter: parent.verticalCenter
									x: 11
									width: 14
									height: 14
									radius: item.modelData.buttonType === QsMenuButtonType.RadioButton ? 7 : 3
									color: "transparent"
									border.width: 2
									border.color: item.checked ? Theme.accent : Qt.alpha(Theme.text, 0.6)
									opacity: item.usable ? 1 : 0.4

									Rectangle {
										anchors.centerIn: parent
										visible: item.checked
										width: 6
										height: 6
										radius: parent.radius / 2
										color: Theme.accent
									}
								}

								Text {
									id: label
									visible: !item.separator
									anchors.verticalCenter: parent.verticalCenter
									x: 10 + item.leading
									width: Math.min(implicitWidth, item.width - x - (arrow.visible ? 24 : 10))
									elide: Text.ElideRight
									textFormat: Text.PlainText
									text: item.modelData.text
									color: Theme.text
									opacity: item.modelData.enabled ? 1 : 0.4
									font.family: Theme.font
									font.pixelSize: Theme.fontSize
								}

								Text {
									id: arrow
									visible: !item.separator && item.modelData.hasChildren
									anchors.verticalCenter: parent.verticalCenter
									anchors.right: parent.right
									anchors.rightMargin: 10
									text: "›"
									color: Theme.text
									opacity: label.opacity
									font.family: Theme.font
									font.pixelSize: Theme.fontSize + 2
								}

								MouseArea {
									id: hover
									anchors.fill: parent
									enabled: item.usable
									hoverEnabled: true
									onClicked: {
										if (item.modelData.hasChildren) {
											trayMenu.enter(item.modelData);
										} else {
											item.modelData.triggered();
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
	}
}
