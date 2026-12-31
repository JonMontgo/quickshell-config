// 10% low-battery warning callout that pops out right beneath the bar's
// battery widget for 5 seconds.

import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

Item {
    id: root

    property bool active: false
    property int percentage: 10
    property string remaining: ""
    property int duration: 5000
    property int triggerSeq: 0
    // Horizontal position (in local coordinates) of the battery widget center,
    // used to align the top pointer with the widget in the bar.
    property real caretX: width / 2

    signal dismissed()

    readonly property int topGap: 7
    implicitWidth: 290
    implicitHeight: card.implicitHeight + topGap + 8

    function restartAnimations() {
        enterAnim.restart();
        countdownAnim.restart();
    }

    onTriggerSeqChanged: {
        if (root.active)
            root.restartAnimations();
    }

    onActiveChanged: {
        if (root.active) {
            root.restartAnimations();
        } else {
            enterAnim.stop();
            countdownAnim.stop();
        }
    }

    ParallelAnimation {
        id: enterAnim
        NumberAnimation {
            target: popContainer
            property: "y"
            from: -10
            to: 0
            duration: 180
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popContainer
            property: "opacity"
            from: 0.0
            to: 1.0
            duration: 150
        }
    }

    NumberAnimation {
        id: countdownAnim
        target: countdownFill
        property: "progress"
        from: 1.0
        to: 0.0
        duration: root.duration
        easing.type: Easing.Linear
    }

    Item {
        id: popContainer
        width: parent.width
        height: parent.height

        // Subtle upward pointer connecting the callout to the bar's battery item
        Item {
            id: caretClip
            width: 18
            height: root.topGap + 1
            x: Math.max(Theme.radiusLarge + 4, Math.min(parent.width - Theme.radiusLarge - width - 4, root.caretX - width / 2))
            y: 0
            z: 2
            clip: true

            Rectangle {
                width: 12
                height: 12
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - height / 2 + 1
                rotation: 45
                color: Theme.surface
                border.width: 1
                border.color: Theme.border
                antialiasing: true
            }
        }

        Rectangle {
            id: card
            anchors.left: parent.left
            anchors.right: parent.right
            y: root.topGap
            implicitHeight: contentCol.implicitHeight + 24
            height: implicitHeight
            radius: Theme.radiusLarge
            color: Theme.surface
            border.width: 1
            border.color: Theme.border
            clip: true

            ColumnLayout {
                id: contentCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "󰂃"
                        color: Theme.orange
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeXL
                        Layout.alignment: Qt.AlignVCenter
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: "Low Battery"
                                color: Theme.orange
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSizeRow
                                font.bold: true
                                Layout.fillWidth: true
                            }

                            Text {
                                text: root.percentage + "%"
                                color: Theme.orange
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSizeLarge
                                font.bold: true
                            }
                        }

                        Text {
                            text: root.remaining !== ""
                                ? "Plug in charger · " + root.remaining + " left"
                                : "Plug in your charger"
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeSub
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 2
                    radius: 1
                    color: Theme.base2

                    Rectangle {
                        id: countdownFill
                        property real progress: 1.0
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.max(0, parent.width * progress)
                        radius: 1
                        color: Theme.orange
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.dismissed()
            }
        }
    }
}
