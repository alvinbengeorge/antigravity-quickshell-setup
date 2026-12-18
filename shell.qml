//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import "theme"
import "services"
import "bar"
import "panels"
import "desktop"
import "notifications"

ShellRoot {
    id: root

    // Instantiate Desktop Wallpaper on all detected screens
    Variants {
        model: Quickshell.screens

        DesktopWallpaper {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    // Instantiate TopBar on all detected screens
    Variants {
        model: Quickshell.screens

        TopBar {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    // Instantiate Interactive Desktop Widgets Board (Movable Clock, Antigravity, PRs, Jira)
    Variants {
        model: Quickshell.screens

        DesktopWidgetsBoard {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    // Centered & Dropdown Overlays
    AntigravityPanel {}
    Omnibar {}
    ClipboardManager {}
    SessionDialog {}
    ControlCenter {}
    WallpaperThemeDialog {}
    DisplaySettingsDialog {}
    ShortcutsCheatsheet {}
    DockerManager {}
    TaskRunner {}
    WorkflowsPanel {}
    WindowSwitcher {}
    NotificationToasts {}
    DesktopContextMenu {}
    WhatsAppPanel {}
    SystemMonitor {}
    MediaDropdown {}
    WorkspacePreview {}
    RadialPieMenu {}

    // Multi-screen On-Screen Display (OSD) Pill
    Variants {
        model: Quickshell.screens

        OsdPill {
            required property ShellScreen modelData
            screen: modelData
        }
    }
}
