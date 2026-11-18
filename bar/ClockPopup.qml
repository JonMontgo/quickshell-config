import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

Item {
    id: root
    property var now: new Date()

    readonly property int year: now.getFullYear()
    readonly property int month: now.getMonth()
    readonly property int today: now.getDate()
    readonly property var weekdays: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    readonly property var days: {
        var first = new Date(root.year, root.month, 1).getDay();
        var count = new Date(root.year, root.month + 1, 0).getDate();
        var out = [];
        for (var i = 0; i < first; ++i)
            out.push(0);
        for (var d = 1; d <= count; ++d)
            out.push(d);
        return out;
    }
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: 8

        Text {
            text: Qt.formatDateTime(root.now, "dddd, MMMM d yyyy")
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeLarge
            font.bold: true
            Layout.fillWidth: true
        }

        Text {
            text: Qt.formatDateTime(root.now, "hh:mm:ss AP")
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeXL
            Layout.fillWidth: true
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        Grid {
            id: grid
            Layout.fillWidth: true
            columns: 7
            spacing: 2

            readonly property real cellWidth: Math.max(0, (width - spacing * (columns - 1)) / columns)

            Repeater {
                model: root.weekdays
                delegate: Text {
                    required property var modelData
                    width: grid.cellWidth
                    height: 26
                    text: modelData
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeHint
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            Repeater {
                model: root.days
                delegate: Rectangle {
                    required property var modelData
                    width: grid.cellWidth
                    height: 28
                    radius: 4
                    color: modelData === root.today ? Theme.accent : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: modelData === 0 ? "" : modelData
                        color: modelData === root.today ? Theme.bg : Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                    }
                }
            }
        }
    }
}
