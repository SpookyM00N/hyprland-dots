import QtQuick
import Quickshell
import Quickshell.Io

// Screen brightness, from 0 to 1. The backend is found once at startup:
// brightnessctl for laptop backlights, or ddcutil for external monitors.
// Changes are applied once the value settles, and saved so that the
// brightness is restored on the next start. If nothing was saved yet,
// the current hardware brightness is read instead of a fixed default.
Item {
	id: root
	width: 0
	height: 0

	// Brightness from 0 to 1
	property real value: 0.5

	// "backlight", "ddc" or "none", found at startup
	property string backend: ""

	// Set once the saved value has been read, so the default is never applied or saved over it
	property bool restored: false

	// True when a saved value was found at startup
	property bool hasSaved: false

	readonly property string savePath: Quickshell.stateDir + "/brightness"

	// Whole percent for the hardware, kept between 1 and 100 so the screen never goes fully dark
	readonly property int percent: Math.max(1, Math.min(100, Math.round(value * 100)))

	// Applies the value once changes have settled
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
		if (!restored) return;
		applyTimer.restart();
		saveTimer.restart();
	}

	onBackendChanged: {
		if (restored) begin();
	}

	// Once the backend is known: send the saved value, or read the hardware if nothing was saved
	function begin() {
		if (hasSaved) apply();
		else readHardware();
	}

	// Reads the current hardware brightness, to start from what the screen is actually doing
	function readHardware() {
		if (backend === "backlight") {
			// brightnessctl -m prints: device,class,current,percent%,max
			reader.command = ["sh", "-c", "brightnessctl -m | cut -d, -f4 | tr -d %"];
		} else if (backend === "ddc") {
			// VCP feature 10 is brightness; in terse output the current value is field 4
			reader.command = ["sh", "-c",
				"d=$(ddcutil detect --brief 2>/dev/null | awk '/^Display/{print $2; exit}'); "
				+ "[ -n \"$d\" ] && ddcutil --display \"$d\" getvcp 10 -t | awk '{print $4}'"];
		} else {
			return;
		}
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

		if (backend === "backlight") {
			applier.command = ["sh", "-c", "brightnessctl -q set " + percent + "%"];
		} else {
			// ddcutil: set VCP feature 10 (brightness) on every detected display
			applier.command = ["sh", "-c",
				"for d in $(ddcutil detect --brief 2>/dev/null | awk '/^Display/{print $2}'); do "
				+ "ddcutil --display \"$d\" --noverify setvcp 10 " + percent + "; done"];
		}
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
			onStreamFinished: root.backend = this.text.trim()
		}
	}

	// Reads the current brightness from the hardware. If the read fails, the default stays.
	Process {
		id: reader

		stdout: StdioCollector {
			onStreamFinished: {
				const n = parseInt(this.text);
				if (!isNaN(n)) root.value = Math.max(1, Math.min(100, n)) / 100;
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
	}

	Component.onCompleted: {
		// Make sure the state directory exists before the first save
		Quickshell.execDetached(["mkdir", "-p", Quickshell.stateDir]);

		const saved = parseInt(file.text());
		if (!isNaN(saved)) {
			root.hasSaved = true;
			root.value = Math.max(1, Math.min(100, saved)) / 100;
		}

		root.restored = true;
		if (root.backend !== "") root.begin();
	}
}
