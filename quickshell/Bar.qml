import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import Quickshell.Services.SystemTray

PanelWindow {
	id: bar
	WlrLayershell.namespace: "quickshell:bar"
	HyprlandWindow.opacity: 0.8

	anchors {
		top: true
		left: true
		right: true
	}

	margins {
		top: Theme.gap
		left: Theme.gap
		right: Theme.gap
	}

	implicitHeight: Theme.barHeight
	color: "transparent" 

	Rectangle {
		anchors.fill: parent
		radius: Theme.radius + 4
		color: Theme.base 
	}

	// Taskbar icons ordering for open apps  
	property var order: []

	function reconcile() {
		const live = ToplevelManager.toplevels.values;
		// Keep the existing order for windows that are still open
		let next = order.filter(t => live.indexOf(t) !== -1);
		// Append newly opened windows at the end
		for (const t of live) {
			if (next.indexOf(t) === -1) next.push(t);
		}
		order = next;
	}

	function moveWindow(from, to) {
		if (to < 0 || to >= order.length) return;
		let next = order.slice();
		const item = next.splice(from, 1)[0];
		next.splice(to, 0, item);
		order = next;
	}

	Timer {
		interval: 300
		running: true
		repeat: true
		onTriggered: bar.reconcile()
	}

	SystemClock {
		id: clock
		precision: SystemClock.Seconds
	}

	TrayMenu {
		id: trayMenu
	}

	// Left: workspaces + taskbar
	RowLayout {
		anchors.left: parent.left
		anchors.verticalCenter: parent.verticalCenter
		anchors.leftMargin: 10
		spacing: 16

		// Workspaces
		Rectangle {
			implicitWidth: workspaceRow.implicitWidth + 22
			implicitHeight: 28
			radius: Theme.radius
			color: Theme.capsule

			Row {
				id: workspaceRow
				anchors.centerIn: parent
				spacing: 6

				Repeater {
					model: Hyprland.workspaces.values

					delegate: Rectangle {
						required property var modelData

						width: modelData.focused ? 44 : 26
						height: 22
						radius: Theme.radius
						color: modelData.focused ? Theme.accent : Theme.base

						Behavior on width {
							NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
						}

						Text {
							anchors.centerIn: parent
							text: modelData.id
							color: modelData.focused ? Theme.base : Theme.text
							font.family: Theme.font
							font.pixelSize: Theme.fontSize
						}

						MouseArea {
							anchors.fill: parent
							onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + modelData.id + "\" })")
						}
					}
				}
			}
		}

		// Taskbar
		Capsule {
			Layout.alignment: Qt.AlignVCenter

			Repeater {
				model: bar.order

				delegate: Item {
					required property var modelData
					required property int index

					width: 26
					height: 22

					// Highlight behind the active window
					Rectangle {
						id: bg
						anchors.fill: parent
						radius: Theme.radius
						color: "transparent"

						states: State {
							name: "active"
							when: modelData.activated
							PropertyChanges {
								target: bg
								color: Theme.accent
							}
						}

						transitions: Transition {
							ColorAnimation {
								duration: 150
								easing.type: Easing.InQuad
							}
						}
					}

					Image {
						anchors.centerIn: parent
						width: 18
						height: 18
						sourceSize: Qt.size(18, 18)
						fillMode: Image.PreserveAspectFit
						source: Quickshell.iconPath(modelData.appId, "application-x-executable")
					}

					MouseArea {
						anchors.fill: parent
						onClicked: modelData.activate()

						onWheel: (wheel) => {
							if (wheel.angleDelta.y > 0) bar.moveWindow(index, index - 1);
							else if (wheel.angleDelta.y < 0) bar.moveWindow(index, index + 1);
						}
					}
				}
			}
		}
	}

	// Centre: clock
	RowLayout {
		anchors.centerIn: parent

		Capsule {
			Text {
				id: clockText
				text: Qt.formatDateTime(clock.date, "hh:mm AP")
				color: Theme.text
				font.family: Theme.font
				font.pixelSize: Theme.fontSize
			}
		}
	}

	// Right: tray, audio, etc. (add later)
	RowLayout {
		anchors.right: parent.right
		anchors.verticalCenter: parent.verticalCenter
		anchors.rightMargin: 10
		spacing: 16

		Capsule {
			Repeater {
				model: SystemTray.items.values

				// 3. The tray icon delegate goes here, replacing the old one
				delegate: Item {
					required property var modelData
					width: 18
					height: 18

					Image {
						anchors.centerIn: parent
						width: 18
						height: 18
						sourceSize: Qt.size(20,20)
						fillMode: Image.PreserveAspectFit
						source: modelData.icon
					}

					MouseArea {
						anchors.fill: parent
						acceptedButtons: Qt.LeftButton | Qt.RightButton
						onClicked: (mouse) => {
							if (mouse.button === Qt.LeftButton) {
								modelData.activate();
							} else if (modelData.hasMenu) {
								const p = mapToItem(null, width / 2 , 0);
								trayMenu.menu = modelData.menu;
								trayMenu.anchorX = p.x + Theme.gap;
								trayMenu.open = true;
							}
						}
					}
				}
			}
		}
	}
}
