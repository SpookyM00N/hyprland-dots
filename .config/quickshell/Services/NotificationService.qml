import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Receives notifications, keeps the live ones tracked for popups, and holds the
// in-memory panel list of notifications that expired without interaction.
Item {
	id: root
	width: 0
	height: 0

	// Mute button: when true, no popups are shown
	property bool silent: false

	// Panel open: when true, no popups are shown
	property bool popupsSuppressed: false

	// True when popups should not show, for either reason.
	// Popups listen to this to end themselves when it turns on.
	readonly property bool suppressPopups: silent || popupsSuppressed

	// Emitted for each new notification that should show a popup
	signal received(var notification)

	// Live notifications still tracked by the server
	readonly property var history: server.trackedNotifications.values

	// Panel list, newest first. Plain copies of the fields; nothing is saved to disk.
	property var expired: []

	// The panel list grouped by app, newest group first
	readonly property var groups: groupEntries(expired)

	// Live notifications for entries in the list, keyed by entry key.
	// Reassigned on every change so bindings that call isLive() update.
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
					// Done: without this, one Item per notification piles up for good
					watcher.destroy();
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
			live = Object.assign({}, live);
			watcherComponent.createObject(root, { target: n, key: key, owner: root });
		}

		const next = [rec].concat(expired);
		// Entries pushed out by the cap: dismiss them too, or the server keeps tracking them
		for (const r of next.slice(cap)) {
			if (live[r.key]) live[r.key].dismiss();
			delete live[r.key];
		}
		live = Object.assign({}, live);
		expired = next.slice(0, cap);
	}

	// Groups entries by app name, keeping the newest-first order inside each group.
	// Entries with no app name each get a group of their own.
	// Groups are sorted by their newest entry, newest first.
	function groupEntries(list) {
		const byKey = {};
		const order = [];
		for (const e of list) {
			const app = e.appName.trim();
			const key = app !== "" ? "app:" + app : "anon:" + e.key;
			if (!byKey[key]) {
				byKey[key] = { key: key, appName: app, entries: [] };
				order.push(key);
			}
			byKey[key].entries.push(e);
		}
		return order
			.map(k => byKey[k])
			.sort((a, b) => b.entries[0].timestamp - a.entries[0].timestamp);
	}

	// Picks an entry's icon: the notification's image first (for example a website
	// logo), then the app icon, then a generic icon. Works on live notifications and
	// saved records alike, since both have these fields.
	function iconSourceOf(n) {
		if (n.image) return n.image;
		if (n.appIcon && n.appIcon.startsWith("/")) return "file://" + n.appIcon;
		if (n.appIcon) {
			const path = Quickshell.iconPath(n.appIcon, true);
			if (path) return path;
		}
		return Quickshell.iconPath("dialog-information", true);
	}

	// Called when a kept notification's app closes it
	function liveClosed(key) {
		delete live[key];
		live = Object.assign({}, live);
	}

	// True while an entry's live notification still exists, so its actions can be used
	function isLive(key) {
		return !!live[key];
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
		live = Object.assign({}, live);
		expired = expired.filter(r => r.key !== key);
	}

	// Removes every entry and dismisses every live notification
	function clear() {
		// A snapshot, because dismissing makes liveClosed() rewrite live while this runs
		for (const key of Object.keys(live)) live[key]?.dismiss();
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
			// Suppressed (muted, or panel open): straight to the panel list, no popup
			if (root.suppressPopups) root.addExpired(notification, false);
			else root.received(notification);
		}
	}
}
