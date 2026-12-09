// LeonOS shell — Settings (Phase 5).
//
// Centered window with a searchable sidebar and one purpose per page.
// Privacy reads the live feed from services/leon-privacy (D-Bus); Updates
// and About state only what is true in this build.

import QtQuick

Item {
    id: view
    required property Theme theme
    property bool open: false
    // Focus ring on the first privacy switch for CI review screenshots.
    property bool previewStates: false
    property string selectedPage: "privacy"
    property string search: ""
    signal closeRequested()

    readonly property var pages: [
        { key: "privacy", title: "Privacy" },
        { key: "updates", title: "Updates" },
        { key: "about", title: "About" }
    ]

    visible: opacity > 0.01
    opacity: open ? 1.0 : 0.0
    Behavior on opacity {
        NumberAnimation { duration: view.theme.motionPanel; easing.type: Easing.OutCubic }
    }

    function filteredPages() {
        const query = search.trim().toLowerCase();
        if (query === "")
            return pages;
        return pages.filter(page => page.title.toLowerCase().indexOf(query) !== -1);
    }

    Rectangle {
        id: frame
        anchors.centerIn: parent
        width: Math.min(theme.px(960), view.width)
        height: Math.min(theme.px(640), view.height)
        radius: theme.radius2
        color: theme.surface1
        border.width: 1
        border.color: theme.border

        Row {
            anchors.fill: parent
            anchors.margins: theme.px(8)
            spacing: theme.px(8)

            // --------------------------------------------------- sidebar
            Rectangle {
                id: sidebar
                width: theme.px(224)
                height: parent.height
                radius: theme.radius2
                color: theme.surface2

                Text {
                    x: view.theme.px(12)
                    y: view.theme.px(12)
                    text: "Settings"
                    color: view.theme.textPrimary
                    font.family: view.theme.fontSans
                    font.pixelSize: view.theme.textTitle
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    id: searchBox
                    x: view.theme.px(12)
                    y: view.theme.px(40)
                    width: parent.width - view.theme.px(24)
                    height: view.theme.px(28)
                    radius: view.theme.radius1
                    color: view.theme.surface1
                    border.width: searchInput.activeFocus ? 2 : 1
                    border.color: searchInput.activeFocus ? view.theme.accent
                                                          : view.theme.border

                    TextInput {
                        id: searchInput
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: view.theme.px(8)
                        anchors.rightMargin: view.theme.px(8)
                        color: view.theme.textPrimary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textCaption
                        selectionColor: view.theme.accent
                        selectedTextColor: view.theme.accentOn
                        onTextChanged: view.search = text
                        Keys.onEscapePressed: view.closeRequested()

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: searchInput.text.length === 0
                            text: "Search settings"
                            color: view.theme.textSecondary
                            font.family: view.theme.fontSans
                            font.pixelSize: view.theme.textCaption
                        }
                    }
                }

                Column {
                    id: pageList
                    x: view.theme.px(8)
                    y: view.theme.px(80)
                    width: parent.width - view.theme.px(16)
                    spacing: view.theme.px(2)

                    Repeater {
                        model: view.filteredPages()
                        delegate: SidebarItem {
                            required property var modelData
                            width: pageList.width
                            theme: view.theme
                            text: modelData.title
                            selected: view.selectedPage === modelData.key
                            previewHover: view.previewStates && modelData.key === "updates"
                            onClicked: view.selectedPage = modelData.key
                        }
                    }
                }

                Text {
                    visible: view.filteredPages().length === 0
                    x: view.theme.px(14)
                    y: pageList.y
                    text: "No settings match"
                    color: view.theme.textSecondary
                    font.family: view.theme.fontSans
                    font.pixelSize: view.theme.textCaption
                }

                Text {
                    x: view.theme.px(12)
                    anchors.bottom: closeButton.top
                    anchors.bottomMargin: view.theme.px(8)
                    text: "LeonOS 0.1.0"
                    color: view.theme.textSecondary
                    font.family: view.theme.fontSans
                    font.pixelSize: view.theme.textCaption
                }

                BarButton {
                    id: closeButton
                    x: view.theme.px(12)
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: view.theme.px(12)
                    theme: view.theme
                    text: "Close"
                    onClicked: view.closeRequested()
                }
            }

            // --------------------------------------------------- content
            Item {
                id: content
                width: parent.width - sidebar.width - view.theme.px(8)
                height: parent.height

                // ------------------------------------------- privacy
                Item {
                    anchors.fill: parent
                    visible: view.selectedPage === "privacy"

                    Text {
                        id: privacyTitle
                        x: view.theme.px(8)
                        text: "Privacy"
                        color: view.theme.textPrimary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textDisplay
                        font.weight: Font.DemiBold
                    }

                    Text {
                        id: privacySubtitle
                        x: view.theme.px(8)
                        y: privacyTitle.height + view.theme.px(2)
                        width: parent.width - view.theme.px(168)
                        text: "Camera, microphone, location and files — last 7 days, this device only."
                        color: view.theme.textSecondary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textBody
                        wrapMode: Text.WordWrap
                    }

                    BarButton {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.rightMargin: view.theme.px(8)
                        theme: view.theme
                        text: "Clear history"
                        enabled: Privacy.available && Privacy.accesses.length > 0
                        onClicked: Privacy.clearHistory()
                    }

                    ListView {
                        id: privacyList
                        x: view.theme.px(8)
                        y: view.theme.px(76)
                        width: parent.width - view.theme.px(16)
                        height: parent.height - view.theme.px(76) - view.theme.px(48)
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: Privacy.available ? Privacy.accesses : []

                        delegate: PrivacyRow {
                            required property int index
                            required property var modelData
                            width: privacyList.width
                            theme: view.theme
                            app: modelData.app
                            kind: modelData.kind
                            when: modelData.when
                            allowed: modelData.allowed
                            previewFocus: view.previewStates && index === 0
                            showDivider: index < privacyList.count - 1
                            onRevokeRequested: Privacy.revoke(app, kind)
                            onRestoreRequested: Privacy.restore(app, kind)
                        }
                    }

                    Text {
                        anchors.centerIn: privacyList
                        width: parent.width - view.theme.px(64)
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        visible: privacyList.count === 0
                        text: !Privacy.available
                              ? "The privacy service is not running. Access history is unavailable."
                              : "No access recorded in the last 7 days."
                        color: view.theme.textSecondary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textBody
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: view.theme.px(8)
                        anchors.rightMargin: view.theme.px(8)
                        text: "Records stay on this device and are deleted after 7 days. Clearing the history keeps revocations."
                        color: view.theme.textSecondary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textCaption
                        wrapMode: Text.WordWrap
                    }
                }

                // ------------------------------------------- updates
                Item {
                    anchors.fill: parent
                    visible: view.selectedPage === "updates"

                    Text {
                        x: view.theme.px(8)
                        text: "Updates"
                        color: view.theme.textPrimary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textDisplay
                        font.weight: Font.DemiBold
                    }
                    Text {
                        x: view.theme.px(8)
                        y: view.theme.px(48)
                        width: parent.width - view.theme.px(16)
                        text: "This development build has no update service.\n\nLeonOS does not check for updates or download anything in the background. The signed OTA updater and its rollback arrive in Phase 7."
                        color: view.theme.textSecondary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textBody
                        wrapMode: Text.WordWrap
                    }
                }

                // --------------------------------------------- about
                Item {
                    anchors.fill: parent
                    visible: view.selectedPage === "about"

                    Text {
                        x: view.theme.px(8)
                        text: "About"
                        color: view.theme.textPrimary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textDisplay
                        font.weight: Font.DemiBold
                    }

                    Column {
                        x: view.theme.px(8)
                        y: view.theme.px(48)
                        spacing: view.theme.px(16)

                        Repeater {
                            model: [
                                { label: "Version", value: "0.1.0 — Phase 5 development" },
                                { label: "Base", value: "Debian 13 (Trixie)" },
                                { label: "Shell", value: "Qt 6 / QML" },
                                { label: "Compositor", value: "Smithay (Rust)" },
                                { label: "Licence", value: "GPL-3.0" },
                                { label: "Telemetry", value: "None" }
                            ]

                            delegate: Column {
                                required property var modelData
                                spacing: view.theme.px(2)

                                Text {
                                    text: modelData.label
                                    color: view.theme.textSecondary
                                    font.family: view.theme.fontSans
                                    font.pixelSize: view.theme.textCaption
                                }
                                Text {
                                    text: modelData.value
                                    color: view.theme.textPrimary
                                    font.family: view.theme.fontSans
                                    font.pixelSize: view.theme.textBody
                                }
                            }
                        }

                        Column {
                            spacing: view.theme.px(2)

                            Text {
                                text: "Privacy service"
                                color: view.theme.textSecondary
                                font.family: view.theme.fontSans
                                font.pixelSize: view.theme.textCaption
                            }
                            Text {
                                text: Privacy.available ? "Connected" : "Not running"
                                color: view.theme.textPrimary
                                font.family: view.theme.fontSans
                                font.pixelSize: view.theme.textBody
                            }
                        }
                    }
                }
            }
        }
    }
}
