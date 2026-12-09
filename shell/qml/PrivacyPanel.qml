// LeonOS shell — privacy panel (identity component, docs/DESIGN.md s.10).
// Lists sensor and file access from the last 7 days, with time and a
// revoke switch. Data is local sample data in Phase 4; the real feed from
// xdg-desktop-portal + the leon-privacy service comes in Phase 5.

import QtQuick

Item {
    id: panel
    required property Theme theme
    property bool open: true
    // Forced focus ring and revoked row for CI review screenshots only.
    property bool previewStates: false
    signal closeRequested()

    visible: opacity > 0.01
    opacity: open ? 1.0 : 0.0
    Behavior on opacity {
        NumberAnimation { duration: panel.theme.motionPanel; easing.type: Easing.OutCubic }
    }

    implicitWidth: box.width
    implicitHeight: box.height

    function revoke(index) { usage.setProperty(index, "granted", false) }

    ListModel {
        id: usage
        ListElement { appName: "Camera"; kind: "Camera"; time: "Today, 09:08"; granted: true }
        ListElement { appName: "Files"; kind: "Files"; time: "Today, 08:12"; granted: true }
        ListElement { appName: "Maps"; kind: "Location"; time: "Yesterday, 18:40"; granted: true }
        ListElement { appName: "Recorder"; kind: "Microphone"; time: "Yesterday, 16:02"; granted: true }
    }

    Rectangle {
        id: box
        width: panel.theme.px(720)
        height: column.implicitHeight + panel.theme.px(48)
        radius: panel.theme.radius2
        color: panel.theme.surface1
        border.width: 1
        border.color: panel.theme.border

        Column {
            id: column
            x: panel.theme.px(24)
            y: panel.theme.px(24)
            width: parent.width - panel.theme.px(48)
            spacing: panel.theme.px(16)

            Item {
                width: parent.width
                height: Math.max(heading.implicitHeight, closeButton.implicitHeight)

                Column {
                    id: heading
                    width: parent.width - panel.theme.px(80)
                    spacing: panel.theme.px(2)

                    Text {
                        text: "Privacy"
                        color: panel.theme.textPrimary
                        font.family: panel.theme.fontSans
                        font.pixelSize: panel.theme.textDisplay
                        font.weight: Font.DemiBold
                    }
                    Text {
                        width: parent.width
                        text: "Camera, microphone, location and files — last 7 days, this device only."
                        color: panel.theme.textSecondary
                        font.family: panel.theme.fontSans
                        font.pixelSize: panel.theme.textBody
                        wrapMode: Text.WordWrap
                    }
                }

                BarButton {
                    id: closeButton
                    theme: panel.theme
                    text: "Close"
                    anchors.top: parent.top
                    anchors.right: parent.right
                    height: panel.theme.px(22)
                    onClicked: panel.closeRequested()
                }
            }

            Column {
                width: parent.width
                spacing: 0

                Repeater {
                    model: usage

                    delegate: Item {
                        id: row
                        required property int index
                        required property string appName
                        required property string kind
                        required property string time
                        required property bool granted

                        width: column.width
                        height: panel.theme.px(56)

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: panel.theme.border
                            visible: row.index < usage.count - 1
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: panel.theme.px(2)

                            Text {
                                text: row.appName
                                color: row.granted ? panel.theme.textPrimary : panel.theme.textSecondary
                                font.family: panel.theme.fontSans
                                font.pixelSize: panel.theme.textBody
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: row.granted ? row.kind + " · " + row.time : "Access revoked"
                                color: row.granted ? panel.theme.textSecondary : panel.theme.warning
                                font.family: panel.theme.fontSans
                                font.pixelSize: panel.theme.textCaption
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: panel.theme.px(10)

                            Item {
                                width: statusText.implicitWidth
                                height: panel.theme.px(20)

                                Text {
                                    id: statusText
                                    anchors.centerIn: parent
                                    text: row.granted ? "Allowed" : "Revoked"
                                    color: row.granted ? panel.theme.textSecondary : panel.theme.warning
                                    font.family: panel.theme.fontSans
                                    font.pixelSize: panel.theme.textCaption
                                }
                            }

                            LeonSwitch {
                                theme: panel.theme
                                checked: row.granted
                                previewFocus: panel.previewStates && row.index === 0
                                onToggled: usage.setProperty(row.index, "granted", value)
                            }
                        }
                    }
                }
            }

            Text {
                width: parent.width
                text: "Revoking takes effect immediately. This record stays on this device and is deleted after 7 days."
                color: panel.theme.textSecondary
                font.family: panel.theme.fontSans
                font.pixelSize: panel.theme.textCaption
                wrapMode: Text.WordWrap
            }
        }
    }
}
