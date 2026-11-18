import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

Item {
    id: root
    property var vpn: ({})
    signal disconnect()

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            spacing: 7

            Text {
                text: "󰖂"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSizeLarge
            }

            Text {
                text: "VPN"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSizeLarge
                font.bold: true
                Layout.fillWidth: true
            }

            Text {
                text: root.vpn.connected ? "Connected" : "Disconnected"
                color: root.vpn.connected ? Theme.green : Theme.red
                font.family: Theme.font
                font.pixelSize: Theme.fontSizeSmall
            }
        }

        Text {
            text: root.vpn.active || "VPN connection"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Text {
            text: "Traffic is routed through the tunnel."
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        Rectangle {
            id: disconnectButton
            visible: !!root.vpn.connected
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: Theme.radiusSmall + 2
            color: mouseArea.containsMouse ? Theme.redAlpha : Theme.base
            border.width: 1
            border.color: mouseArea.containsMouse ? Theme.red : Theme.border

            Text {
                anchors.centerIn: parent
                text: "Disconnect"
                color: mouseArea.containsMouse ? Theme.red : Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
            }

            MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.disconnect()
            }
        }
    }
}
