import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import ".."

// One toast. It owns its whole lifetime: slide in, count down, slide out,
// then emit finished() so the parent can drop it from the model.
Rectangle {
	id: root

	// ── Inputs ────────────────────────────────────────────────────────────
	required property var notification
	required property var service
	required property real slideDistance   // how far right the card must travel to be fully off-window

	signal finished()

	// ── Tunables ──────────────────────────────────────────────────────────
	readonly property int duration: 5000   // ms on screen (paused while hovered)
	readonly property int iconSize: 48
	readonly property int padding: 10

	// ── State ─────────────────────────────────────────────────────────────
	property bool leaving: false           // slide-out has started; ignore further triggers
	property bool timedOut: false          // true only when the countdown (or suppression) ended it
	property real progress: 1              // 1 -> 0 over `duration`
	property real slideX: slideDistance    // current horizontal offset
	property int iconAttempt: 0            // index into iconSources; advances when an image fails

	// ── Derived data ──────────────────────────────────────────────────────
	readonly property var allActions: notification ? Array.from(notification.actions) : []
	// The freedesktop "default" action is what a click on the card means
	readonly property var defaultAction: allActions.find(a => a.identifier === "default") ?? null
	// Everything else is shown as buttons
	readonly property var buttonActions: allActions.filter(a => a.identifier !== "default")

	// Candidate icons in priority order: notification image, app icon,
	// desktop entry, app name, generic. If one fails to load the next is tried.
	function buildIconSources() {
		const n = notification;
		const out = [];
		if (!n) return out;

		const add = s => { if (s) out.push(s); };
		const resolve = name => {
			if (!name) return "";
			if (name.startsWith("/")) return "file://" + name;
			if (name.includes("://")) return name;          // already a URL (file://, image://, ...)
			return Quickshell.iconPath(name, true);         // theme icon name; "" if missing
		};

		add(n.image);
		add(resolve(n.appIcon));
		add(resolve(n.desktopEntry));
		if (n.appName) add(Quickshell.iconPath(String(n.appName).toLowerCase(), true));
		add(Quickshell.iconPath("dialog-information", true));
		return out;
	}
	readonly property var iconSources: buildIconSources()
	onIconSourcesChanged: iconAttempt = 0

	// ── Lifetime ──────────────────────────────────────────────────────────
	function leave() {
		if (leaving) return;
		leaving = true;
		slideIn.stop();      // never let two animations drive slideX at once
		slideOut.start();    // continues from wherever the card currently is
	}

	function expire() {
		if (leaving) return;
		timedOut = true;
		leave();
	}

	Component.onCompleted: {
		slideIn.start();
		drain.start();
	}

	// ── Look ──────────────────────────────────────────────────────────────
	implicitHeight: Math.max(content.implicitHeight, iconSize) + 2 * padding
	height: implicitHeight
	radius: Theme.radius + 4
	color: Theme.baseFill
	border.color: Theme.capsule
	border.width: 1

	transform: Translate { x: root.slideX }

	// ── Small reusable pieces ─────────────────────────────────────────────
	component CardText: Text {
		color: Theme.text
		font.family: Theme.font
		font.pixelSize: Theme.fontSize
		textFormat: Text.PlainText
	}

	component ActionButton: Rectangle {
		id: button
		property alias text: label.text
		signal clicked()

		width: label.implicitWidth + 16
		height: label.implicitHeight + 8
		radius: Theme.radius
		color: Theme.surface

		CardText {
			id: label
			anchors.centerIn: parent
		}

		MouseArea {
			anchors.fill: parent
			onClicked: button.clicked()
		}
	}

	// ── Animations ────────────────────────────────────────────────────────
	NumberAnimation {
		id: slideIn
		target: root
		property: "slideX"
		from: root.slideDistance
		to: 0
		duration: 250
		easing.type: Easing.OutCubic
	}

	NumberAnimation {
		id: slideOut
		target: root
		property: "slideX"
		to: root.slideDistance
		duration: 200
		easing.type: Easing.InCubic
		onFinished: {
			// Timed-out popups move on to the panel list; clicks and actions do not
			if (root.timedOut) root.service.addExpired(root.notification, false);
			root.finished();
		}
	}

	// Countdown. Pausing keeps the remaining time, so hover never restarts it.
	NumberAnimation {
		id: drain
		target: root
		property: "progress"
		from: 1
		to: 0
		duration: root.duration
		paused: hover.containsMouse || root.leaving
		onFinished: root.expire()
	}

	// ── External events ───────────────────────────────────────────────────
	// The app closed its own notification while the popup was still up:
	// record it, then slide out like any other popup instead of vanishing.
	Connections {
		target: root.notification
		function onClosed(reason) {
			if (root.leaving) return;
			if (reason !== NotificationCloseReason.Dismissed)
				root.service.addExpired(root.notification, true);
			root.leave();
		}
	}

	// Suppression turned on (the panel opened): end this popup through the expiry path
	Connections {
		target: root.service
		function onSuppressPopupsChanged() {
			if (root.service.popupsSuppressed) root.expire();
		}
	}

	// ── Content ───────────────────────────────────────────────────────────
	// Clicking the card activates it (default action) and dismisses it
	MouseArea {
		id: hover
		anchors.fill: parent
		hoverEnabled: true
		acceptedButtons: Qt.LeftButton
		onClicked: {
			const action = root.defaultAction;
			root.leave();
			if (action) action.invoke();
			root.notification?.dismiss();
		}
	}

	// Left quarter: notification image or app icon
	Item {
		id: iconArea
		x: root.padding
		y: root.padding
		width: root.width / 4 - root.padding
		height: root.iconSize

		Image {
			anchors.horizontalCenter: parent.horizontalCenter
			width: root.iconSize
			height: root.iconSize
			sourceSize: Qt.size(root.iconSize, root.iconSize)
			fillMode: Image.PreserveAspectFit
			asynchronous: true
			source: root.iconSources[root.iconAttempt] ?? ""

			// A broken image falls through to the next candidate
			onStatusChanged: {
				if (status === Image.Error) root.iconAttempt++;
			}
		}
	}

	// Right three quarters: text and action buttons
	Column {
		id: content
		anchors.left: iconArea.right
		anchors.right: parent.right
		anchors.top: parent.top
		anchors.topMargin: root.padding
		anchors.rightMargin: root.padding
		spacing: 4

		CardText {
			text: root.notification?.appName ?? ""
			color: Theme.accent
			font.pixelSize: Theme.fontSize - 2
		}

		CardText {
			width: parent.width
			text: root.notification?.summary ?? ""
			font.bold: true
			wrapMode: Text.Wrap
		}

		CardText {
			width: parent.width
			visible: text !== ""
			text: root.notification?.body ?? ""
			wrapMode: Text.Wrap
		}

		Row {
			spacing: 6

			Repeater {
				model: root.buttonActions

				delegate: ActionButton {
					required property var modelData
					text: modelData.text
					onClicked: {
						root.leave();
						modelData.invoke();
					}
				}
			}
		}
	}

	// Progress line on the bottom edge, inset by the corner radius
	Rectangle {
		x: root.radius
		anchors.bottom: parent.bottom
		anchors.bottomMargin: 1
		height: 4
		radius: height / 2
		width: (root.width - 2 * root.radius) * root.progress
		color: Theme.accent
	}
}
