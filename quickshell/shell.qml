import Quickshell
import Quickshell.Hyprland
import QtQuick

import "Bar"
import "Notifications"
import "Panel"

ShellRoot {
    Bar {
        id: bar
        onNotificationsClicked: panel.open = !panel.open
    }

    Notifications {
        id: notifications
    }

    NotificationPopups {
        service: notifications
    }

    NotificationsPanel {
        id: panel
    }

    // A click outside the panel and the bar closes the panel.
    // The bar is in the list, so clicking the bell still toggles normally.
    HyprlandFocusGrab {
        windows: [panel, bar]
        active: panel.open
        onCleared: panel.open = false
    }
}
