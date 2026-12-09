// LeonOS shell — top bar. Left: active app and its menu. Right: privacy
// indicator (visible while a sensor is in use), network, clock.
// No fake glass: the bar keeps a near-opaque surface until the compositor
// can blur what is behind it (docs/DESIGN.md section 6).

import QtQuick

Item {
    id: bar
    required property Theme theme
    property string appName: "Files"
    // Forced states for CI review screenshots only.
    property bool previewStates: false
    property alias menuOpen: menu.visible
    signal privacyClicked()

    Rectangle {
        anchors.fill: parent
        color: bar.theme.surface1
        opacity: 0.96
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: bar.theme.border
    }

    BarButton {
        id: appButton
        theme: bar.theme
        text: bar.appName
        x: bar.theme.px(8)
        height: bar.theme.px(22)
        anchors.verticalCenter: parent.verticalCenter
        onClicked: menu.visible = !menu.visible
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: bar.theme.px(8)
        anchors.verticalCenter: parent.verticalCenter
        spacing: bar.theme.px(2)

        BarButton {
            theme: bar.theme
            text: "● Camera in use"
            textColor: bar.theme.accent
            height: bar.theme.px(22)
            previewHover: bar.previewStates
            onClicked: bar.privacyClicked()
        }

        Item {
            width: network.implicitWidth + bar.theme.px(12)
            height: bar.height

            Text {
                id: network
                anchors.centerIn: parent
                text: "Wi‑Fi 82%"
                color: bar.theme.textPrimary
                font.family: bar.theme.fontSans
                font.pixelSize: bar.theme.textCaption
            }
        }

        Item {
            width: clock.implicitWidth + bar.theme.px(8)
            height: bar.height

            Text {
                id: clock
                anchors.centerIn: parent
                text: "09:41"
                color: bar.theme.textPrimary
                font.family: bar.theme.fontMono
                font.pixelSize: bar.theme.textCaption
            }
        }
    }

    // App menu. Items are keyboard reachable while the menu is open; the
    // disabled entry is real (there is no window to close in Phase 4).
    Rectangle {
        id: menu
        visible: false
        x: appButton.x
        y: appButton.y + appButton.height + bar.theme.px(4)
        width: bar.theme.px(192)
        height: menuItems.implicitHeight + bar.theme.px(8)
        radius: bar.theme.radius1
        color: bar.theme.surface1
        border.width: 1
        border.color: bar.theme.border
        z: 20

        Column {
            id: menuItems
            x: bar.theme.px(4)
            y: bar.theme.px(4)
            width: parent.width - bar.theme.px(8)

            Repeater {
                model: [
                    { label: "New window", enabled: true },
                    { label: "Open…", enabled: true },
                    { label: "Close window", enabled: false },
                    { label: "Settings…", enabled: true }
                ]

                delegate: Item {
                    id: menuRow
                    required property int index
                    required property var modelData

                    width: menuItems.width
                    height: bar.theme.px(26)
                    activeFocusOnTab: modelData.enabled && menu.visible

                    readonly property bool hovered: ((rowMouse.containsMouse && !bar.theme.headless) || (bar.previewStates && index === 0)) && modelData.enabled

                    function choose() {
                        if (!menuRow.modelData.enabled)
                            return;
                        menu.visible = false;
                        appButton.forceActiveFocus();
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: bar.theme.radius1
                        color: menuRow.hovered ? bar.theme.surface2 : "transparent"
                        border.width: menuRow.activeFocus ? 1 : 0
                        border.color: bar.theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: bar.theme.px(8)
                        text: menuRow.modelData.label
                        color: menuRow.modelData.enabled ? bar.theme.textPrimary : bar.theme.textDisabled
                        font.family: bar.theme.fontSans
                        font.pixelSize: bar.theme.textBody
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: menuRow.modelData.enabled
                        onClicked: menuRow.choose()
                    }

                    Keys.onSpacePressed: menuRow.choose()
                    Keys.onReturnPressed: menuRow.choose()
                    Keys.onEnterPressed: menuRow.choose()
                }
            }
        }
    }
}
