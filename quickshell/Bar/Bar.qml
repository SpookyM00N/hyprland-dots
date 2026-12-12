import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import ".."
PanelWindow {
	id: bar
	WlrLayershell.namespace: "quickshell:bar"

	// notification button click signal;
	signal notificationsClicked()
	property var notifications: null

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
		// Only assign when the list changed; a new array every tick rebuilds the taskbar Repeater
		const same = next.length === order.length && next.every((t, i) => t === order[i]);
		if (!same) order = next;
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

	NetSpeed {
		id: netSpeed
	}

	Audio {
		id: audio
	}

	function formatRate(bps) {
		const units = ["B", "K", "M", "G"];
		let v = bps;
		let i = 0;
		while (v >= 1000 && i < units.length - 1) {
			v /= 1000;
			i++;
		}
		const num = (i > 0 && v < 10) ? v.toFixed(1) : v.toFixed(0);
		return num + units[i] + "/s";
	}

	// Left: workspaces + taskbar
	RowLayout {
		anchors.left: parent.left
		anchors.verticalCenter: parent.verticalCenter
		anchors.leftMargin: 10
		spacing: 16

		// Workspaces
		Capsule {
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
						sourceSize: Qt.size(24, 24)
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
				text: Qt.formatDateTime(clock.date, "hh:mm AP")
				color: Theme.text
				font.family: Theme.font
				font.pixelSize: Theme.fontSize
				renderType: Text.NativeRendering
			}
		}
	}

	// Right: tray, audio, network
	RowLayout {
		anchors.right: parent.right
		anchors.verticalCenter: parent.verticalCenter
		anchors.rightMargin: 10
		spacing: 16

		Row {
			spacing: 6

			Repeater {
				model: SystemTray.items.values

				delegate: Item {
					required property var modelData
					width: 24
					height: 24

					Image {
						anchors.centerIn: parent
						width: 24
						height: 24
						sourceSize: Qt.size(24,24)
						fillMode: Image.PreserveAspectFit
						source: modelData.icon
					}

					MouseArea {
						anchors.fill: parent
						acceptedButtons: Qt.LeftButton | Qt.RightButton
						onClicked: (mouse) => {
							if (mouse.button === Qt.LeftButton && !modelData.onlyMenu) {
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


		Capsule {
			RowLayout {
				spacing: 6

				Row {
					Layout.alignment: Qt.AlignVCenter
					spacing: 2
					visible: netSpeed.iface !== ""

					Text {
						text: "\uF063" + bar.formatRate(netSpeed.downBps)
						color: "#99ffdd"
						font.family: Theme.font
						font.pixelSize: Theme.fontSize
					}

					Text {
						text: "\uF062" + bar.formatRate(netSpeed.upBps)
						color: "#ffcc66"
						font.family: Theme.font
						font.pixelSize: Theme.fontSize
					}
				}

				Text {
					Layout.alignment: Qt.AlignVCenter
					visible: netSpeed.iface === ""
					text: "\udb82\udd2e"
					color: Theme.text
					font.family: Theme.font
					font.pixelSize: Theme.symbolSize
					renderType: Text.NativeRendering
				}

				// Wrapper for the nested audio capsule; sized explicitly so the Row lays it out
				Item {
					Layout.alignment: Qt.AlignVCenter
					implicitWidth: audioCapsule.width
					implicitHeight: audioCapsule.height

					// Click anywhere on the capsule opens the placeholder (pavucontrol-qt).
					// It sits beneath the scroll areas, so wheel events still reach them.
					MouseArea {
						anchors.fill: parent
						cursorShape: Qt.PointingHandCursor
						onClicked: Quickshell.execDetached(["pavucontrol-qt"])
					}

					Capsule {
						id: audioCapsule
						height: Theme.barHeight - 20
						color: Theme.accent
						radius: 10

						Row {
							spacing: 6

							// Output: scroll to change volume by 5%
							Item {
								width: sinkText.implicitWidth
								height: sinkText.implicitHeight

								Text {
									id: sinkText
									text: (audio.sinkMuted ? "\udb81\udd81" : "\udb81\udd7e") + Math.round(audio.sinkVolume * 100)
									color: Theme.base
									font.family: Theme.font
									font.pixelSize: Theme.fontSize
								}

								MouseArea {
									anchors.fill: parent
									onWheel: (wheel) => {
										if (wheel.angleDelta.y > 0) audio.adjustSink(0.05);
										else if (wheel.angleDelta.y < 0) audio.adjustSink(-0.05);
									}
									onClicked: Quickshell.execDetached(["pavucontrol-qt"])
								}
							}

							// Input: scroll to change microphone volume by 5%
							Item {
								visible: audio.sourceEnabled
								width: sourceText.implicitWidth
								height: sourceText.implicitHeight

								Text {
									id: sourceText
									text: (audio.sourceMuted ? "\udb80\udf6d" : "\udb80\udf6c") + Math.round(audio.sourceVolume * 100)
									color: Theme.base
									font.family: Theme.font
									font.pixelSize: Theme.fontSize
								}

								MouseArea {
									anchors.fill: parent
									onWheel: (wheel) => {
										if (wheel.angleDelta.y > 0) audio.adjustSource(0.05);
										else if (wheel.angleDelta.y < 0) audio.adjustSource(-0.05);
									}
									onClicked: Quickshell.execDetached(["pavucontrol-qt"])
								}
							}
						}
					}
				}
			}
			// Notifications button: bell, bell-slash when muted, with a dot when
			// notifications are waiting in the panel
			Item {
				Layout.alignment: Qt.AlignVCenter
				implicitWidth: notifWidget.implicitWidth
				implicitHeight: notifWidget.implicitHeight

				Text {
					id: notifWidget
					text: bar.notifications?.silent ? "\uF1F6" : "\uF0F3"
					color: Theme.text
					opacity: bar.notifications?.silent ? 0.6 : 1
					font.family: Theme.font
					font.pixelSize: Theme.symbolSize
					renderType: Text.NativeRendering
				}

				// Dot: shown while the panel holds notifications
				Rectangle {
					visible: (bar.notifications?.expired.length ?? 0) > 0
					x: notifWidget.width - width
					y: 0
					width: 7
					height: 7
					radius: width / 2
					color: "red"
				}

				MouseArea {
					anchors.fill: parent
					onClicked: bar.notificationsClicked()
				}
			}
		}
	}
}
