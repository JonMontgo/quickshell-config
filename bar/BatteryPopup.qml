import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "Theme.js" as Theme

Item {
    id: root
    property var battery: null

    readonly property bool ready: battery && battery.ready
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    function stateText() {
        if (!root.ready)
            return "Unknown";
        switch (root.battery.state) {
        case UPowerDeviceState.Charging: return "Charging";
        case UPowerDeviceState.Discharging: return "Discharging";
        case UPowerDeviceState.FullyCharged: return "Fully charged";
        case UPowerDeviceState.Empty: return "Empty";
        case UPowerDeviceState.PendingCharge: return "Pending charge";
        case UPowerDeviceState.PendingDischarge: return "Pending discharge";
        default: return "Unknown";
        }
    }

    function pct(v) {
        if (!v || v <= 0)
            return 0;
        return Math.round(v <= 1.5 ? v * 100 : v);
    }

    function timeText(seconds) {
        if (!seconds || seconds < 60)
            return "";
        var h = Math.floor(seconds / 3600);
        var m = Math.floor((seconds % 3600) / 60);
        if (h > 0)
            return h + "h " + m + "m";
        return m + "m";
    }

    function accentColor() {
        if (!root.ready)
            return Theme.accent;
        if (root.battery.state === UPowerDeviceState.Charging || root.battery.state === UPowerDeviceState.FullyCharged)
            return Theme.green;
        var p = root.pct(root.battery.percentage);
        if (p < 10)
            return Theme.red;
        if (p < 20)
            return Theme.orange;
        return Theme.accent;
    }

    function remainingText() {
        if (!root.ready)
            return "";
        if (root.battery.state === UPowerDeviceState.Charging)
            return root.timeText(root.battery.timeToFull);
        return root.timeText(root.battery.timeToEmpty);
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: 8

        Text {
            text: "Battery"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeLarge
            font.bold: true
            Layout.fillWidth: true
        }

        Text {
            text: root.ready ? root.pct(root.battery.percentage) + "%" : "--"
            color: root.accentColor()
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeXL
            Layout.fillWidth: true
        }

        Text {
            text: root.stateText()
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            Layout.fillWidth: true
        }

        Text {
            visible: root.remainingText() !== ""
            text: "Remaining  " + root.remainingText()
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
            Layout.fillWidth: true
        }

        Text {
            visible: root.ready && root.battery.healthSupported
            text: "Health  " + root.pct(root.battery.healthPercentage) + "%"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
            Layout.fillWidth: true
        }

        Text {
            visible: root.ready && !!root.battery.model
            text: root.battery.model
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        Text {
            text: "Power profile"
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            font.bold: true
            Layout.fillWidth: true
        }

        Column {
            Layout.fillWidth: true
            spacing: 3

            Repeater {
                model: [
                    { label: "Performance", icon: "󰓅", profile: PowerProfile.Performance, enabled: PowerProfiles.hasPerformanceProfile },
                    { label: "Balanced", icon: "󰗑", profile: PowerProfile.Balanced, enabled: true },
                    { label: "Power Saver", icon: "󰾆", profile: PowerProfile.PowerSaver, enabled: true }
                ]

                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 30
                    radius: Theme.radiusSmall
                    color: PowerProfiles.profile === modelData.profile ? Theme.base2 : "transparent"
                    opacity: modelData.enabled ? 1 : 0.35

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Text {
                            text: modelData.icon
                            color: PowerProfiles.profile === modelData.profile ? Theme.accent : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                        }

                        Text {
                            text: modelData.label
                            color: PowerProfiles.profile === modelData.profile ? Theme.text : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: modelData.enabled
                        onClicked: PowerProfiles.profile = modelData.profile
                    }
                }
            }
        }
    }
}
