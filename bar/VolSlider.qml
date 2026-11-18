import QtQuick
import "Theme.js" as Theme

Item {
    id: root
    property real value: 0
    property color fillColor: Theme.accent
    signal moved(real value)
    signal released(real value)
    implicitHeight: 18

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 6
        radius: 3
        color: Theme.border
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, Math.min(1, root.value)) * parent.width
        height: 6
        radius: 3
        color: root.fillColor
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(root.width - 12, root.value * root.width - 6))
        width: 12
        height: 12
        radius: 6
        color: Theme.text
    }

    MouseArea {
        anchors.fill: parent
        onPressed: function(mouse) {
            root.moved(Math.max(0, Math.min(1, mouse.x / width)));
        }
        onPositionChanged: function(mouse) {
            if (pressed)
                root.moved(Math.max(0, Math.min(1, mouse.x / width)));
        }
        onReleased: function(mouse) {
            root.released(root.value);
        }
    }
}
