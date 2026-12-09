// LeonOS shell — Phase 6.
//
// Real: the Qt 6 / QML shell with design tokens and IBM Plex, an interactive
// top bar and Dock, a privacy panel fed by the leon-privacy session service,
// a Settings window (Privacy / Updates / About), and the installer prototype
// (Disk / Account / Confirm). Hover, keyboard focus and disabled states are
// implemented. Not yet: window management, network/battery data, Search,
// portals, and the live installer wiring to the backend.

import QtQuick
import LeonOSShell

Window {
    id: root
    visible: true
    width: 1440
    height: 900
    color: theme.surface0
    title: "LeonOS shell — Phase 6"

    Theme { id: theme }

    // CI review states: menu open/forced states, Settings, installer.
    readonly property bool demoStates: (typeof Startup !== "undefined" && Startup.state === "states")
    readonly property bool demoSettings: (typeof Startup !== "undefined" && Startup.state === "settings")
    readonly property bool demoInstall: (typeof Startup !== "undefined" && Startup.state === "install")
    readonly property int installStep: (typeof Startup !== "undefined" && Startup.installStep) ? Startup.installStep : 1
    property string currentApp: "Files"
    property bool settingsOpen: false

    function closeSettings() {
        settingsOpen = false;
        currentApp = "Files";
        dock.activeIndex = 0;
    }

    FocusScope {
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: {
            if (root.demoInstall)
                return;
            if (topBar.menuOpen)
                topBar.menuOpen = false;
            else if (root.settingsOpen)
                root.closeSettings();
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
            visible: !root.demoInstall
            appName: root.currentApp
            previewStates: root.demoStates
            onPrivacyClicked: {
                if (root.settingsOpen)
                    settingsView.selectedPage = "privacy";
                else
                    privacyPanel.open = true;
            }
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

        SettingsView {
            id: settingsView
            theme: theme
            anchors.top: topBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.topMargin: theme.px(24)
            anchors.bottomMargin: theme.px(96)
            anchors.leftMargin: theme.px(24)
            anchors.rightMargin: theme.px(24)
            open: root.settingsOpen
            previewStates: root.demoStates || root.demoSettings
            onCloseRequested: root.closeSettings()
        }

        InstallerView {
            id: installer
            anchors.fill: parent
            visible: root.demoInstall
            theme: theme
            initialStep: root.installStep
            previewStates: root.demoInstall
            onQuitRequested: Qt.quit()
            onInstallRequested: {
                // The backend is real and tested in CI; the privileged wiring
                // arrives with the live image (declared Phase 6 gap).
            }
        }

        Dock {
            id: dock
            theme: theme
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: theme.px(16)
            visible: !root.demoInstall
            activeIndex: 0
            previewHoverIndex: root.demoStates ? 1 : -1
            onActivated: (index, name) => {
                root.currentApp = name;
                dock.activeIndex = index;
                if (name === "Settings") {
                    root.settingsOpen = true;
                    privacyPanel.open = false;
                } else {
                    root.settingsOpen = false;
                }
            }
        }
    }

    Component.onCompleted: {
        if (demoInstall) {
            privacyPanel.open = false;
            topBar.menuOpen = false;
        }
        if (demoSettings) {
            root.currentApp = "Settings";
            dock.activeIndex = 5;
            root.settingsOpen = true;
            privacyPanel.open = false;
        }
        if (demoStates) {
            topBar.menuOpen = true;
            if (typeof Privacy !== "undefined" && Privacy.available)
                Privacy.revoke("Maps", "location");
        }
    }
}
