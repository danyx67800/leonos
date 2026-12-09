// LeonOS shell — Phase 4.
//
// Real: the actual Qt 6 / QML app, design tokens, IBM Plex, an interactive
// top bar with app menu, a Dock where the active app follows clicks and
// keyboard activation, and a privacy panel where access can be revoked and
// restored. Hover, keyboard focus and disabled states are implemented.
// Not yet: window management, live system data, Search, Settings pages,
// compositor integration. All app/usage data below is local sample data.

import QtQuick
import LeonOSShell

Window {
    id: root
    visible: true
    width: 1440
    height: 900
    color: theme.surface0
    title: "LeonOS shell — Phase 4"

    Theme { id: theme }

    // CI review state: menu open, forced hover, focus ring, revoked row.
    readonly property bool demoStates: (typeof Startup !== "undefined" && Startup.state === "states")
    property string currentApp: "Files"

    FocusScope {
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: {
            if (topBar.menuOpen)
                topBar.menuOpen = false;
            else if (privacyPanel.open)
                privacyPanel.open = false;
        }

        TopBar {
            id: topBar
            theme: theme
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: theme.px(28)
            appName: root.currentApp
            previewStates: root.demoStates
            onPrivacyClicked: privacyPanel.open = true
        }

        PrivacyPanel {
            id: privacyPanel
            theme: theme
            anchors.horizontalCenter: parent.horizontalCenter
            y: topBar.height + theme.px(24)
            open: true
            previewStates: root.demoStates
            onCloseRequested: open = false
        }

        Dock {
            id: dock
            theme: theme
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: theme.px(16)
            activeIndex: 0
            previewHoverIndex: root.demoStates ? 1 : -1
            onActivated: (index, name) => {
                root.currentApp = name;
                dock.activeIndex = index;
            }
        }
    }

    Component.onCompleted: {
        if (demoStates) {
            topBar.menuOpen = true;
            privacyPanel.revoke(2);
        }
    }
}
