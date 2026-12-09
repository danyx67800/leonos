// LeonOS shell — switch with hover, focus and disabled states.
// previewFocus exists only for CI review screenshots; it shows the keyboard
// focus ring without a real keyboard. Space/Enter toggle when focused.

import QtQuick

Item {
    id: control
    required property Theme theme
    property bool checked: true
    property bool previewFocus: false
    signal toggled(bool value)

    readonly property bool hovered: enabled && mouse.containsMouse && !theme.headless
    readonly property bool focused: activeFocus || previewFocus

    implicitWidth: theme.px(36)
    implicitHeight: theme.px(20)
    activeFocusOnTab: enabled
    opacity: enabled ? 1.0 : 0.45

    function toggle() {
        if (!enabled)
            return;
        checked = !checked;
        toggled(checked);
    }

    // Focus ring, drawn outside the track so it stays visible on the
    // accent-filled state.
    Rectangle {
        anchors.fill: parent
        anchors.margins: -control.theme.px(3)
        radius: height / 2
        color: "transparent"
        border.width: 2
        border.color: control.theme.accent
        visible: control.focused
    }

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: control.checked ? control.theme.accent
                              : (control.hovered ? control.theme.surface3 : control.theme.surface2)
        border.width: control.checked ? 0 : 1
        border.color: control.theme.border
        Behavior on color {
            ColorAnimation { duration: control.theme.motionMicro; easing.type: Easing.OutCubic }
        }
    }

    Rectangle {
        id: knob
        width: parent.height - control.theme.px(4)
        height: width
        radius: width / 2
        y: control.theme.px(2)
        x: control.checked ? control.width - width - control.theme.px(2) : control.theme.px(2)
        color: control.checked ? control.theme.accentOn : control.theme.textSecondary
        Behavior on x {
            NumberAnimation { duration: control.theme.motionMicro; easing.type: Easing.OutCubic }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: control.toggle()
    }

    Keys.onSpacePressed: control.toggle()
    Keys.onReturnPressed: control.toggle()
    Keys.onEnterPressed: control.toggle()
}
