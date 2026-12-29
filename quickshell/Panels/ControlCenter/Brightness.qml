import QtQuick
import Quickshell
import Quickshell.Io

// Screen brightness, from 0 to 1. The backend is found once at startup:
// brightnessctl for laptop backlights, or ddcutil for external monitors.
// The ddcutil displays are also found once, so changes do not wait for detection.
// While the value changes, the hardware is updated at most every 150 ms, so dragging
// a slider moves the screen live. The final value is saved once it settles, and restored
// on the next start. If nothing was saved yet, the current hardware brightness is read
// instead of a fixed default.
Item {
	id: root
	width: 0
	height: 0

	// Brightness from 0 to 1
	property real value: 0.5

	// "backlight", "ddc" or "none", found at startup
	property string backend: ""

	// ddcutil display numbers, found once at startup
	property var displays: []
	property bool displaysLoaded: false

	// Set once the saved value has been read, so the default is never applied or saved over it
	property bool restored: false

	// True when a saved value was found at startup
	property bool hasSaved: false

	// True once the first step (apply or read) has started
	property bool started: false

	// True while a value read from the hardware is being stored, so it is not sent back or saved
	property bool syncing: false

	readonly property string savePath: Quickshell.stateDir + "/brightness"

	// Whole percent for the hardware, kept between 1 and 100 so the screen never goes fully dark
	readonly property int percent: toPercent(value * 100)

	function toPercent(n) {
		return Math.max(1, Math.min(100, Math.round(n)));
	}

	// Sends the value to the hardware. This is a throttle, not a debounce: the timer is not
	// restarted by further changes, so a drag is applied every interval instead of only
	// once the pointer stops.
	Timer {
		id: applyTimer
		interval: 150
		onTriggered: root.apply()
	}

	// Saves the value once changes have settled
	Timer {
		id: saveTimer
		interval: 500
		onTriggered: file.setText(String(root.percent))
	}

	onValueChanged: {
		if (!restored || syncing) return;
		if (!applyTimer.running) applyTimer.start();
		saveTimer.restart();
	}

	onBackendChanged: maybeStart()

	// Starts once the backend is known, the displays are known (for ddcutil) and the state is restored
	function maybeStart() {
		if (started || !restored || backend === "") return;
		if (backend === "ddc" && !displaysLoaded) return;

		started = true;
		if (hasSaved) apply();
		else readHardware();
	}

	// Reads the current hardware brightness, to start from what the screen is actually doing
	function readHardware() {
		let cmd = null;
		if (backend === "backlight") {
			// brightnessctl -m prints: device,class,current,percent%,max
			cmd = ["sh", "-c", "brightnessctl -m | cut -d, -f4 | tr -d %"];
		} else if (backend === "ddc" && displays.length > 0) {
			// VCP feature 10 is brightness; in terse output the current value is field 4
			cmd = ["sh", "-c", "ddcutil --display " + displays[0] + " getvcp 10 -t | awk '{print $4}'"];
		}
		if (cmd === null) return;

		reader.command = cmd;
		reader.running = true;
	}

	// Sends the current value to the hardware. Calls made while one is still running
	// are held, and the latest value is sent when it finishes.
	function apply() {
		if (backend === "" || backend === "none") return;

		if (applier.running) {
			applier.pending = true;
			return;
		}

		let cmd = null;
		if (backend === "backlight") {
			cmd = "brightnessctl -q set " + percent + "%";
		} else {
			// Set VCP feature 10 (brightness) on each display found at startup
			const cmds = displays.map(d => "ddcutil --display " + d + " --noverify setvcp 10 " + percent);
			if (cmds.length > 0) cmd = cmds.join("; ");
		}
		if (cmd === null) return;

		applier.command = ["sh", "-c", cmd];
		applier.running = true;
	}

	// Finds which backend this machine uses
	Process {
		id: detector
		command: ["sh", "-c",
			"if brightnessctl info >/dev/null 2>&1; then echo backlight; "
			+ "elif command -v ddcutil >/dev/null 2>&1; then echo ddc; "
			+ "else echo none; fi"]
		running: true

		stdout: StdioCollector {
			onStreamFinished: {
				root.backend = this.text.trim();
				if (root.backend === "ddc") finder.running = true;
			}
		}
	}

	// Finds the ddcutil display numbers once, so applying a change does not run detection each time
	Process {
		id: finder
		command: ["sh", "-c", "ddcutil detect --brief 2>/dev/null | awk '/^Display/{print $2}'"]

		stdout: StdioCollector {
			onStreamFinished: {
				root.displays = this.text.split("\n").map(s => s.trim()).filter(s => s !== "");
				root.displaysLoaded = true;
				root.maybeStart();
			}
		}
	}

	// Reads the current brightness from the hardware. If the read fails, the default stays.
	Process {
		id: reader

		stdout: StdioCollector {
			onStreamFinished: {
				const n = parseInt(this.text);
				if (isNaN(n)) return;
				root.syncing = true;
				root.value = root.toPercent(n) / 100;
				root.syncing = false;
			}
		}
	}

	// Runs the hardware command, holding one follow-up call if more changes arrive meanwhile
	Process {
		id: applier
		property bool pending: false

		onRunningChanged: {
			if (!running && pending) {
				pending = false;
				root.apply();
			}
		}
	}

	// The saved value. It is read at startup, and written by saveTimer.
	FileView {
		id: file
		path: root.savePath
		atomicWrites: true
		blockLoading: true
		printErrors: false // a missing file is normal on the first start
	}

	Component.onCompleted: {
		// Make sure the state directory exists before the first save
		Quickshell.execDetached(["mkdir", "-p", Quickshell.stateDir]);

		let saved = NaN;
		try {
			saved = parseInt(file.text());
		} catch (e) {
			// No saved value yet
		}
		if (!isNaN(saved)) {
			root.hasSaved = true;
			root.value = root.toPercent(saved) / 100;
		}

		root.restored = true;
		root.maybeStart();
	}
}
