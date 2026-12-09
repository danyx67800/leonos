// LeonOS installer UI — Phase 6 prototype.
//
// One decision per screen: Disk → Account → Confirm. The backend
// (installer/leon-install) is real and tested in CI; this QML flow is not
// wired to it yet, and the disk values below are prototype data until disk
// detection exists. The live image runs the real installer app.

import QtQuick

Item {
    id: view
    required property Theme theme
    property int initialStep: 1
    property int step: initialStep
    // Forced hover/focus for CI review screenshots only.
    property bool previewStates: false

    signal installRequested()
    signal quitRequested()

    Rectangle {
        anchors.fill: parent
        color: view.theme.surface0
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(view.theme.px(720), view.width - view.theme.px(48))
        height: Math.min(view.theme.px(520), view.height - view.theme.px(48))
        radius: view.theme.radius2
        color: view.theme.surface1
        border.width: 1
        border.color: view.theme.border

        // ------------------------------------------------ step indicator
        Row {
            id: steps
            x: view.theme.px(24)
            y: view.theme.px(24)
            spacing: view.theme.px(20)

            Repeater {
                model: [
                    { number: 1, label: "Disk" },
                    { number: 2, label: "Account" },
                    { number: 3, label: "Confirm" }
                ]

                delegate: Item {
                    required property var modelData
                    width: stepLabel.implicitWidth
                    height: stepLabel.height + view.theme.px(6)

                    Text {
                        id: stepLabel
                        text: modelData.number + "  " + modelData.label
                        color: view.step === modelData.number
                               ? view.theme.accent
                               : (view.step > modelData.number
                                  ? view.theme.textPrimary : view.theme.textSecondary)
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textCaption
                        font.weight: view.step === modelData.number
                                     ? Font.DemiBold : Font.Normal
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 2
                        radius: 1
                        color: view.theme.accent
                        visible: view.step === modelData.number
                    }
                }
            }
        }

        // --------------------------------------------------------- disk
        Item {
            anchors.fill: parent
            anchors.margins: view.theme.px(24)
            anchors.topMargin: view.theme.px(64)
            anchors.bottomMargin: view.theme.px(72)
            visible: view.step === 1

            Text {
                id: diskTitle
                text: "Install LeonOS"
                color: view.theme.textPrimary
                font.family: view.theme.fontSans
                font.pixelSize: view.theme.textDisplay
                font.weight: Font.DemiBold
            }
            Text {
                id: diskSubtitle
                anchors.top: diskTitle.bottom
                anchors.topMargin: view.theme.px(2)
                width: parent.width
                text: "One disk, encrypted. The installer erases it."
                color: view.theme.textSecondary
                font.family: view.theme.fontSans
                font.pixelSize: view.theme.textBody
            }

            Rectangle {
                id: diskRow
                anchors.top: diskSubtitle.bottom
                anchors.topMargin: view.theme.px(24)
                width: parent.width
                height: view.theme.px(64)
                radius: view.theme.radius2
                color: view.theme.surface2
                border.width: 2
                border.color: view.theme.accent

                Rectangle {
                    id: radio
                    anchors.left: parent.left
                    anchors.leftMargin: view.theme.px(16)
                    anchors.verticalCenter: parent.verticalCenter
                    width: view.theme.px(16)
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 2
                    border.color: view.theme.accent

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width / 2
                        height: width
                        radius: width / 2
                        color: view.theme.accent
                    }
                }

                Column {
                    anchors.left: radio.right
                    anchors.leftMargin: view.theme.px(12)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: view.theme.px(2)

                    Text {
                        text: "/dev/vda"
                        color: view.theme.textPrimary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textBody
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: "64 GB · NVMe"
                        color: view.theme.textSecondary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textCaption
                    }
                }
            }

            Column {
                anchors.top: diskRow.bottom
                anchors.topMargin: view.theme.px(16)
                spacing: view.theme.px(8)

                Row {
                    spacing: view.theme.px(12)
                    Text {
                        width: view.theme.px(104)
                        text: "Encryption"
                        color: view.theme.textSecondary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textCaption
                    }
                    Text {
                        text: "LUKS2 (Argon2id)"
                        color: view.theme.textPrimary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textBody
                    }
                }
                Row {
                    spacing: view.theme.px(12)
                    Text {
                        width: view.theme.px(104)
                        text: "Filesystem"
                        color: view.theme.textSecondary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textCaption
                    }
                    Text {
                        text: "btrfs (@, @home)"
                        color: view.theme.textPrimary
                        font.family: view.theme.fontSans
                        font.pixelSize: view.theme.textBody
                    }
                }
            }
        }

        // ------------------------------------------------------ account
        Item {
            anchors.fill: parent
            anchors.margins: view.theme.px(24)
            anchors.topMargin: view.theme.px(64)
            anchors.bottomMargin: view.theme.px(72)
            visible: view.step === 2

            Text {
                id: accountTitle
                text: "Your account"
                color: view.theme.textPrimary
                font.family: view.theme.fontSans
                font.pixelSize: view.theme.textDisplay
                font.weight: Font.DemiBold
            }
            Text {
                id: accountSubtitle
                anchors.top: accountTitle.bottom
                anchors.topMargin: view.theme.px(2)
                width: parent.width
                text: "This account can install software and change settings. Root login stays disabled."
                color: view.theme.textSecondary
                font.family: view.theme.fontSans
                font.pixelSize: view.theme.textBody
                wrapMode: Text.WordWrap
            }

            Column {
                anchors.top: accountSubtitle.bottom
                anchors.topMargin: view.theme.px(20)
                width: parent.width
                spacing: view.theme.px(12)

                FormField {
                    width: parent.width
                    theme: view.theme
                    label: "Full name"
                    text: "Leon User"
                }
                FormField {
                    width: parent.width
                    theme: view.theme
                    label: "Username"
                    text: "leon"
                    previewFocus: view.previewStates
                }
                FormField {
                    width: parent.width
                    theme: view.theme
                    label: "Password"
                    text: "leonos-password"
                    password: true
                }
            }

            Text {
                anchors.top: accountSubtitle.bottom
                anchors.topMargin: view.theme.px(20 + 64 * 3 + 12 * 2 + 8)
                text: "At least 8 characters."
                color: view.theme.textSecondary
                font.family: view.theme.fontSans
                font.pixelSize: view.theme.textCaption
            }
        }

        // ------------------------------------------------------ confirm
        Item {
            anchors.fill: parent
            anchors.margins: view.theme.px(24)
            anchors.topMargin: view.theme.px(64)
            anchors.bottomMargin: view.theme.px(72)
            visible: view.step === 3

            Text {
                id: confirmTitle
                text: "Confirm"
                color: view.theme.textPrimary
                font.family: view.theme.fontSans
                font.pixelSize: view.theme.textDisplay
                font.weight: Font.DemiBold
            }
            Text {
                id: confirmSubtitle
                anchors.top: confirmTitle.bottom
                anchors.topMargin: view.theme.px(2)
                width: parent.width
                text: "Check the details. This step erases the disk."
                color: view.theme.textSecondary
                font.family: view.theme.fontSans
                font.pixelSize: view.theme.textBody
            }

            Column {
                id: summary
                anchors.top: confirmSubtitle.bottom
                anchors.topMargin: view.theme.px(20)
                width: parent.width
                spacing: view.theme.px(10)

                Repeater {
                    model: [
                        { label: "Disk", value: "/dev/vda (64 GB)" },
                        { label: "Encryption", value: "LUKS2 — recovery key after install" },
                        { label: "Filesystem", value: "btrfs (@, @home)" },
                        { label: "User", value: "Leon User (leon)" },
                        { label: "Hostname", value: "leonos" }
                    ]

                    delegate: Row {
                        required property var modelData
                        width: summary.width
                        spacing: view.theme.px(12)

                        Text {
                            width: view.theme.px(104)
                            text: modelData.label
                            color: view.theme.textSecondary
                            font.family: view.theme.fontSans
                            font.pixelSize: view.theme.textCaption
                        }
                        Text {
                            text: modelData.value
                            color: view.theme.textPrimary
                            font.family: view.theme.fontSans
                            font.pixelSize: view.theme.textBody
                        }
                    }
                }
            }

            Text {
                anchors.top: summary.bottom
                anchors.topMargin: view.theme.px(24)
                anchors.left: parent.left
                anchors.right: parent.right
                text: "All data on /dev/vda will be erased. This cannot be undone."
                color: view.theme.warning
                font.family: view.theme.fontSans
                font.pixelSize: view.theme.textBody
                font.weight: Font.DemiBold
                wrapMode: Text.WordWrap
            }
        }

        // ------------------------------------------------------- footer
        BarButton {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: view.theme.px(24)
            anchors.bottomMargin: view.theme.px(24)
            theme: view.theme
            text: "Quit"
            visible: view.step === 1
            onClicked: view.quitRequested()
        }

        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: view.theme.px(24)
            anchors.bottomMargin: view.theme.px(24)
            spacing: view.theme.px(12)

            BarButton {
                theme: view.theme
                text: "Back"
                height: view.theme.px(32)
                visible: view.step > 1
                onClicked: view.step -= 1
            }

            PrimaryButton {
                theme: view.theme
                text: view.step < 3 ? "Continue" : "Install"
                previewHover: view.previewStates && view.step === 2
                onClicked: {
                    if (view.step < 3)
                        view.step += 1;
                    else
                        view.installRequested();
                }
            }
        }
    }
}
