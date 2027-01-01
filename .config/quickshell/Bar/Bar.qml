import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import qs.Common

PanelWindow {
	id: bar
	WlrLayershell.namespace: "quickshell:bar"

	// notification button click signal;
	signal notificationsClicked()
	signal logoutClicked()

	// Emitted when the clipboard button is clicked; shell.qml toggles the clipboard panel
	signal clipboardClicked()

	// Emitted when the audio capsule is clicked; shell.qml opens the audio panel
	signal audioClicked()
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

	// Material 3 shape used by the bar, and the hover fill
	readonly property int barRadius: 8
	readonly property int cornerRadius: 6
	readonly property color hoverLayer: Qt.alpha(Theme.text, 0.08)

	Rectangle {
		anchors.fill: parent
		radius: bar.barRadius
		color: Theme.baseFill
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

	// Updates the taskbar when a window opens or closes. ToplevelManager.toplevels.values
	// already drives reactive bindings elsewhere (the workspace and taskbar models), so it
	// has a proper change signal; reconcile() just isn't itself a binding, since it needs
	// to merge the new list into the existing order rather than replace it outright.
	Connections {
		target: ToplevelManager.toplevels
		function onValuesChanged() {
			bar.reconcile();
		}
	}

	// Safety net only: picks up anything the signal above might miss. Rare in practice,
	// so this can run far less often than the old 300 ms poll did.
	Timer {
		interval: 5000
		running: true
		repeat: true
		onTriggered: bar.reconcile()
	}

	Component.onCompleted: bar.reconcile()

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

	AudioButton {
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

	// Icon for a taskbar window. Steam games need extra steps: Proton windows are
	// "steam_app_<id>" while the icon is "steam_icon_<id>".
	function appIcon(appId, title) {
		// Reading the list makes the binding update once desktop entries have loaded
		const apps = DesktopEntries.applications.values;
		const steam = appId.match(/^steam_app_(\d+)$/);

		let names;
		if (steam) {
			names = ["steam_icon_" + steam[1], "steam"];
		} else {
			// Native games: their class rarely matches, so also try the window title
			const game = apps.find(e => e.name === title && e.icon.startsWith("steam_icon_"));
			names = [appId, DesktopEntries.heuristicLookup(appId)?.icon, game?.icon, appId.toLowerCase()];
		}

		for (const name of names) {
			const path = name ? Quickshell.iconPath(name, true) : "";
			if (path !== "") return path;
		}
		return Quickshell.iconPath("application-x-executable");
	}

	// Readable name for an audio device, or "None" when there is none
	function deviceName(node) {
		if (!node) return "None";
		return node.description || node.nickname || node.name || "Unknown";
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
				// Sorted by id: Hyprland doesn't guarantee the list arrives in order, and
				// an unsorted bar reshuffles itself as workspaces are created out of order.
				model: [...Hyprland.workspaces.values].sort((a, b) => a.id - b.id)

				delegate: Rectangle {
					required property var modelData

					width: modelData.focused ? 42 : 24
					height: 22
					radius: bar.cornerRadius
					color: modelData.focused ? Theme.accent : workspaceHover.hovered ? Theme.containerHighest : Theme.container

					Behavior on color {
						ColorAnimation { duration: 150 }
					}

					HoverHandler { id: workspaceHover }

					Behavior on width {
						NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
					}

					Text {
						anchors.centerIn: parent
						text: modelData.id
						color: modelData.focused ? Theme.accentText : Theme.textMuted
						font.family: Theme.font
						font.pixelSize: Theme.fontSize
						font.weight: Font.Medium
						renderType: Text.NativeRendering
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

					// Hover state layer
					Rectangle {
						anchors.fill: parent
						radius: bar.cornerRadius
						color: bar.hoverLayer
						visible: taskHover.hovered
					}

					HoverHandler { id: taskHover }

					// Highlight behind the active window
					Rectangle {
						id: bg
						anchors.fill: parent
						radius: bar.cornerRadius
						color: "transparent"

						states: State {
							name: "active"
							when: modelData.activated
							PropertyChanges {
								target: bg
								color: Theme.accentContainer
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
						width: 20
						height: 20
						smooth: true
						mipmap: true
						asynchronous: true
						sourceSize: Qt.size(20 * 2, 20 * 2)
						fillMode: Image.PreserveAspectFit
						source: bar.appIcon(modelData.appId, modelData.title)
					}

					TooltipArea {
						id: taskArea
						host: bar
						text: modelData.title || modelData.appId
						acceptedButtons: Qt.LeftButton | Qt.RightButton
						anchors.fill: parent
						// Left click: focus the window. Right click: focus it and toggle
						// fullscreen, so it's immediately visible full-screen either way,
						// and right-clicking again restores it.
						onClicked: (mouse) => {
							modelData.activate();
							if (mouse.button === Qt.RightButton) modelData.fullscreen = !modelData.fullscreen;
						}

						onWheel: (wheel) => {
							if (wheel.angleDelta.y > 0) bar.moveWindow(index, index - 1);
							else if (wheel.angleDelta.y < 0) bar.moveWindow(index, index + 1);
						}
					}
				}
			}
		}

		// Media controls (no capsule)
		MediaWidget {
			Layout.alignment: Qt.AlignVCenter
		}
	}

	// Centre: clock
	RowLayout {
		anchors.centerIn: parent

		Item {
			implicitWidth: clockCapsule.width
			implicitHeight: clockCapsule.height

			Capsule {
				id: clockCapsule

				DigitalClock {
					time: clock.date
				}
			}

			MouseArea {
				id: clockArea
				anchors.fill: parent
				hoverEnabled: true
				onEntered: Tooltips.show(bar, clockArea, Qt.formatDateTime(clock.date, "dddd, dd-MM-yyyy"))
				onExited: Tooltips.hide(clockArea)
				Component.onDestruction: Tooltips.hide(clockArea)
			}
		}
	}

	// Right: tray, audio, network
	RowLayout {
		anchors.right: parent.right
		anchors.verticalCenter: parent.verticalCenter
		anchors.rightMargin: Theme.barHeight + 10
		spacing: 16

		Row {
			spacing: 6

			Repeater {
				model: SystemTray.items.values

				delegate: Item {
					required property var modelData
					width: 28
					height: 28

					// Hover state layer
					Rectangle {
						anchors.centerIn: parent
						width: 30
						height: 30
						radius: bar.cornerRadius
						color: bar.hoverLayer
						visible: trayHover.hovered
					}

					HoverHandler { id: trayHover }

					Image {
						anchors.centerIn: parent
						width: 24
						height: 24
						sourceSize: Qt.size(24, 24)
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
			spacing: 16

			RowLayout {
				anchors.verticalCenter: parent.verticalCenter
				spacing: 14

				Row {
					Layout.alignment: Qt.AlignVCenter
					spacing: 2
					visible: netSpeed.iface !== ""
					Layout.bottomMargin: 2 // lifts the text 1px, level with the audio pill's text

					Text {
						text: "\uF063" + bar.formatRate(netSpeed.downBps)
						color: Theme.netDown
						font.family: Theme.font
						font.pixelSize: Theme.fontSize
					}

					Text {
						text: "\uF062" + bar.formatRate(netSpeed.upBps)
						color: Theme.netUp
						font.family: Theme.font
						font.pixelSize: Theme.fontSize
					}
				}

				Text {
					Layout.alignment: Qt.AlignVCenter
					Layout.bottomMargin: 2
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

					// Click anywhere on the capsule opens the audio panel.
					// It sits beneath the scroll areas, so wheel events still reach them.
					MouseArea {
						anchors.fill: parent
						cursorShape: Qt.PointingHandCursor
						onClicked: bar.audioClicked()
					}

					Capsule {
						id: audioCapsule
						height: Theme.barHeight - 20
						color: Theme.secondaryContainer
						radius: bar.cornerRadius

						Row {
							spacing: 6

							// Output: scroll to change volume by 5%
							Item {
								width: sinkText.implicitWidth
								height: sinkText.implicitHeight

								Text {
									id: sinkText
									text: (audio.sinkMuted ? "\udb81\udd81" : "\udb81\udd7e") + Math.round(audio.sinkVolume * 100)
									color: Theme.secondaryContainerText
									font.family: Theme.font
									font.pixelSize: Theme.fontSize
								}

								TooltipArea {
									id: sinkArea
									host: bar
									text: "Output: " + bar.deviceName(audio.sink) + (audio.sinkMuted ? " (muted)" : "")
									acceptedButtons: Qt.LeftButton
									anchors.fill: parent
									onWheel: (wheel) => {
										if (wheel.angleDelta.y > 0) audio.adjustSink(0.05);
										else if (wheel.angleDelta.y < 0) audio.adjustSink(-0.05);
									}
									onClicked: bar.audioClicked()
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
									color: Theme.secondaryContainerText
									font.family: Theme.font
									font.pixelSize: Theme.fontSize
								}

								TooltipArea {
									id: sourceArea
									host: bar
									text: "Input: " + bar.deviceName(audio.source) + (audio.sourceMuted ? " (muted)" : "")
									acceptedButtons: Qt.LeftButton
									onVisibleChanged: if (!visible) Tooltips.hide(sourceArea)
									anchors.fill: parent
									onWheel: (wheel) => {
										if (wheel.angleDelta.y > 0) audio.adjustSource(0.05);
										else if (wheel.angleDelta.y < 0) audio.adjustSource(-0.05);
									}
									onClicked: bar.audioClicked()
								}
							}
						}
					}
				}
			}
			// Clipboard button: opens the clipboard panel
			Item {
				anchors.verticalCenter: parent.verticalCenter
				implicitWidth: clipWidget.implicitWidth
				implicitHeight: clipWidget.implicitHeight

				// Circular state layer
				Rectangle {
					anchors.centerIn: parent
					width: 28
					height: 24
					radius: bar.cornerRadius
					color: bar.hoverLayer
					visible: clipArea.containsMouse
				}

				Text {
					id: clipWidget
					text: "\uF0EA"
					color: Theme.textMuted
					font.family: Theme.font
					font.pixelSize: Theme.symbolSize
					renderType: Text.NativeRendering
				}

				MouseArea {
					id: clipArea
					anchors.fill: parent
					hoverEnabled: true
					cursorShape: Qt.PointingHandCursor
					onEntered: Tooltips.show(bar, clipArea, "Clipboard")
					onExited: Tooltips.hide(clipArea)
					Component.onDestruction: Tooltips.hide(clipArea)
					onClicked: bar.clipboardClicked()
				}
			}

			// Notifications button: bell, bell-slash when muted, with a dot when
			// notifications are waiting in the panel
			Item {
				anchors.verticalCenter: parent.verticalCenter
				implicitWidth: notifWidget.implicitWidth
				implicitHeight: notifWidget.implicitHeight

				// Circular state layer
				Rectangle {
					anchors.centerIn: parent
					width: 28
					height: 24
					radius: bar.cornerRadius
					color: bar.hoverLayer
					visible: notifArea.containsMouse
				}

				Text {
					id: notifWidget
					text: bar.notifications?.silent ? "\uF1F6" : "\uF0F3"
					color: Theme.textMuted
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
					width: 8
					height: 8
					radius: width / 2
					color: Theme.danger
				}

				MouseArea {
					id: notifArea
					hoverEnabled: true
					onEntered: Tooltips.show(bar, notifArea, "Notifications")
					onExited: Tooltips.hide(notifArea)
					Component.onDestruction: Tooltips.hide(notifArea)
					anchors.fill: parent
					onClicked: bar.notificationsClicked()
				}
			}
		}
	}

	// Logout button: flush with the bar's top, bottom and right edges.
	// Square on the left, rounded on the right to follow the bar's corner. No action yet.
	Rectangle {
		id: logoutButton
		anchors.top: parent.top
		anchors.bottom: parent.bottom
		anchors.right: parent.right
		width: Theme.barHeight
		radius: bar.barRadius
		// Resting colour is unchanged; it only reacts to the pointer
		color: logoutArea.pressed ? Qt.darker(Theme.dangerContainer, 1.18)
			: logoutArea.containsMouse ? Qt.lighter(Theme.dangerContainer, 1.1)
			: Theme.dangerContainer

		Behavior on color {
			ColorAnimation { duration: 100 }
		}

		// Square off the left corners, so the left edge is a straight line
		Rectangle {
			anchors.left: parent.left
			anchors.top: parent.top
			anchors.bottom: parent.bottom
			width: logoutButton.radius
			color: logoutButton.color
		}

		Text {
			anchors.centerIn: parent
			// The icon sinks by 1px while held down
			anchors.verticalCenterOffset: logoutArea.pressed && logoutArea.containsMouse ? 1 : 0
			text: "\u23fb"
			color: Theme.dangerContainerText
			font.family: Theme.font
			font.pixelSize: 18
			renderType: Text.NativeRendering
		}

		MouseArea {
			id: logoutArea
			anchors.fill: parent
			hoverEnabled: true
			onEntered: Tooltips.show(bar, logoutArea, "Power-Menu")
			onExited: Tooltips.hide(logoutArea)
			cursorShape: Qt.PointingHandCursor
			onClicked: bar.logoutClicked()
		}
	}
}
