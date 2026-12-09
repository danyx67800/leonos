// LeonOS shell — one privacy access row, shared by the privacy panel and
// Settings. Shows app, access kind, time and a revoke/restore switch.
// Data comes from services/leon-privacy through PrivacyClient (D-Bus).

import QtQuick

Item {
    id: row
    required property Theme theme
    property string app: ""
    property string kind: ""
    property string when: ""
    property bool allowed: true
    property bool previewFocus: false
    property bool showDivider: true

    signal revokeRequested()
    signal restoreRequested()

    height: theme.px(56)

    function kindLabel() {
        switch (kind) {
        case "camera": return "Camera";
        case "microphone": return "Microphone";
        case "location": return "Location";
        case "files": return "Files";
        }
        return kind;
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: row.theme.border
        visible: row.showDivider
    }

    Column {
        anchors.verticalCenter: parent.verticalCenter
        spacing: row.theme.px(2)

        Text {
            text: row.app
            color: row.allowed ? row.theme.textPrimary : row.theme.textSecondary
            font.family: row.theme.fontSans
            font.pixelSize: row.theme.textBody
            font.weight: Font.DemiBold
        }
        Text {
            text: row.allowed ? row.kindLabel() + " · " + row.when : "Access revoked"
            color: row.allowed ? row.theme.textSecondary : row.theme.warning
            font.family: row.theme.fontSans
            font.pixelSize: row.theme.textCaption
        }
    }

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: row.theme.px(10)

        Item {
            width: statusText.implicitWidth
            height: row.theme.px(20)

            Text {
                id: statusText
                anchors.centerIn: parent
                text: row.allowed ? "Allowed" : "Revoked"
                color: row.allowed ? row.theme.textSecondary : row.theme.warning
                font.family: row.theme.fontSans
                font.pixelSize: row.theme.textCaption
            }
        }

        LeonSwitch {
            theme: row.theme
            checked: row.allowed
            previewFocus: row.previewFocus
            onToggled: value => {
                if (value)
                    row.restoreRequested();
                else
                    row.revokeRequested();
            }
        }
    }
}
