// Hover panel for one tray icon: the app's name and status, then its menu.

import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme
import "TrayInfo.js" as TrayInfo

Item {
    id: root
    property var item: null
    // The menu is dropped while closed, so submenus start collapsed next time.
    property bool open: false
    signal done()

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 9

            Image {
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                source: root.item ? root.item.icon : ""
                sourceSize.width: 40
                sourceSize.height: 40
                visible: status === Image.Ready
                fillMode: Image.PreserveAspectFit
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: TrayInfo.title(root.item)
                    textFormat: Text.PlainText
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeLarge
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: TrayInfo.status(root.item)
                    textFormat: Text.PlainText
                    visible: !!text
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeSub
                    wrapMode: Text.WordWrap
                }
            }
        }

        Rectangle {
            visible: flick.visible
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        Flickable {
            id: flick
            visible: !!(root.item && root.item.hasMenu)
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 420)
            contentHeight: menuList.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            TrayMenuList {
                id: menuList
                width: flick.width
                menu: root.open && root.item && root.item.hasMenu ? root.item.menu : null
                onTriggered: root.done()
            }
        }
    }
}
