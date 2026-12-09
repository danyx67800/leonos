// LeonOS shell — Phase 3 skeleton.
//
// What is real: it is the actual Qt 6 / QML app that will host the shell,
// rendering with the design tokens and the IBM Plex fonts.
// What is not: window management, live system data (clock, battery, network
// are fixed sample values), search, settings pages. Those come in Phase 4.
//
// Layout follows docs/DESIGN.md: glass only on the top bar and the control
// panel — here only the top bar uses a translucent fill, and the dock stays
// a plain surface (L1 shadow) so nothing pretends to be final glass.

import QtQuick
import LeonOSShell

Window {
    id: root
    visible: true
    width: 1440
    height: 900
    color: theme.surface0
    title: "LeonOS shell — Phase 3 skeleton"

    Theme { id: theme }

    // ---------------------------------------------------------------- bar
    Rectangle {
        id: topBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 28
        color: theme.surface1
        opacity: 0.96

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: theme.border
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: theme.space4
            text: "LeonOS"
            color: theme.textPrimary
            font.family: theme.fontSans
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: theme.space4
            spacing: theme.space4

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "● Camera in use"
                color: theme.accent
                font.family: theme.fontSans
                font.pixelSize: theme.textCaption
                font.weight: Font.DemiBold
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Wi‑Fi  82%"
                color: theme.textPrimary
                font.family: theme.fontSans
                font.pixelSize: theme.textCaption
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "09:41"
                color: theme.textPrimary
                font.family: theme.fontMono
                font.pixelSize: theme.textCaption
            }
        }
    }

    // -------------------------------------------------------------- panel
    // Height follows the content: no fixed box with dead space inside.
    Rectangle {
        id: panel
        width: 720
        anchors.horizontalCenter: parent.horizontalCenter
        y: topBar.height + theme.space12
        height: content.implicitHeight + theme.space6 * 2
        radius: theme.radius2
        color: theme.surface1
        border.width: 1
        border.color: theme.border

        Column {
            id: content
            x: theme.space6
            y: theme.space6
            width: parent.width - theme.space6 * 2
            spacing: theme.space4

            Column {
                width: parent.width
                spacing: theme.space1

                Text {
                    text: "LeonOS shell"
                    color: theme.textPrimary
                    font.family: theme.fontSans
                    font.pixelSize: theme.textDisplay
                    font.weight: Font.DemiBold
                }
                Text {
                    text: "Phase 3 skeleton — tokens, fonts and layout in the real app."
                    color: theme.textSecondary
                    font.family: theme.fontSans
                    font.pixelSize: theme.textBody
                }
            }

            Column {
                width: parent.width
                spacing: 0

                Repeater {
                    model: [
                        { title: "Privacy", detail: "1 app used the camera today — review it" },
                        { title: "Updates", detail: "Update ready — restart when you choose" },
                        { title: "Network", detail: "HomeNet — connected" }
                    ]

                    delegate: Rectangle {
                        required property int index
                        required property var modelData
                        width: parent.width
                        height: 56
                        color: "transparent"

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: theme.border
                            visible: index < 2
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                text: modelData.title
                                color: theme.textPrimary
                                font.family: theme.fontSans
                                font.pixelSize: theme.textBody
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: modelData.detail
                                color: theme.textSecondary
                                font.family: theme.fontSans
                                font.pixelSize: theme.textCaption
                            }
                        }
                    }
                }
            }
        }
    }

    // --------------------------------------------------------------- dock
    Rectangle {
        id: dock
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: theme.space4
        width: dockRow.width + theme.space4
        height: 64
        radius: theme.radius2
        color: theme.surface1
        border.width: 1
        border.color: theme.border

        Row {
            id: dockRow
            anchors.centerIn: parent
            spacing: theme.space2

            Repeater {
                model: ["Files", "Browser", "Mail", "Documents", "Terminal", "Settings", "Apps"]

                delegate: Rectangle {
                    required property int index
                    required property string modelData

                    width: 48
                    height: 48
                    radius: theme.radius1
                    color: theme.surface2

                    Text {
                        anchors.centerIn: parent
                        text: modelData.charAt(0)
                        color: theme.textPrimary
                        font.family: theme.fontSans
                        font.pixelSize: theme.textTitle
                        font.weight: Font.DemiBold
                    }

                    // Active app indicator: a small dot, not a glow.
                    Rectangle {
                        visible: index === 0
                        width: 4
                        height: 4
                        radius: 2
                        color: theme.accent
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: -6
                    }
                }
            }
        }
    }
}
