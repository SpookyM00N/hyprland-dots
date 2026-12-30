import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Common

// App launcher at the top centre of the screen.
// Type to search. Arrows, Tab or scroll move the selection; Enter or a click opens it.
// Ctrl+arrows move the text cursor. Right-click or Ctrl+P pins an app to the front.
// Escape or a click outside closes the launcher.
PanelWindow {
	id: panel

	// ---- Settings ----

	property string terminal: "kitty" // for apps that must run in a terminal
	readonly property real uiScale: 1.25

	readonly property int gridColumns: 5
	readonly property int maxRows: 2

	// Material 3 emphasized motion: slow to settle when entering, quick when leaving
	readonly property int openDuration: 500
	readonly property int closeDuration: 350
	readonly property var enterCurve: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
	readonly property var exitCurve: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0]
	readonly property int resizeDuration: 200

	// ---- Sizes ----

	function px(value) {
		return Math.round(value * uiScale);
	}

	readonly property int launcherWidth: px(720)
	// Tiles are square: as tall as one column is wide
	readonly property int tileSize: Math.floor((launcherWidth - 2 * edge - 2 * sectionPadding) / gridColumns)
	readonly property int iconSize: px(80)
	readonly property int edge: Theme.gap
	readonly property int searchHeight: px(40)
	readonly property int panelRadius: px(12)
	readonly property int innerRadius: px(8)
	readonly property int sectionPadding: 10 // set inside PanelSection

	readonly property int headerHeight: edge + searchHeight + edge
	readonly property int visibleRows: Math.max(1, Math.min(maxRows, Math.ceil(results.length / gridColumns)))
	readonly property int maxHeight: headerHeight + maxRows * tileSize + 2 * sectionPadding + edge
	property real contentHeight: headerHeight + appsSection.implicitHeight + edge

	// ---- State ----

	property bool open: false
	// The window is mapped a moment after open turns true. Wait for it, so the unroll is seen.
	property bool ready: false
	property real progress: open && ready ? 1 : 0
	readonly property bool shown: open || progress > 0

	property var searchIndex: [] // one record per app, built when the launcher opens
	readonly property var results: filterApps(searchIndex, search.text)
	property var usage: ({})     // launch count for each desktop entry id
	property real wheelTotal: 0
	property var pins: []        // ids of pinned apps
	property string keepSelected: "" // app to stay on after the list is re-sorted

	onResultsChanged: Qt.callLater(resetSelection)

	// ---- Search ----

	// Pinned first, then most launched, then by name
	function compareApps(a, b) {
		return (pins.includes(b.id) - pins.includes(a.id))
			|| (usage[b.id] || 0) - (usage[a.id] || 0) || a.name.localeCompare(b.name);
	}

	// Lower-cases the text once, so typing does not repeat the work
	function buildIndex() {
		return DesktopEntries.applications.values
			.filter(entry => !entry.noDisplay)
			.sort(compareApps)
			.map(entry => ({
				entry: entry,
				name: entry.name.toLowerCase(),
				extra: [entry.genericName, entry.comment, ...(entry.keywords || [])].join(" ").toLowerCase()
			}));
	}

	// Lower is a better match; -1 means no match
	function score(app, query) {
		if (app.name.startsWith(query)) return 0;
		if (app.name.split(/[\s\-_.]+/).some(word => word.startsWith(query))) return 1;
		if (app.name.includes(query)) return 2;
		return app.extra.includes(query) ? 3 : -1;
	}

	function filterApps(index, text) {
		const query = text.trim().toLowerCase();
		if (query === "")
			return index.map(app => app.entry);

		return index
			.map(app => ({ entry: app.entry, rank: score(app, query) }))
			.filter(match => match.rank >= 0)
			.sort((a, b) => a.rank - b.rank || compareApps(a.entry, b.entry))
			.map(match => match.entry);
	}

	// ---- Actions ----

	// Wraps around at both ends
	function select(index) {
		const count = results.length;
		if (count === 0) return;
		grid.currentIndex = (index % count + count) % count;
	}

	function resetSelection() {
		const kept = results.findIndex(entry => entry.id === keepSelected);
		keepSelected = "";
		grid.currentIndex = Math.max(0, kept);
		if (kept < 0)
			grid.positionViewAtBeginning();
	}

	function togglePin(entry) {
		if (!entry) return;
		pins = pins.includes(entry.id) ? pins.filter(id => id !== entry.id) : [...pins, entry.id];
		pinsFile.setText(JSON.stringify(pins));
		keepSelected = entry.id;
		searchIndex = buildIndex();
	}

	function launch(entry) {
		if (!entry) return;

		// execute() ignores Terminal=true, so those are started by hand
		if (entry.runInTerminal) {
			Quickshell.execDetached({
				command: [terminal, "-e", ...entry.command],
				workingDirectory: entry.workingDirectory
			});
		} else {
			entry.execute();
		}

		recordLaunch(entry.id);
		open = false;
	}

	function recordLaunch(id) {
		const next = Object.assign({}, usage);
		next[id] = (next[id] || 0) + 1;
		usage = next;
		usageFile.setText(JSON.stringify(next));
	}

	// Empty when the icon cannot be found, so a letter is shown instead
	function iconSource(icon) {
		if (!icon) return "";
		if (icon.startsWith("/")) return "file://" + icon;
		return Quickshell.iconPath(icon, true);
	}

	// ---- Window ----

	WlrLayershell.namespace: "quickshell:launcher"
	WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

	anchors.top: true
	margins.top: Theme.gap

	// The window keeps its largest size; only the body resizes. The mask lets clicks
	// through the unused area.
	implicitWidth: launcherWidth
	implicitHeight: maxHeight
	mask: Region { item: body }
	color: "transparent"
	exclusiveZone: 0
	visible: shown

	onShownChanged: if (!shown) ready = false

	onOpenChanged: {
		if (!open) return;
		search.text = "";
		searchIndex = buildIndex();
		wheelTotal = 0;
		resetSelection();
		Qt.callLater(() => search.forceActiveFocus());
	}

	// Quickshell may still be scanning the desktop entries right after it starts or reloads,
	// so the list read then is empty. Rebuild it when the scan finishes, or when apps are
	// installed or removed. This also works while the launcher is already open.
	Connections {
		target: DesktopEntries

		function onApplicationsChanged() {
			panel.searchIndex = panel.buildIndex();
		}
	}

	// Reads the entries once at startup, so they are usually ready before the first open
	Component.onCompleted: searchIndex = buildIndex()

	Behavior on progress {
		NumberAnimation {
			duration: panel.open ? panel.openDuration : panel.closeDuration
			easing.type: Easing.BezierSpline
			easing.bezierCurve: panel.open ? panel.enterCurve : panel.exitCurve
		}
	}

	Behavior on contentHeight {
		enabled: panel.ready
		NumberAnimation { duration: panel.resizeDuration; easing.type: Easing.OutCubic }
	}

	Timer {
		interval: 50
		running: panel.open && panel.backingWindowVisible && !panel.ready
		onTriggered: {
			panel.ready = true;
			search.forceActiveFocus();
		}
	}

	GlobalShortcut {
		appid: "launcher"
		name: "toggle"
		description: "Toggle the launcher panel"
		onPressed: panel.open = !panel.open
	}

	HyprlandFocusGrab {
		windows: [panel]
		active: panel.open && panel.ready
		onCleared: panel.open = false
	}

	FileView {
		id: usageFile
		path: Quickshell.statePath("launcher-usage.json")
		blockLoading: true
		printErrors: false // the file does not exist before the first launch
		onLoaded: {
			try {
				panel.usage = JSON.parse(text());
			} catch (e) {
				console.warn("launcher: could not read usage counts:", e);
			}
		}
	}

	FileView {
		id: pinsFile
		path: Quickshell.statePath("launcher-pins.json")
		blockLoading: true
		printErrors: false // the file does not exist before the first pin
		onLoaded: {
			try {
				panel.pins = JSON.parse(text());
			} catch (e) {
				console.warn("launcher: could not read pinned apps:", e);
			}
		}
	}

	// ---- Contents ----

	Item {
		id: body
		width: panel.launcherWidth
		height: Math.round(panel.contentHeight * panel.progress)
		clip: true

		Rectangle {
			// Full height while unrolling, so the corners keep their shape
			width: parent.width
			height: Math.max(parent.height, 2 * panel.panelRadius)
			radius: panel.panelRadius
			color: Theme.capsuleFill
			border.width: 1
			border.color: Theme.accent
		}

		Rectangle {
			id: searchBox
			x: panel.edge
			y: panel.edge
			width: parent.width - 2 * panel.edge
			height: panel.searchHeight
			radius: panel.innerRadius
			color: Theme.capsule
			// Shows where typing goes
			border.width: 1
			border.color: Qt.alpha(Theme.accent, search.activeFocus ? 0.5 : 0)

			Text {
				id: searchIcon
				anchors.left: parent.left
				anchors.leftMargin: panel.px(14)
				anchors.verticalCenter: parent.verticalCenter
				text: "\ue68f"
				color: Theme.accent
				font.family: Theme.font
				font.pixelSize: panel.px(16)
				renderType: Text.NativeRendering
			}

			TextInput {
				id: search
				anchors.left: searchIcon.right
				anchors.leftMargin: panel.px(10)
				anchors.right: parent.right
				anchors.rightMargin: panel.px(40)
				anchors.verticalCenter: parent.verticalCenter
				color: Theme.text
				selectionColor: Qt.alpha(Theme.accent, 0.4)
				selectedTextColor: Theme.text
				font.family: Theme.font
				font.pixelSize: panel.px(14)
				focus: true
				clip: true

				Keys.onPressed: (event) => {
					if (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier)) {
						panel.togglePin(panel.results[grid.currentIndex]);
						event.accepted = true;
						return;
					}

					// Modified arrows are left to the text field
					if (event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)
							&& event.key !== Qt.Key_Backtab)
						return;

					switch (event.key) {
					case Qt.Key_Up:
						grid.moveCurrentIndexUp();
						break;
					case Qt.Key_Down:
						grid.moveCurrentIndexDown();
						break;
					case Qt.Key_Left:
						grid.moveCurrentIndexLeft();
						break;
					case Qt.Key_Right:
						grid.moveCurrentIndexRight();
						break;
					case Qt.Key_Tab:
						panel.select(grid.currentIndex + 1);
						break;
					case Qt.Key_Backtab:
						panel.select(grid.currentIndex - 1);
						break;
					case Qt.Key_PageUp:
						panel.select(Math.max(0, grid.currentIndex - panel.gridColumns * panel.visibleRows));
						break;
					case Qt.Key_PageDown:
						panel.select(Math.min(panel.results.length - 1,
							grid.currentIndex + panel.gridColumns * panel.visibleRows));
						break;
					case Qt.Key_Return:
					case Qt.Key_Enter:
						panel.launch(panel.results[grid.currentIndex]);
						break;
					case Qt.Key_Escape:
						panel.open = false;
						break;
					default:
						return;
					}
					event.accepted = true;
				}
			}

			Text {
				anchors.left: search.left
				anchors.verticalCenter: parent.verticalCenter
				visible: search.text === "" && search.preeditText === ""
				text: "Search apps"
				color: Qt.alpha(Theme.text, 0.6)
				font: search.font
			}

			// Trailing button: empties the search
			Rectangle {
				anchors.right: parent.right
				anchors.rightMargin: panel.px(6)
				anchors.verticalCenter: parent.verticalCenter
				width: panel.px(28)
				height: width
				radius: panel.innerRadius
				visible: search.text !== ""
				color: Qt.alpha(Theme.text, clearArea.pressed ? 0.12 : clearArea.containsMouse ? 0.08 : 0)

				Text {
					anchors.centerIn: parent
					text: "\uf00d"
					color: Theme.text
					font.family: Theme.font
					font.pixelSize: panel.px(12)
				}

				MouseArea {
					id: clearArea
					anchors.fill: parent
					hoverEnabled: true
					cursorShape: Qt.PointingHandCursor
					onClicked: search.text = ""
				}
			}
		}

		PanelSection {
			id: appsSection
			x: panel.edge
			y: panel.headerHeight
			width: panel.launcherWidth - 2 * panel.edge
			radius: panel.innerRadius

			// Fills column by column and scrolls sideways
			GridView {
				id: grid
				x: Math.floor((parent.width - width) / 2)
				cellWidth: panel.tileSize
				cellHeight: panel.tileSize
				width: cellWidth * panel.gridColumns
				// Not animated: the height decides how many apps go in each column
				height: cellHeight * panel.visibleRows
				flow: GridView.FlowTopToBottom
				clip: true
				interactive: false
				keyNavigationWraps: true // same looping for the arrow keys
				boundsBehavior: Flickable.StopAtBounds
				snapMode: GridView.SnapToRow
				highlightMoveDuration: 0 // jump, so fast scrolling stays readable
				reuseItems: true

				// Keeps existing tiles while searching instead of rebuilding them all
				model: ScriptModel { values: panel.results }

				delegate: Item {
					id: tile

					required property var modelData
					readonly property bool selected: GridView.isCurrentItem

					width: grid.cellWidth
					height: grid.cellHeight

					Rectangle {
						anchors.fill: parent
						anchors.margins: panel.px(4)
						radius: panel.innerRadius
						// Material state layer: faint on hover, stronger on press. Hover never
						// moves the selection.
						color: tile.selected ? Theme.base : Theme.text
						opacity: mouse.pressed ? 0.12 : mouse.containsMouse ? 0.08 : 0
						Behavior on opacity { NumberAnimation { duration: 100 } }
					}

					// Pin marker
					Text {
						anchors.top: parent.top
						anchors.right: parent.right
						anchors.margins: panel.px(12)
						visible: panel.pins.includes(tile.modelData.id)
						text: "\uf08d"
						color: tile.selected ? Theme.base : Theme.accent
						font.family: Theme.font
						font.pixelSize: panel.px(10)
					}

					Column {
						anchors.centerIn: parent
						scale: mouse.pressed ? 0.95 : 1
						Behavior on scale { NumberAnimation { duration: 90 } }
						width: parent.width - panel.px(20)
						spacing: panel.px(8)

						Item {
							anchors.horizontalCenter: parent.horizontalCenter
							width: panel.iconSize
							height: panel.iconSize

							Image {
								id: icon
								anchors.fill: parent
								sourceSize: Qt.size(width, height)
								fillMode: Image.PreserveAspectFit
								asynchronous: true
								source: panel.iconSource(tile.modelData.icon)
							}

							// Letter avatar for apps without a usable icon
							Rectangle {
								anchors.fill: parent
								visible: icon.source.toString() === "" || icon.status === Image.Error
								radius: panel.innerRadius
								color: Theme.capsule

								Text {
									anchors.centerIn: parent
									text: tile.modelData.name.charAt(0).toUpperCase()
									color: Theme.accent
									font.family: Theme.font
									font.pixelSize: panel.iconSize / 2
								}
							}
						}

												Text {
							width: parent.width
							horizontalAlignment: Text.AlignHCenter
							text: tile.modelData.name
							color: tile.selected ? Theme.base : Theme.text
							font.family: Theme.font
							font.pixelSize: panel.px(13)
							font.weight: Font.Medium
							elide: Text.ElideRight
							textFormat: Text.PlainText
						}
					}

					MouseArea {
						id: mouse
						anchors.fill: parent
						hoverEnabled: true
						acceptedButtons: Qt.LeftButton | Qt.RightButton
						cursorShape: Qt.PointingHandCursor
						onClicked: (event) => {
							if (event.button === Qt.RightButton)
								panel.togglePin(tile.modelData);
							else
								panel.launch(tile.modelData);
						}
					}
				}

				highlight: Item {
					Rectangle {
						anchors.fill: parent
						anchors.margins: panel.px(4)
						radius: panel.innerRadius
						color: Theme.accent
					}
				}

				// Each wheel notch moves one app
				WheelHandler {
					acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
					onWheel: (event) => {
						const delta = event.angleDelta;
						panel.wheelTotal += Math.abs(delta.x) > Math.abs(delta.y) ? delta.x : delta.y;
						while (Math.abs(panel.wheelTotal) >= 120) {
							const step = panel.wheelTotal > 0 ? -1 : 1;
							panel.select(grid.currentIndex + step);
							panel.wheelTotal += step * 120;
						}
					}
				}
			}

			Text {
				visible: panel.results.length === 0
				anchors.centerIn: grid
				width: grid.width
				horizontalAlignment: Text.AlignHCenter
				elide: Text.ElideRight
				textFormat: Text.PlainText
				text: search.text.trim() === "" ? "No apps found"
					: "No apps match “" + search.text.trim() + "”"
				color: Qt.alpha(Theme.text, 0.6)
				font.family: Theme.font
				font.pixelSize: panel.px(14)
			}
		}
	}
}
