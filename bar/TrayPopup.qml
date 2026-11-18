import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

Item {
    id: root
    property var items: []
    signal pick(var item, int x, int y)

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    function titleFor(item) {
        var t = String(item.title || item.id || "Tray item");
        t = t.replace(/_status_icon_1$/, "").replace(/_/g, " ").trim();
        return t || "Tray item";
    }

    function subtitleFor(item) {
        var t = titleFor(item);
        var d = String(item.tooltipDescription || "").trim();
        if (d && d !== t && d !== String(item.title || "") && d !== String(item.id || ""))
            return d;
        return "";
    }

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
                            text: root.titleFor(modelData)
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.subtitleFor(modelData)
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
                    onClicked: {
                        var p = row.mapToItem(null, 0, 0);
                        root.pick(modelData, p.x, p.y);
                    }
                }
            }
        }
    }
}
