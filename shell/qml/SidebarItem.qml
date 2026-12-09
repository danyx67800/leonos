// LeonOS shell — one Settings sidebar entry with selected, hover and
// keyboard-focus states.

import QtQuick

Item {
    id: item
    required property Theme theme
    property string text: ""
    property bool selected: false
    // Forced hover for CI review screenshots only.
    property bool previewHover: false
    signal clicked()

    implicitHeight: theme.px(34)
    activeFocusOnTab: true

    readonly property bool hovered: (mouse.containsMouse && !theme.headless) || previewHover

    Rectangle {
        anchors.fill: parent
        radius: item.theme.radius1
        color: item.selected ? item.theme.accentSoft
                             : (item.hovered ? item.theme.surface3 : "transparent")
        border.width: item.activeFocus ? 2 : 0
        border.color: item.theme.accent
    }

    Rectangle {
        visible: item.selected
        width: 2
        height: item.height - item.theme.px(12)
        radius: 1
        color: item.theme.accent
        anchors.left: parent.left
        anchors.leftMargin: item.theme.px(4)
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        x: item.theme.px(14)
        text: item.text
        color: item.selected ? item.theme.textPrimary : item.theme.textSecondary
        font.family: item.theme.fontSans
        font.pixelSize: item.theme.textBody
        font.weight: item.selected ? Font.DemiBold : Font.Normal
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            item.forceActiveFocus();
            item.clicked();
        }
    }

    Keys.onSpacePressed: item.clicked()
    Keys.onReturnPressed: item.clicked()
    Keys.onEnterPressed: item.clicked()
}
