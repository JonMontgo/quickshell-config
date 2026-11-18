import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

Item {
    id: root
    property var net: ({})

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: 8

        Text {
            text: "Network"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeLarge
            font.bold: true
            Layout.fillWidth: true
        }

        Text {
            text: root.net.type === "wifi"
                  ? "Wi-Fi"
                  : (root.net.type === "ethernet" ? "Ethernet" : "Disconnected")
            color: root.net.type === "none" ? Theme.red : Theme.accent
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            Layout.fillWidth: true
        }

        Text {
            text: root.net.name || "—"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Text {
            visible: root.net.type === "wifi"
            text: "Signal  " + (root.net.signal || 0) + "%"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
            Layout.fillWidth: true
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        Text {
            text: "LAN Config"
            font.family: Theme.font
            color: (root.net.ip || root.net.gateway) ? Theme.accent : Theme.red
            font.pixelSize: Theme.fontSize
            Layout.fillWidth: true
        }

        Text {
            text: "IP " + (root.net.ip || "—")
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
            Layout.fillWidth: true
        }

        Text {
            text: "Gateway " + (root.net.gateway || "—")
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
            Layout.fillWidth: true
        }
    }
}
