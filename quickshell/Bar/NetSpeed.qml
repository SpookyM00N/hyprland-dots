import QtQuick
import Quickshell.Io
import ".."
// Data-only service: samples the default-route interface once per second
// and exposes the rates in bytes per second.
Item {
	id: root

	// Current rates in bytes per second
	property real downBps: 0
	property real upBps: 0

	// Name of the interface carrying the default route (e.g. wlan0, enp3s0)
	property string iface: ""

	// Last sample, used to compute the rate between two reads
	property var prev: null

	function parseDefaultIface(text) {
		const lines = text.split("\n").slice(1);
		for (const line of lines) {
			const f = line.trim().split(/\s+/);
			// Destination 00000000 marks the default route
			if (f.length > 1 && f[1] === "00000000") return f[0];
		}
		return "";
	}

	// /proc/net/dev: "  iface: rx_bytes rx_packets ... (8 rx fields) tx_bytes ..."
	function parseCounters(text, name) {
		if (name === "") return null;
		for (const line of text.split("\n")) {
			const idx = line.indexOf(":");
			if (idx < 0) continue;
			if (line.slice(0, idx).trim() !== name) continue;
			const f = line.slice(idx + 1).trim().split(/\s+/).map(Number);
			return { rx: f[0], tx: f[8] };
		}
		return null;
	}

	FileView {
		id: routeFile
		path: "/proc/net/route"
		onLoaded: root.iface = root.parseDefaultIface(text())
	}

	FileView {
		id: devFile
		path: "/proc/net/dev"
		onLoaded: {
			const now = Date.now();
			const c = root.parseCounters(text(), root.iface);

			if (c && root.prev && root.prev.iface === root.iface) {
				const dt = (now - root.prev.t) / 1000;
				if (dt > 0) {
					root.downBps = Math.max(0, (c.rx - root.prev.rx) / dt);
					root.upBps = Math.max(0, (c.tx - root.prev.tx) / dt);
				}
			} else {
				root.downBps = 0;
				root.upBps = 0;
			}

			root.prev = c ? { iface: root.iface, t: now, rx: c.rx, tx: c.tx } : null;
		}
	}

	Timer {
		interval: 2000
		running: true
		repeat: true
		triggeredOnStart: true
		onTriggered: {
			routeFile.reload();
			devFile.reload();
		}
	}
}
