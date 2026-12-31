// 5% critical-battery alert shown in the center of every screen for 5 seconds.

import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

Variants {
    id: root
    model: Quickshell.screens

    property bool active: false
    property int percentage: 5
    property string remaining: ""
    property int duration: 5000
    property int triggerSeq: 0

    signal dismissed()

    PanelWindow {
        id: osd
        required property var modelData
        screen: modelData

        visible: root.active
        implicitWidth: card.implicitWidth + 24
        implicitHeight: card.implicitHeight + 24
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-battery-alert"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        focusable: false

        function restartAnimations() {
            enterAnim.restart();
            countdownAnim.restart();
        }

        Connections {
            target: root

            function onTriggerSeqChanged() {
                if (root.active)
                    osd.restartAnimations();
            }

            function onActiveChanged() {
                if (root.active) {
                    osd.restartAnimations();
                } else {
                    enterAnim.stop();
                    countdownAnim.stop();
                }
            }
        }

        ParallelAnimation {
            id: enterAnim
            NumberAnimation {
                target: card
                property: "scale"
                from: 0.94
                to: 1.0
                duration: 160
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: card
                property: "opacity"
                from: 0.0
                to: 1.0
                duration: 140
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

        Rectangle {
            id: card
            anchors.centerIn: parent
            implicitWidth: 380
            implicitHeight: content.implicitHeight + 36
            width: implicitWidth
            height: implicitHeight
            radius: Theme.radiusLarge + 2
            color: Theme.surface
            border.width: 1
            border.color: Theme.border
            clip: true

            ColumnLayout {
                id: content
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 18
                spacing: 12

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 14

                    Text {
                        text: "󰂃"
                        color: Theme.red
                        font.family: Theme.font
                        font.pixelSize: 38
                        Layout.alignment: Qt.AlignVCenter
                    }

                    ColumnLayout {
                        spacing: 2

                        Text {
                            text: "Critical Battery"
                            color: Theme.red
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeTitle
                            font.bold: true
                        }

                        RowLayout {
                            spacing: 8

                            Text {
                                text: root.percentage + "%"
                                color: Theme.red
                                font.family: Theme.font
                                font.pixelSize: 28
                                font.bold: true
                            }

                            Text {
                                visible: root.remaining !== ""
                                text: "· " + root.remaining + " remaining"
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                                Layout.alignment: Qt.AlignVCenter
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: "Plug in your charger now"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeRow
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
                        color: Theme.red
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
