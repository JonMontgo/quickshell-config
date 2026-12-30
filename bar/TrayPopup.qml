import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme
import "TrayInfo.js" as TrayInfo

Item {
    id: root
    property var items: []
    signal pick(var item)

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: 8

        Text {
            text: "App services (" + root.items.length + ")"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeLarge
            font.bold: true
            Layout.fillWidth: true
        }

        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 320)
            clip: true
            spacing: 2
            model: root.items

            delegate: Rectangle {
                id: row
                required property var modelData
                width: ListView.view.width
                height: 38
                radius: Theme.radiusSmall
                color: rowHover.hovered ? Theme.base : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 8

                    Image {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        Layout.alignment: Qt.AlignVCenter
                        source: modelData.icon || ""
                        sourceSize.width: 18
                        sourceSize.height: 18
                        visible: !!source
                        fillMode: Image.PreserveAspectFit
                    }

                    Text {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        Layout.alignment: Qt.AlignVCenter
                        visible: !modelData.icon
                        text: "󰀻"
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: TrayInfo.title(modelData)
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: TrayInfo.status(modelData)
                            visible: !!text
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeHint
                            elide: Text.ElideRight
                        }
                    }
                }

                HoverHandler { id: rowHover }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.pick(modelData)
                }
            }
        }
    }
}
