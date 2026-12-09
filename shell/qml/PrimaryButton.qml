// LeonOS shell — primary action button (one per screen at most).
// Accent fill, hover, keyboard focus and disabled states.

import QtQuick

Item {
    id: button
    required property Theme theme
    property string text: ""
    // Forced hover/focus for CI review screenshots only.
    property bool previewHover: false
    property bool previewFocus: false
    signal clicked()

    readonly property bool hovered: enabled && ((mouse.containsMouse && !theme.headless) || previewHover)
    readonly property bool focused: activeFocus || previewFocus

    implicitWidth: label.implicitWidth + theme.px(32)
    implicitHeight: theme.px(32)
    activeFocusOnTab: enabled

    Rectangle {
        anchors.fill: parent
        anchors.margins: -button.theme.px(3)
        radius: button.theme.radius1 + button.theme.px(3)
        color: "transparent"
        border.width: 2
        border.color: button.theme.accent
        visible: button.focused
    }

    Rectangle {
        anchors.fill: parent
        radius: button.theme.radius1
        color: button.enabled ? button.theme.accent : button.theme.surface3
        opacity: button.enabled && button.hovered ? 0.88 : 1.0
        Behavior on opacity {
            NumberAnimation { duration: button.theme.motionMicro; easing.type: Easing.OutCubic }
        }
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: button.text
        color: button.enabled ? button.theme.accentOn : button.theme.textDisabled
        font.family: button.theme.fontSans
        font.pixelSize: button.theme.textBody
        font.weight: Font.DemiBold
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: button.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }

    Keys.onSpacePressed: {
        if (button.enabled)
            button.clicked();
    }
    Keys.onReturnPressed: {
        if (button.enabled)
            button.clicked();
    }
    Keys.onEnterPressed: {
        if (button.enabled)
            button.clicked();
    }
}
