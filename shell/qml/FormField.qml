// LeonOS shell — labeled text field with a focus state.
// Used by the installer account screen.

import QtQuick

Item {
    id: field
    required property Theme theme
    property string label: ""
    property string text: ""
    property bool password: false
    property bool previewFocus: false

    implicitHeight: theme.px(64)

    Text {
        anchors.top: parent.top
        anchors.left: parent.left
        text: field.label
        color: field.theme.textSecondary
        font.family: field.theme.fontSans
        font.pixelSize: field.theme.textCaption
    }

    Rectangle {
        id: box
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: field.theme.px(32)
        radius: field.theme.radius1
        color: field.theme.surface1
        border.width: input.activeFocus || field.previewFocus ? 2 : 1
        border.color: input.activeFocus || field.previewFocus
                      ? field.theme.accent : field.theme.border

        TextInput {
            id: input
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: field.theme.px(10)
            anchors.rightMargin: field.theme.px(10)
            text: field.text
            echoMode: field.password ? TextInput.Password : TextInput.Normal
            color: field.theme.textPrimary
            font.family: field.theme.fontSans
            font.pixelSize: field.theme.textBody
            selectionColor: field.theme.accent
            selectedTextColor: field.theme.accentOn
            activeFocusOnTab: true
        }
    }
}
