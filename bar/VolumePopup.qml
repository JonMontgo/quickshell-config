import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

Item {
    id: root
    property var sink: null
    property var source: null
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    function desc(node) {
        if (!node)
            return "No device";
        return node.description || node.name || "Unknown device";
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: 10

        Text {
            text: "Audio"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeLarge
            font.bold: true
            Layout.fillWidth: true
        }

        Text {
            text: "Output"
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            font.bold: true
            Layout.fillWidth: true
        }

        Text {
            text: root.desc(root.sink)
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            VolSlider {
                Layout.fillWidth: true
                value: root.sink && root.sink.audio ? root.sink.audio.volume : 0
                fillColor: Theme.accent2
                onMoved: function(v) {
                    if (root.sink && root.sink.audio)
                        root.sink.audio.volume = v;
                }
            }

            Text {
                text: Math.round((root.sink && root.sink.audio ? root.sink.audio.volume : 0) * 100) + "%"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignRight
            }

            Text {
                text: (root.sink && root.sink.audio && root.sink.audio.muted) ? "󰖁" : "󰕾"
                color: (root.sink && root.sink.audio && root.sink.audio.muted) ? Theme.red : Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSizeLarge
                Layout.preferredWidth: 22
                horizontalAlignment: Text.AlignHCenter

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.sink && root.sink.audio)
                            root.sink.audio.muted = !root.sink.audio.muted;
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        Text {
            text: "Input"
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            font.bold: true
            Layout.fillWidth: true
        }

        Text {
            text: root.desc(root.source)
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            VolSlider {
                Layout.fillWidth: true
                value: root.source && root.source.audio ? root.source.audio.volume : 0
                fillColor: Theme.accent2
                onMoved: function(v) {
                    if (root.source && root.source.audio)
                        root.source.audio.volume = v;
                }
            }

            Text {
                text: Math.round((root.source && root.source.audio ? root.source.audio.volume : 0) * 100) + "%"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignRight
            }

            Text {
                text: (root.source && root.source.audio && root.source.audio.muted) ? "󰍭" : "󰍬"
                color: (root.source && root.source.audio && root.source.audio.muted) ? Theme.red : Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSizeLarge
                Layout.preferredWidth: 22
                horizontalAlignment: Text.AlignHCenter

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.source && root.source.audio)
                            root.source.audio.muted = !root.source.audio.muted;
                    }
                }
            }
        }
    }
}
