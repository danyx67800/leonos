// LeonOS shell — small bar button with hover, focus and disabled states.
// Space/Enter activate it when it has keyboard focus.

import QtQuick

Item {
    id: control
    required property Theme theme
    property string text: ""
    property color textColor: theme.textPrimary
    property bool mono: false
    // Forced hover for CI review screenshots only; runtime uses the pointer.
    property bool previewHover: false

    readonly property bool hovered: enabled && ((mouse.containsMouse && !theme.headless) || previewHover)

    signal clicked()

    implicitWidth: label.implicitWidth + theme.px(12)
    implicitHeight: theme.px(22)
    activeFocusOnTab: enabled

    Rectangle {
        anchors.fill: parent
        radius: control.theme.radius1
        color: control.hovered ? control.theme.surface2 : "transparent"
        border.width: control.activeFocus ? 2 : 0
        border.color: control.theme.accent
        Behavior on color {
            ColorAnimation { duration: control.theme.motionMicro; easing.type: Easing.OutCubic }
        }
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: control.text
        color: control.enabled ? control.textColor : control.theme.textDisabled
        font.family: control.mono ? control.theme.fontMono : control.theme.fontSans
        font.pixelSize: control.theme.textCaption
        font.weight: Font.Medium
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: control.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: control.clicked()
    }

    Keys.onSpacePressed: {
        if (control.enabled)
            control.clicked();
    }
    Keys.onReturnPressed: {
        if (control.enabled)
            control.clicked();
    }
    Keys.onEnterPressed: {
        if (control.enabled)
            control.clicked();
    }
}
