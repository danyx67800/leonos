// LeonOS shell — privacy panel (identity component, docs/DESIGN.md s.10).
// Lists sensor and file access from the last 7 days with time and a
// revoke/restore switch. The data is live: it comes from the leon-privacy
// session service through the PrivacyClient bridge. No sample rows.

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

            Text {
                width: parent.width
                visible: !Privacy.available
                text: "The privacy service is not running. Access history is unavailable."
                color: panel.theme.warning
                font.family: panel.theme.fontSans
                font.pixelSize: panel.theme.textBody
                wrapMode: Text.WordWrap
            }

            Text {
                width: parent.width
                visible: Privacy.available && Privacy.accesses.length === 0
                text: "No access recorded in the last 7 days."
                color: panel.theme.textSecondary
                font.family: panel.theme.fontSans
                font.pixelSize: panel.theme.textBody
                wrapMode: Text.WordWrap
            }

            Column {
                width: parent.width
                spacing: 0
                visible: Privacy.available && Privacy.accesses.length > 0

                Repeater {
                    model: Privacy.available ? Privacy.accesses.slice(0, 4) : []

                    delegate: PrivacyRow {
                        required property int index
                        required property var modelData
                        width: column.width
                        theme: panel.theme
                        app: modelData.app
                        kind: modelData.kind
                        when: modelData.when
                        allowed: modelData.allowed
                        previewFocus: panel.previewStates && index === 0
                        showDivider: index < Math.min(Privacy.accesses.length, 4) - 1
                        onRevokeRequested: Privacy.revoke(app, kind)
                        onRestoreRequested: Privacy.restore(app, kind)
                    }
                }
            }

            Text {
                width: parent.width
                visible: Privacy.available
                text: "Revoking takes effect immediately. This record stays on this device and is deleted after 7 days."
                color: panel.theme.textSecondary
                font.family: panel.theme.fontSans
                font.pixelSize: panel.theme.textCaption
                wrapMode: Text.WordWrap
            }
        }
    }
}
