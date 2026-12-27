import QtQuick
import Quickshell
import Quickshell.Io

// The clipboard history, read from and edited through cliphist. It has no visuals.
// Needs cliphist and wl-clipboard, with copies stored by:  wl-paste --watch cliphist store
Scope {
	id: history

	// Entries as { raw, id, preview }, newest first
	property var entries: []

	// True once the history has been read at least once
	property bool loaded: false

	// True if the last read failed, for example because cliphist is not installed
	property bool failed: false

	readonly property int maxEntries: 200

	// Where image thumbnails are written: private, and emptied at logout. Empty turns them off.
	readonly property string thumbDir: Quickshell.env("XDG_RUNTIME_DIR")
		? Quickshell.env("XDG_RUNTIME_DIR") + "/quickshell-clipboard" : ""

	// Deletions waiting for the delete process, as the raw list lines cliphist expects
	property var pendingDeletes: []

	// Set if a reload was asked for while one was running
	property bool reloadQueued: false

	// Reads the history again
	function reload() {
		if (listProcess.running)
			reloadQueued = true;
		else
			listProcess.running = true;
	}

	// Copies an entry to the clipboard. The id is passed as an argument and never built into
	// the script, and only numeric ids are accepted.
	function copy(entry) {
		if (!/^\d+$/.test(entry.id))
			return;
		Quickshell.execDetached(["sh", "-c", "cliphist decode \"$1\" | wl-copy", "sh", entry.id]);
	}

	// Deletes one entry. It disappears from the list straight away.
	function remove(entry) {
		entries = entries.filter(e => e.id !== entry.id);
		pendingDeletes.push(entry.raw);
		if (thumbDir !== "" && /^\d+$/.test(entry.id))
			Quickshell.execDetached(["rm", "-f", thumbDir + "/" + entry.id]);
		if (!deleteProcess.running)
			deleteNext();
	}

	// Empties the history
	function clear() {
		entries = [];
		pendingDeletes = [];
		if (thumbDir !== "")
			Quickshell.execDetached(["rm", "-rf", thumbDir]);
		wipeProcess.running = true;
	}

	// Turns the output of "cliphist list", which is "<id>\t<preview>" per line, into entries
	function parse(text) {
		// Unchanged entries keep their object, so the list only rebuilds rows that changed
		const known = new Map(entries.map(e => [e.raw, e]));
		return text.split("\n")
			.filter(line => line !== "")
			.slice(0, maxEntries)
			.map(line => {
				if (known.has(line))
					return known.get(line);
				const tab = line.indexOf("\t");
				return {
					raw: line,
					id: tab >= 0 ? line.slice(0, tab) : line,
					preview: tab >= 0 ? line.slice(tab + 1) : ""
				};
			});
	}

	// Runs the next waiting deletion, or reads the history again when there are none left.
	// The whole list line is passed as an argument, which is what cliphist matches.
	function deleteNext() {
		if (pendingDeletes.length === 0) {
			reload();
			return;
		}
		deleteProcess.command = ["sh", "-c", "printf '%s\\n' \"$1\" | cliphist delete", "sh", pendingDeletes.shift()];
		deleteProcess.running = true;
	}

	Process {
		id: listProcess
		command: ["cliphist", "list"]

		stdout: StdioCollector {
			onStreamFinished: history.entries = history.parse(this.text)
		}

		onExited: (exitCode) => {
			history.failed = exitCode !== 0;
			history.loaded = true;
			if (history.reloadQueued) {
				history.reloadQueued = false;
				history.reload();
			}
		}
	}

	Process {
		id: deleteProcess
		onExited: history.deleteNext()
	}

	Process {
		id: wipeProcess
		command: ["cliphist", "wipe"]
		onExited: history.reload()
	}
}
