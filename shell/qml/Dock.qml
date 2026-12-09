// LeonOS shell — Dock. Tiles take keyboard focus (Space/Enter activates),
// hover is a surface step, the active app is a 4px dot. No magnification:
// docs/DESIGN.md allows it only when 60fps is verified on target hardware.

import QtQuick

Item {
    id: dock
    required property Theme theme
    property var apps: ["Files", "Browser", "Mail", "Documents", "Terminal", "Settings", "Apps"]
    property int activeIndex: 0
    // Forced hover on one tile for CI review screenshots only (-1 = none).
    property int previewHoverIndex: -1
    signal activated(int index, string name)

    implicitWidth: surface.width
    implicitHeight: surface.height

    Rectangle {
        id: surface
        width: row.width + dock.theme.px(16)
        height: dock.theme.px(64)
        radius: dock.theme.radius2
        color: dock.theme.surface1
        border.width: 1
        border.color: dock.theme.border

        Row {
            id: row
            anchors.centerIn: parent
            spacing: dock.theme.px(8)

            Repeater {
                model: dock.apps

                delegate: Item {
                    id: tile
                    required property int index
                    required property string modelData

                    width: dock.theme.px(48)
                    height: dock.theme.px(48)
                    activeFocusOnTab: true

                    readonly property bool hovered: (mouse.containsMouse && !dock.theme.headless) || dock.previewHoverIndex === index

                    Rectangle {
                        anchors.fill: parent
                        radius: dock.theme.radius1
                        color: tile.hovered ? dock.theme.surface3 : dock.theme.surface2
                        border.width: tile.activeFocus ? 2 : 0
                        border.color: dock.theme.accent
                        Behavior on color {
                            ColorAnimation { duration: dock.theme.motionMicro; easing.type: Easing.OutCubic }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: tile.modelData.charAt(0)
                        color: dock.theme.textPrimary
                        font.family: dock.theme.fontSans
                        font.pixelSize: dock.theme.textTitle
                        font.weight: Font.DemiBold
                    }

                    // Active app indicator: a small dot, not a glow.
                    Rectangle {
                        visible: dock.activeIndex === tile.index
                        width: dock.theme.px(4)
                        height: dock.theme.px(4)
                        radius: width / 2
                        color: dock.theme.accent
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: -dock.theme.px(6)
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            tile.forceActiveFocus();
                            dock.activated(tile.index, tile.modelData);
                        }
                    }

                    Keys.onSpacePressed: dock.activated(tile.index, tile.modelData)
                    Keys.onReturnPressed: dock.activated(tile.index, tile.modelData)
                    Keys.onEnterPressed: dock.activated(tile.index, tile.modelData)
                }
            }
        }
    }
}
