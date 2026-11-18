import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

Item {
    id: root
    property int current: 0
    property var onSet: null
    property bool dragging: false
    property real value: current / 100
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    onCurrentChanged: {
        if (!dragging)
            value = current / 100;
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: 10

        Text {
            text: "Brightness"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeLarge
            font.bold: true
            Layout.fillWidth: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            VolSlider {
                Layout.fillWidth: true
                value: root.value
                fillColor: Theme.yellow
                onMoved: function(v) {
                    root.dragging = true;
                    root.value = v;
                    if (root.onSet)
                        root.onSet(v * 100);
                }
                onReleased: function(v) {
                    root.dragging = false;
                }
            }

            Text {
                text: Math.round(root.value * 100) + "%"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                Layout.preferredWidth: 42
                horizontalAlignment: Text.AlignRight
            }
        }
    }
}
