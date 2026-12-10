import QtQuick
import Quickshell.Services.Notifications

// Receives notifications, keeps the live ones tracked for popups, and holds the
// in-memory panel list of notifications that expired without interaction.
Item {
	id: root
	width: 0
	height: 0

	// Emitted for each new notification
	signal received(var notification)

	// Live notifications still tracked by the server
	readonly property var history: server.trackedNotifications.values

	// Panel list, newest first. Plain copies of the fields; nothing is saved to disk.
	property var expired: []

	// Live notifications for entries in the list, keyed by entry key
	property var live: ({})

	// The most entries kept; the oldest are dropped beyond this
	readonly property int cap: 200

	property int counter: 0

	// Watches one live notification, so its reference is dropped when it closes.
	// Quickshell destroys a notification once its closed handlers finish.
	Component {
		id: watcherComponent
		Item {
			id: watcher
			property var target
			property string key
			property var owner

			Connections {
				target: watcher.target
				function onClosed(reason) {
					watcher.owner.liveClosed(watcher.key);
				}
			}
		}
	}

	// Adds a panel entry. closedByApp is true when the app closed the notification
	// itself, so there is no live object to keep.
	function addExpired(n, closedByApp) {
		counter += 1;
		const key = Date.now() + "-" + counter;
		const rec = {
			key: key,
			appName: n.appName || "",
			summary: n.summary || "",
			body: n.body || "",
			appIcon: n.appIcon || "",
			image: n.image || "",
			urgency: Number(n.urgency),
			timestamp: Date.now(),
			actions: Array.from(n.actions || []).map(a => ({ identifier: a.identifier, text: a.text }))
		};

		if (!closedByApp) {
			live[key] = n;
			watcherComponent.createObject(root, { target: n, key: key, owner: root });
		}

		const next = [rec].concat(expired);
		for (const r of next.slice(cap)) delete live[r.key];
		expired = next.slice(0, cap);
	}

	// Called when a kept notification's app closes it
	function liveClosed(key) {
		delete live[key];
	}

	// Invokes one of an entry's actions, if its live notification still exists
	function invoke(key, identifier) {
		const l = live[key];
		if (!l) return false;
		const a = Array.from(l.actions || []).find(x => x.identifier === identifier);
		if (a) a.invoke();
		return !!a;
	}

	// Removes one entry and dismisses its live notification
	function remove(key) {
		const l = live[key];
		if (l) l.dismiss();
		delete live[key];
		expired = expired.filter(r => r.key !== key);
	}

	// Removes every entry and dismisses every live notification
	function clear() {
		for (const key in live) live[key].dismiss();
		live = ({});
		expired = [];
	}

	NotificationServer {
		id: server
		actionsSupported: true
		bodySupported: true
		imageSupported: true

		// Nothing is saved across reloads, so the server must not replay tracked notifications
		keepOnReload: false

		onNotification: (notification) => {
			notification.tracked = true;
			root.received(notification);
		}
	}
}
