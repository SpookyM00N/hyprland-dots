import QtQuick
import Quickshell.Io

// Reading mode: warms the screen through hyprsunset. The on and off state, and the
// colour temperature, live here. The button in ToolsSection calls toggle(), and the
// brightness slider sets the temperature while reading mode is on.
// If the hyprsunset daemon is not running, turning reading mode on starts it first,
// detached from the shell so it keeps running if the shell restarts.
Item {
	id: root
	width: 0
	height: 0

	// Colour temperature in kelvin. Default 4000.
	property int temperature: 4000

	// Range of the slider in reading mode
	readonly property int minTemperature: 2500
	readonly property int maxTemperature: 6500

	// Slider position from 0 to 1 for the current temperature
	readonly property real position: (temperature - minTemperature) / (maxTemperature - minTemperature)

	// On/off state
	property bool active: false

	// hyprsunset commands. Change these if your hyprsunset version uses different subcommands.
	readonly property string onCommand: "pgrep -x hyprsunset >/dev/null || { setsid -f hyprsunset >/dev/null 2>&1; sleep 0.3; }; "
		+ "hyprctl hyprsunset temperature " + temperature
	readonly property string offCommand: "hyprctl hyprsunset identity"

	// Sets the temperature from a slider position from 0 to 1
	function setPosition(p) {
		temperature = Math.round(minTemperature + Math.max(0, Math.min(1, p)) * (maxTemperature - minTemperature));
	}

	function toggle() {
		active = !active;
		apply();
	}

	// Applies the temperature while the slider moves, at most every 150 ms. This is a
	// throttle: the timer is not restarted by further changes, so the screen follows the
	// slider live instead of waiting for it to stop.
	onTemperatureChanged: {
		if (active && !applyTimer.running) applyTimer.start();
	}

	Timer {
		id: applyTimer
		interval: 150
		onTriggered: root.apply()
	}

	// Sends the current state to hyprsunset. A change made while a command is still running
	// is held, and the latest state is sent when it finishes.
	function apply() {
		if (applier.running) {
			applier.pending = true;
			return;
		}

		applier.command = ["sh", "-c", active ? onCommand : offCommand];
		applier.running = true;
	}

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
}
