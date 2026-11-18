// Bottom-center OSD shown while Hyprland's "resize" submap is active.
//
// Replaces the old `hyprctl notify` popup in the top-right corner.

import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

PanelWindow {
    id: osd
    property bool active: false

    visible: active
    implicitWidth: card.width
    implicitHeight: card.height
    color: "transparent"
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-resize-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    focusable: false

    anchors {
        bottom: true
        left: true
    }
    margins {
        bottom: 84
        left: Math.round((osd.screen ? osd.screen.width : 0) / 2 - osd.width / 2)
    }

    component KeyCap: Rectangle {
        property string key: ""
        property string action: ""
        implicitWidth: Math.max(64, actionText.implicitWidth + 18)
        implicitHeight: 58
        radius: Theme.radiusSmall + 2
        color: Theme.base
        border.width: 1
        border.color: Theme.border

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 3
            text: key
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeTitle
            font.bold: true
        }

        Text {
            id: actionText
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 5
            text: action
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeHint
        }
    }

    component KeyHint: Rectangle {
        property string label: ""
        implicitWidth: hintText.implicitWidth + 12
        implicitHeight: hintText.implicitHeight + 6
        radius: Theme.radiusSmall
        color: Theme.base
        border.width: 1
        border.color: Theme.border

        Text {
            id: hintText
            anchors.centerIn: parent
            text: label
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeHint
        }
    }

    Rectangle {
        id: card
        width: content.implicitWidth + 28
        height: content.implicitHeight + 28
        radius: Theme.radiusLarge + 2
        color: Theme.withAlpha(Theme.nord0, "14")
        border.width: 3
        border.color: Theme.accent2

        scale: osd.active ? 1.0 : 0.96
        opacity: osd.active ? 1.0 : 0.0
        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 110 } }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 7

                Text {
                    text: "󰩨"
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeLarge
                }

                Text {
                    text: "Resize mode"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeLarge
                    font.bold: true
                    Layout.fillWidth: true
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6

                KeyCap { key: "h"; action: "narrower" }
                KeyCap { key: "j"; action: "taller" }
                KeyCap { key: "k"; action: "shorter" }
                KeyCap { key: "l"; action: "wider" }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Global gaps"
                color: Theme.accent
                font.family: Theme.font
                font.pixelSize: Theme.fontSizeSmall
                font.bold: true
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6

                KeyCap { key: "-"; action: "decrease" }
                KeyCap { key: "+"; action: "increase" }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 5

                KeyHint { label: "Esc" }

                Text {
                    text: "or"
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeHint
                }

                KeyHint { label: "Super R" }

                Text {
                    text: "to exit"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeHint
                }
            }
        }
    }
}
