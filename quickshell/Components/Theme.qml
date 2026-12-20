pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // ── Opacity ─────────────────────────────────────────────────────
    // ONE knob for the whole shell: how see-through every translucent surface is
    // (bar, capsules, panels, cards...). 1 = solid, 0 = invisible. Hyprland blurs
    // whatever is behind these surfaces. Keep it ABOVE `ignore_alpha` in the Hyprland
    // layer rule, or the blur switches itself off.
    property real fillOpacity: 0.7
    property real extopacity: 0.6

    // Applies the shell-wide opacity to any colour: Theme.translucent(Theme.accent)
    function translucent(c) {
	    return Qt.alpha(c, fillOpacity);
    }

    function translucentExt(cn) {
	    return Qt.alpha(cn, extopacity);
    }

    // ── Palette ─────────────────────────────────────────────────────
    // Opaque colours. They load from the file matugen writes (template in the
    // reply) and update live whenever it changes. The values inside JsonAdapter
    // are the fallbacks used when the file doesn't exist yet.
    readonly property string palettePath:
        (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache")
        + "/matugen/quickshell.json"

    FileView {
        path: root.palettePath
        blockLoading: true   // tiny file: load before the first frame, no default-colour flash
        watchChanges: true   // matugen rewrites it when the wallpaper changes
        onFileChanged: reload()
        printErrors: false   // a missing file is fine, the fallbacks apply

        adapter: JsonAdapter {
            id: p
            property string surface: "#1e1e2e"
            property string surfaceLowest: "#181825"
            property string surfaceHigh: "#313244"
            property string surfaceText: "#cdd6f4"
            property string primary: "#aca3c9"
            property string primaryText: "#1e1e2e"
            property string secondary: "#ffcc66"
            property string tertiary: "#99ffdd"
            property string danger: "#e64553"
            property string dangerText: "#ffffff"
        }
    }

    // ── Colour roles (opaque) ───────────────────────────────────────
    // What the rest of the shell uses. Names that already existed are unchanged.
    readonly property color base: p.surface
    readonly property color mantle: p.surfaceLowest
    readonly property color capsule: p.surfaceHigh
    readonly property color text: p.surfaceText
    readonly property color accent: p.primary
    readonly property color accentText: p.primaryText   // text/icons drawn on an accent fill
    readonly property color danger: p.danger
    readonly property color dangerText: p.dangerText
    readonly property color netDown: p.tertiary
    readonly property color netUp: p.secondary

    // ── Translucent fills ───────────────────────────────────────────
    // Use these for backgrounds. Both follow fillOpacity.
    readonly property color baseFill: translucent(base)         // bar, panels, windows
    readonly property color capsuleFill: translucent(capsule)   // capsules, cards, entries
    readonly property color mantleFill: translucent(mantle)	// panels sections
    readonly property color capsuleExt: translucentExt(capsule) // bar specific capsule
    // ── Metrics and type ────────────────────────────────────────────
    readonly property int barHeight: 40
    readonly property int capsuleHeight: barHeight - 10
    readonly property int radius: 4
    readonly property int barRadius: radius + 4
    readonly property int gap: 8
    readonly property string font: "CaskaydiaCove Nerd Font Propo ExtraBold"
    readonly property int fontSize: 13
    readonly property int symbolSize: 16
}
