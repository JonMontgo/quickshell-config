// One level of a tray app's menu. Submenus expand in place, each loading
// another copy of this list.

import Quickshell
import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

Column {
    id: list
    property var menu: null
    signal triggered()

    QsMenuOpener {
        id: opener
        menu: list.menu
    }

    Repeater {
        model: opener.children

        delegate: Column {
            id: entry
            required property var modelData
            property bool expanded: false
            readonly property bool usable: modelData.enabled && !modelData.isSeparator
            readonly property bool checkable: modelData.buttonType !== QsMenuButtonType.None
            width: list.width

            Item {
                visible: entry.modelData.isSeparator
                width: parent.width
                height: 9

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 1
                    color: Theme.border
                }
            }

            Rectangle {
                visible: !entry.modelData.isSeparator
                width: parent.width
                height: 28
                radius: Theme.radiusSmall
                color: entry.usable && mouse.containsMouse ? Theme.hover : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 7

                    Text {
                        visible: entry.checkable
                        text: entry.modelData.checkState === Qt.Unchecked ? "󰄱" : "󰄲"
                        color: entry.modelData.checkState === Qt.Unchecked ? Theme.muted : Theme.accent
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeRow
                    }

                    Text {
                        Layout.fillWidth: true
                        text: entry.modelData.text
                        textFormat: Text.PlainText
                        color: entry.usable ? Theme.text : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: entry.modelData.hasChildren
                        text: entry.expanded ? "󰅀" : "󰅂"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                    }
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    enabled: entry.usable
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (entry.modelData.hasChildren) {
                            entry.expanded = !entry.expanded;
                        } else {
                            entry.modelData.triggered();
                            list.triggered();
                        }
                    }
                }
            }

            Loader {
                id: submenu
                x: 14
                width: parent.width - x
                active: entry.expanded
                visible: active
                source: "TrayMenuList.qml"
                onLoaded: item.menu = entry.modelData

                Connections {
                    target: submenu.item
                    function onTriggered() {
                        list.triggered();
                    }
                }
            }
        }
    }
}
