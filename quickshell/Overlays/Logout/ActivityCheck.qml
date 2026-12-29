import QtQuick
import Quickshell.Io

// Looks for work that a shutdown would interrupt. Takes about 2 seconds.
// `warnings` holds one line per finding, and stays empty if nothing was found.
Process {
	id: check

	property var warnings: []

	// When the last check finished, in milliseconds
	property double checkedAt: 0

	// Thresholds, in KB per second
	readonly property int networkLimit: 2000
	readonly property int diskLimit: 20000

	function start() {
		if (running)
			return;
		warnings = [];
		running = true;
	}

	readonly property string script: `
		# Transfer and package tools that are running
		tools=$(pgrep -l -x 'cp|mv|rsync|dd|scp|sftp|wget|curl|aria2c|yt-dlp|rclone|pacman|yay|paru' | awk '{print $2}' | sort -u | paste -sd' ')
		[ -n "$tools" ] && echo "Still running: $tools"

		# Browser partial downloads written to in the last minute
		dir=$(xdg-user-dir DOWNLOAD 2>/dev/null || echo "$HOME/Downloads")
		n=$(find "$dir" -maxdepth 1 \\( -name '*.part' -o -name '*.crdownload' \\) -mmin -1 2>/dev/null | wc -l)
		[ "$n" -gt 0 ] && echo "Unfinished downloads: $n"

		# Bytes received and sent, and sectors written, sampled 2 seconds apart
		net() { awk -F'[: ]+' 'NR>2 { sub(/^ +/, ""); if ($1 != "lo") s += $2 + $10 } END { printf "%.0f", s }' /proc/net/dev; }
		disk() { cat /sys/block/sd*/stat /sys/block/nvme*/stat /sys/block/mmcblk*/stat /sys/block/vd*/stat 2>/dev/null | awk '{ s += $7 } END { printf "%.0f", s }'; }
		n1=$(net); d1=$(disk); sleep 2; n2=$(net); d2=$(disk)

		[ $(( (n2 - n1) / 2048 )) -gt "$1" ] && echo "Network is busy (download or upload)"

		# Also count data still cached in memory, such as a copy to a slow USB stick
		pending=$(awk '/^(Dirty|Writeback):/ { s += $2 } END { print s }' /proc/meminfo)
		if [ $(( (d2 - d1) / 4 )) -gt "$2" ] || [ "$pending" -gt 500000 ]; then
			echo "Disk is still being written to"
		fi
		true
	`

	command: ["timeout", "6", "bash", "-c", script, "activity-check", String(networkLimit), String(diskLimit)]

	// A check that fails or times out must not look like "nothing is running"
	onExited: (exitCode) => {
		checkedAt = Date.now();
		if (exitCode !== 0)
			warnings = ["Couldn't check for running work"];
	}

	stdout: StdioCollector {
		onStreamFinished: {
			const found = text.split("\n").filter(line => line !== "");
			if (found.length > 0)
				check.warnings = found;
		}
	}
}
