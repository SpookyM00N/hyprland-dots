import QtQuick
import qs.Common

// A modern 12-hour digital clock: heavy digits in fixed-width cells (so the clock doesn't
// jiggle as the numbers change), a blinking colon, and a small AM/PM on the baseline.
// Set `time` to a date that updates every second, such as SystemClock.date.
Row {
	id: root

	property date time: new Date()

	readonly property int hours: time.getHours() % 12 || 12
	readonly property int minutes: time.getMinutes()
	readonly property bool colonOn: time.getSeconds() % 2 === 0

	// Size and weight of the digits. The heaviest weight the font has is used.
	readonly property font digitFont: Qt.font({ family: Theme.font, pixelSize: 18, weight: Font.Black })

	spacing: 1

	// Measures a digit, to size the cells and to place the colon
	TextMetrics {
		id: metrics
		font: root.digitFont
		text: "0"
	}

	// One digit, centred in a cell as wide as the font's zero
	component Digit: Item {
		id: digit

		property int value: 0
		property real cellWidth: 12
		property font digitFont

		readonly property real glyphBaseline: glyph.baselineOffset

		width: cellWidth
		height: glyph.height

		Text {
			id: glyph
			anchors.horizontalCenter: parent.horizontalCenter
			text: String(digit.value)
			color: Theme.text
			font: digit.digitFont
			renderType: Text.NativeRendering
		}
	}

	Digit {
		id: hourTens
		value: Math.floor(root.hours / 10)
		cellWidth: Math.ceil(metrics.advanceWidth)
		digitFont: root.digitFont
	}

	Digit {
		value: root.hours % 10
		cellWidth: Math.ceil(metrics.advanceWidth)
		digitFont: root.digitFont
	}

	// Colon: two round dots, a third and two thirds of the way up the digits, that blink
	Item {
		id: colon

		readonly property real digitTop: hourTens.glyphBaseline + metrics.tightBoundingRect.y
		readonly property real digitSpan: metrics.tightBoundingRect.height

		width: 7
		height: hourTens.height

		Repeater {
			model: [0.3, 0.7]

			delegate: Rectangle {
				required property real modelData

				x: (colon.width - width) / 2
				y: colon.digitTop + colon.digitSpan * modelData - height / 2
				width: 4
				height: 4
				radius: 2
				color: Theme.text
				opacity: root.colonOn ? 1 : 0.2

				Behavior on opacity {
					NumberAnimation { duration: 250 }
				}
			}
		}
	}

	Digit {
		value: Math.floor(root.minutes / 10)
		cellWidth: Math.ceil(metrics.advanceWidth)
		digitFont: root.digitFont
	}

	Digit {
		value: root.minutes % 10
		cellWidth: Math.ceil(metrics.advanceWidth)
		digitFont: root.digitFont
	}

	// AM/PM: small, with its baseline level with the digits'
	Item {
		width: ampm.implicitWidth + 4
		height: hourTens.height

		Text {
			id: ampm
			x: 4
			y: hourTens.glyphBaseline - baselineOffset
			text: Qt.formatDateTime(root.time, "AP")
			color: Theme.text
			opacity: 0.75
			font.family: Theme.font
			font.pixelSize: 9
			font.weight: Font.Bold
			renderType: Text.NativeRendering
		}
	}
}
