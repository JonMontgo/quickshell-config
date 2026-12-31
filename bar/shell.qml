// Quickshell bar for Hyprland, replacing Waybar.
//
// Run with:
//   qs -p ~/.config/quickshell/bar/shell.qml -d

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

ShellRoot {
    id: root

    readonly property int contentHeight: 30
    readonly property string home: String(Quickshell.env("HOME"))
    property var sys: ({})
    property var hypr: ({ "active_workspace": -1, "monitors": ({}), "workspaces": [], "active": {} })
    property var weather: ({ "ok": false })
    property var vpn: ({ "connected": false, "active": "" })
    property var now: new Date()
    // When true the bar holds a Wayland idle inhibitor, so hypridle never
    // sees the session as idle and the screen stays unlocked.
    property bool keepAwake: false

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var battery: UPower.displayDevice
    readonly property var trayItems: SystemTray.items.values

    readonly property bool batteryReady: !!(root.battery && root.battery.ready && root.battery.isLaptopBattery)
    readonly property int batteryPct: {
        if (!root.batteryReady)
            return 0;
        var p = root.battery.percentage;
        if (p <= 0)
            return 0;
        return Math.round(p <= 1.5 ? p * 100 : p);
    }
    readonly property bool batteryCharging: root.batteryReady && (
        root.battery.state === UPowerDeviceState.Charging
        || root.battery.state === UPowerDeviceState.FullyCharged
    )
    readonly property bool batteryDischarging: root.batteryReady && (
        root.battery.state === UPowerDeviceState.Discharging
        || root.battery.state === UPowerDeviceState.Empty
        || root.battery.state === UPowerDeviceState.PendingDischarge
    )
    readonly property bool batteryLow: root.batteryDischarging && root.batteryPct > 0 && root.batteryPct < 20
    readonly property bool batteryCritical: root.batteryDischarging && (
        (root.batteryPct > 0 && root.batteryPct < 10)
        || root.battery.state === UPowerDeviceState.Empty
    )

    // Active low/critical battery alert state: "", "low" (10% bar pop-out), or "critical" (5% center OSD)
    property string batteryAlertLevel: ""
    property int batteryAlertPct: 0
    property int batteryAlertSeq: 0
    property bool batteryAlertTesting: false
    readonly property int batteryAlertDuration: 5000
    property bool batteryWarnedLow: false
    property bool batteryWarnedCritical: false

    readonly property var trayVisible: (root.trayItems || []).slice(0, 3)
    readonly property bool trayHasMore: (root.trayItems || []).length > 3

    // ---------------------------------------------------------------- data

    Process {
        id: sysProc
        command: ["python3", root.home + "/.config/quickshell/bar/scripts/bar-sys.py"]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    root.sys = JSON.parse(line);
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: hyprProc
        command: ["python3", root.home + "/.config/quickshell/bar/scripts/bar-hypr.py"]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    root.hypr = JSON.parse(line);
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: weatherProc
        command: ["python3", root.home + "/.config/quickshell/bar/scripts/bar-weather.py"]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    root.weather = JSON.parse(line);
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: vpnProc
        command: ["python3", root.home + "/.config/quickshell/bar/scripts/bar-vpn.py"]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    root.vpn = JSON.parse(line);
                } catch (e) {
                }
            }
        }
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    function hideOtherPopups(activeBar) {
        var list = barVariants.instances || [];
        for (var i = 0; i < list.length; ++i) {
            if (list[i] !== activeBar && list[i].popupOpen)
                list[i].hidePopup();
        }
    }

    function batteryRemainingText() {
        if (!root.batteryReady)
            return "";
        var seconds = root.battery.timeToEmpty;
        if (!seconds || seconds < 60)
            return "";
        var h = Math.floor(seconds / 3600);
        var m = Math.floor((seconds % 3600) / 60);
        if (h > 0)
            return h + "h " + m + "m";
        return m + "m";
    }

    function triggerBatteryAlert(level, pct, isTest) {
        root.hideOtherPopups(null);
        root.batteryAlertTesting = !!isTest;
        root.batteryAlertPct = pct;
        root.batteryAlertLevel = level;
        root.batteryAlertSeq += 1;
        batteryAlertTimer.restart();
    }

    function dismissBatteryAlert() {
        batteryAlertTimer.stop();
        root.batteryAlertLevel = "";
        root.batteryAlertTesting = false;
    }

    function checkBatteryAlerts() {
        if (!root.batteryReady)
            return;
        if (root.batteryCharging) {
            root.batteryWarnedLow = false;
            root.batteryWarnedCritical = false;
            if (!root.batteryAlertTesting && root.batteryAlertLevel !== "")
                root.dismissBatteryAlert();
            return;
        }
        if (root.batteryPct > 11)
            root.batteryWarnedLow = false;
        if (root.batteryPct > 6)
            root.batteryWarnedCritical = false;
        if (!root.batteryDischarging)
            return;
        if (root.batteryPct <= 0 && root.battery.state !== UPowerDeviceState.Empty)
            return;

        if (root.batteryPct <= 5 && !root.batteryWarnedCritical) {
            root.batteryWarnedCritical = true;
            root.batteryWarnedLow = true;
            root.triggerBatteryAlert("critical", root.batteryPct, false);
        } else if (root.batteryPct <= 10 && !root.batteryWarnedLow) {
            root.batteryWarnedLow = true;
            root.triggerBatteryAlert("low", root.batteryPct, false);
        }
    }

    onBatteryReadyChanged: root.checkBatteryAlerts()
    onBatteryPctChanged: root.checkBatteryAlerts()
    onBatteryDischargingChanged: root.checkBatteryAlerts()
    onBatteryChargingChanged: root.checkBatteryAlerts()
    Component.onCompleted: root.checkBatteryAlerts()

    Timer {
        id: batteryAlertTimer
        interval: root.batteryAlertDuration
        repeat: false
        onTriggered: root.dismissBatteryAlert()
    }

    IpcHandler {
        target: "bar"

        function popup(kind: string): void {
            var list = barVariants.instances || [];
            var monitors = root.hypr.monitors || ({});
            var targetBar = list.length > 0 ? list[0] : null;
            for (var i = 0; i < list.length; ++i) {
                var sname = list[i].screen ? list[i].screen.name : "";
                if (sname && monitors[sname] && monitors[sname].focused) {
                    targetBar = list[i];
                    break;
                }
            }
            if (targetBar)
                targetBar.showPopupAt(kind, targetBar.width / 2, "");
        }

        function trayMenu(index: int): void {
            var list = barVariants.instances || [];
            if (list.length > 0 && root.trayItems[index])
                list[0].showTrayItem(root.trayItems[index], null);
        }

        function hide(): void {
            var list = barVariants.instances || [];
            for (var i = 0; i < list.length; ++i)
                list[i].hidePopup();
            root.dismissBatteryAlert();
        }

        function state(): string {
            return JSON.stringify({
                sys: root.sys,
                hypr: root.hypr,
                weather: root.weather,
                vpn: root.vpn,
                keepAwake: root.keepAwake,
                battery: {
                    ready: root.batteryReady,
                    percent: root.batteryPct,
                    discharging: root.batteryDischarging,
                    charging: root.batteryCharging,
                    alert: root.batteryAlertLevel
                }
            });
        }

        function keepAwake(on: bool): void {
            root.keepAwake = on;
        }

        function toggleKeepAwake(): void {
            root.keepAwake = !root.keepAwake;
        }

        function testBatteryAlert(level: string): void {
            if (level === "low" || level === "10")
                root.triggerBatteryAlert("low", 10, true);
            else if (level === "critical" || level === "5")
                root.triggerBatteryAlert("critical", 5, true);
            else
                root.dismissBatteryAlert();
        }
    }

    ResizeOsd {
        active: (root.hypr.submap || "default") === "resize"
    }

    DictationOsd {}

    BatteryCriticalOsd {
        active: root.batteryAlertLevel === "critical"
        percentage: root.batteryAlertPct
        remaining: root.batteryAlertTesting ? "8m" : root.batteryRemainingText()
        duration: root.batteryAlertDuration
        triggerSeq: root.batteryAlertSeq
        onDismissed: root.dismissBatteryAlert()
    }

    Variants {
        id: barVariants
        model: Quickshell.screens

        PanelWindow {
            id: bar
            required property var modelData
            screen: modelData

            anchors {
                top: true
                left: true
                right: true
            }
            implicitHeight: 40
            color: "transparent"
            exclusiveZone: 30
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "quickshell-bar"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            focusable: false

            IdleInhibitor {
                enabled: root.keepAwake
                window: bar
            }

            readonly property int contentHeight: root.contentHeight
            readonly property string home: root.home
            readonly property var sys: root.sys
            readonly property var hypr: root.hypr
            readonly property var weather: root.weather
            readonly property var vpn: root.vpn
            readonly property var now: root.now

            readonly property string screenName: bar.screen ? bar.screen.name : ""
            readonly property var screenWorkspaces: {
                var all = bar.hypr.workspaces || [];
                if (!bar.screenName)
                    return all;
                return all.filter(function(w) {
                    return !w.monitor || w.monitor === bar.screenName;
                });
            }
            readonly property int screenActiveWorkspace: {
                var monitors = bar.hypr.monitors || ({});
                if (bar.screenName && monitors[bar.screenName] && monitors[bar.screenName].active_workspace > 0)
                    return monitors[bar.screenName].active_workspace;
                return bar.hypr.active_workspace;
            }

            property string popupKind: ""
            property string popupFocus: ""
            property var popupTrayItem: null
            property int popupX: 0
            property bool popupOpen: false
            property bool popupHovered: false

            readonly property var sink: root.sink
            readonly property var source: root.source
            readonly property var battery: root.battery
            readonly property var trayItems: root.trayItems

            readonly property var trayVisible: root.trayVisible
            readonly property bool trayHasMore: root.trayHasMore

            readonly property int popupWidth: {
                switch (popupKind) {
                case "system": return 470;
                case "clock": return 350;
                case "volume": return 350;
                case "tray": return 340;
                case "trayitem": return 300;
                case "brightness": return 330;
                case "battery": return 340;
                case "network": return 350;
                case "weather": return 360;
                case "vpn": return 350;
                default: return 0;
                }
            }
            // Popup height follows the loaded content; every popup reports its own
            // implicitHeight, so there is no dead space below the last row.
            readonly property int popupPad: Theme.padding + 4
            readonly property int popupHeight: popupLoader.item
                ? Math.ceil(popupLoader.item.implicitHeight) + bar.popupPad * 2
                : 0

            function popupLeft() {
                return Math.max(8, Math.min(bar.width - bar.popupWidth - 8, bar.popupX - bar.popupWidth / 2));
            }

            Timer {
                id: popupHideTimer
                interval: 350
                repeat: false
                onTriggered: {
                    if (!bar.popupHovered)
                        bar.popupOpen = false;
                }
            }

            // ------------------------------------------------------------- helpers

            function moduleCenterX(item) {
                var p = item.mapToItem(contentRoot, 0, 0);
                return p.x + item.width / 2;
            }

            function showPopup(kind, item, focus) {
                bar.showPopupAt(kind, item ? bar.moduleCenterX(item) : bar.width / 2, focus);
            }

            function showPopupAt(kind, x, focus) {
                root.hideOtherPopups(bar);
                // Switch content in place. Tearing the popup down first made the
                // pointer lose it when moving between neighbouring bar icons.
                bar.popupKind = kind;
                bar.popupFocus = focus || "";
                bar.popupX = x;
                bar.popupOpen = true;
                popupHideTimer.stop();
            }

            function schedulePopupHide() {
                popupHideTimer.restart();
            }

            function cancelPopupHide() {
                popupHideTimer.stop();
            }

            function hidePopup() {
                bar.popupOpen = false;
                bar.popupHovered = false;
                popupHideTimer.stop();
            }

            function showTrayItem(trayItem, item) {
                bar.popupTrayItem = trayItem;
                bar.showPopup("trayitem", item, "");
            }

            function toggleTray(item) {
                if (bar.popupOpen && bar.popupKind === "tray")
                    bar.hidePopup();
                else
                    bar.showPopup("tray", item, "");
            }

            function disconnectVpn() {
                // Optimistic: the item disappears immediately; the feed corrects us if
                // the disconnect fails.
                root.vpn = { "connected": false, "active": "" };
                bar.hidePopup();
                Quickshell.execDetached([
                    "bash",
                    bar.home + "/.config/quickshell/launcher/scripts/vpn.sh",
                    "disconnect"
                ]);
            }

    function focusWorkspace(id) {
        var lua = "hl.dsp.focus({ workspace = " + id + " })";
        Quickshell.execDetached(["sh", "-c", "hyprctl dispatch '" + lua + "' 2>/dev/null || hyprctl dispatch workspace " + id + " 2>/dev/null"]);
    }

    function focusWorkspaceRelative(dir) {
        var lua = 'hl.dsp.focus({ workspace = "' + dir + '" })';
        Quickshell.execDetached(["sh", "-c", "hyprctl dispatch '" + lua + "' 2>/dev/null || hyprctl dispatch workspace " + dir + " 2>/dev/null"]);
    }

    function setBrightness(percent) {
        Quickshell.execDetached(["brightnessctl", "set", Math.round(percent) + "%"]);
    }

    function adjustVolume(delta) {
        if (!bar.sink || !bar.sink.audio)
            return;
        bar.sink.audio.volume = Math.max(0, Math.min(1, bar.sink.audio.volume + delta));
    }

    function toggleMute() {
        if (bar.sink && bar.sink.audio)
            bar.sink.audio.muted = !bar.sink.audio.muted;
    }

    function volumeIcon() {
        if (!bar.sink || !bar.sink.audio || bar.sink.audio.muted)
            return "󰖁";
        var v = bar.sink.audio.volume;
        if (v <= 0.01)
            return "󰕿";
        if (v < 0.33)
            return "󰖀";
        return "󰕾";
    }

    function volumeText() {
        if (!bar.sink || !bar.sink.audio)
            return "--%";
        return Math.round(bar.sink.audio.volume * 100) + "%";
    }

    function netIcon() {
        var net = bar.sys.net || {};
        if (net.type === "ethernet")
            return "󰈀";
        if (net.type !== "wifi")
            return "󰤮";
        var s = net.signal || 0;
        if (s >= 75) return "󰤨";
        if (s >= 50) return "󰤥";
        if (s >= 25) return "󰤢";
        if (s > 0) return "󰤟";
        return "󰤯";
    }

    function netText() {
        var net = bar.sys.net || {};
        if (net.type === "wifi")
            return (net.name || "Wi-Fi") + " (" + (net.signal || 0) + "%)";
        if (net.type === "ethernet")
            return net.name || "Ethernet";
        return "Disconnected";
    }

    function cpuText() {
        return (bar.sys.cpu ? Math.round(bar.sys.cpu.usage) : 0) + "%";
    }

    function memText() {
        return (bar.sys.mem ? Math.round(bar.sys.mem.percent) : 0) + "%";
    }

    function tempText() {
        if (!bar.sys.temps || bar.sys.temps.length === 0)
            return "--°F";
        return Math.round(bar.sys.temps[0].c * 9 / 5 + 32) + "°F";
    }

    function backlightText() {
        if (!bar.sys.backlight)
            return "";
        return bar.sys.backlight.percent + "%";
    }

    function batteryPercent() {
        return root.batteryPct;
    }

    function batteryIcon() {
        var pct = bar.batteryPercent();
        if (root.batteryCharging)
            return "󰂄";
        if (root.batteryCritical || root.batteryAlertLevel === "critical")
            return "󰂃";
        if (pct >= 95) return "󰁹";
        if (pct >= 75) return "󰂁";
        if (pct >= 50) return "󰁾";
        if (pct >= 25) return "󰁻";
        return "󰁺";
    }

    function activeIcon() {
        if (bar.hypr.active && bar.hypr.active.class)
            return Quickshell.iconPath(bar.hypr.active.class, true);
        return "";
    }

    function popupComponent() {
        switch (bar.popupKind) {
        case "system": return systemPopupComp;
        case "clock": return clockPopupComp;
        case "volume": return volumePopupComp;
        case "tray": return trayPopupComp;
        case "trayitem": return trayMenuPopupComp;
        case "brightness": return brightnessPopupComp;
        case "battery": return batteryPopupComp;
        case "network": return networkPopupComp;
        case "weather": return weatherPopupComp;
        case "vpn": return vpnPopupComp;
        default: return null;
        }
    }

    // ------------------------------------------------------------- popups

    Component {
        id: systemPopupComp
        SystemPopup {
            sys: bar.sys
            focusSection: bar.popupFocus
        }
    }

    Component {
        id: clockPopupComp
        ClockPopup {
            now: bar.now
        }
    }

    Component {
        id: volumePopupComp
        VolumePopup {
            sink: bar.sink
            source: bar.source
        }
    }

    Component {
        id: trayPopupComp
        TrayPopup {
            items: bar.trayItems
            onPick: function(item) {
                if (item.hasMenu) {
                    bar.popupTrayItem = item;
                    bar.popupKind = "trayitem";
                } else {
                    item.activate();
                    bar.hidePopup();
                }
            }
        }
    }

    Component {
        id: trayMenuPopupComp
        TrayMenuPopup {
            item: bar.popupTrayItem
            open: bar.popupOpen
            onDone: bar.hidePopup()
        }
    }

    Component {
        id: brightnessPopupComp
        BrightnessPopup {
            current: bar.sys.backlight ? bar.sys.backlight.percent : 0
            onSet: function(percent) { bar.setBrightness(percent); }
        }
    }

    Component {
        id: batteryPopupComp
        BatteryPopup {
            battery: bar.battery
        }
    }

    Component {
        id: networkPopupComp
        NetworkPopup {
            net: bar.sys.net || ({})
        }
    }

    Component {
        id: weatherPopupComp
        WeatherPopup {
            weather: bar.weather
        }
    }

    Component {
        id: vpnPopupComp
        VpnPopup {
            vpn: bar.vpn
            onDisconnect: bar.disconnectVpn()
        }
    }

    PopupWindow {
        id: popup
        anchor.window: bar
        anchor.rect.x: Math.max(8, Math.min(bar.width - width - 8, bar.popupX - width / 2))
        anchor.rect.y: bar.contentHeight
        implicitWidth: bar.popupWidth
        implicitHeight: bar.popupHeight
        visible: bar.popupOpen
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusLarge
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            HoverHandler {
                onHoveredChanged: {
                    bar.popupHovered = hovered;
                    if (hovered)
                        bar.cancelPopupHide();
                    else
                        bar.schedulePopupHide();
                }
            }

            Loader {
                id: popupLoader
                anchors.fill: parent
                anchors.margins: bar.popupPad
                sourceComponent: bar.popupComponent()
            }
        }

        onVisibleChanged: {
            if (!visible) {
                bar.popupHovered = false;
                if (bar.popupOpen)
                    bar.popupOpen = false;
            }
        }
    }

    readonly property real batteryAnchorX: batteryItem.visible
        ? (right.x + batteryItem.x + batteryItem.width / 2)
        : (bar.width - 140)
    readonly property real batteryWarningLeft: Math.max(
        8,
        Math.min(bar.width - batteryWarningContent.implicitWidth - 8, bar.batteryAnchorX - batteryWarningContent.implicitWidth / 2)
    )

    PopupWindow {
        id: batteryWarningPopup
        anchor.window: bar
        anchor.rect.x: Math.round(bar.batteryWarningLeft)
        anchor.rect.y: bar.contentHeight
        implicitWidth: batteryWarningContent.implicitWidth
        implicitHeight: batteryWarningContent.implicitHeight
        visible: root.batteryAlertLevel === "low"
        color: "transparent"

        BatteryBarWarning {
            id: batteryWarningContent
            anchors.fill: parent
            active: root.batteryAlertLevel === "low"
            percentage: root.batteryAlertPct
            remaining: root.batteryAlertTesting ? "18m" : root.batteryRemainingText()
            duration: root.batteryAlertDuration
            triggerSeq: root.batteryAlertSeq
            caretX: bar.batteryAnchorX - bar.batteryWarningLeft
            onDismissed: root.dismissBatteryAlert()
        }
    }

    // ---------------------------------------------------------------- UI

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: bar.contentHeight
        color: Theme.bgAlpha
    }

    Rectangle {
        anchors.top: parent.top
        anchors.topMargin: bar.contentHeight
        anchors.left: parent.left
        anchors.right: parent.right
        height: 10
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#aa000000" }
            GradientStop { position: 1.0; color: "#00000000" }
        }
    }

    Item {
        id: contentRoot
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: bar.contentHeight

        Row {
            id: left
            anchors.left: parent.left
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Item {
                id: workspaces
                width: wsRow.width
                height: bar.contentHeight

                Row {
                    id: wsRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Repeater {
                        model: bar.screenWorkspaces

                        delegate: Item {
                            required property var modelData
                            readonly property bool active: modelData.id === bar.screenActiveWorkspace
                            // A window on this workspace asked for attention
                            // (e.g. a browser opening a clicked link).
                            readonly property bool urgent: !!modelData.urgent && !active
                            width: Math.max(24, wsText.implicitWidth + 14)
                            height: bar.contentHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.topMargin: 3
                                anchors.bottomMargin: 3
                                radius: 4
                                color: active ? Theme.base2 : (urgent ? Theme.redAlpha : (wsHover.hovered ? Theme.base : "transparent"))

                                Text {
                                    id: wsText
                                    anchors.centerIn: parent
                                    text: modelData.name
                                    color: active ? Theme.text : (urgent ? Theme.textBright : Theme.muted)
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize
                                }
                            }

                            HoverHandler { id: wsHover }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: bar.focusWorkspace(modelData.id)
                            }
                        }
                    }
                }

                WheelHandler {
                    onWheel: function(event) {
                        if (event.angleDelta.y > 0)
                            bar.focusWorkspaceRelative("e+1");
                        else if (event.angleDelta.y < 0)
                            bar.focusWorkspaceRelative("e-1");
                    }
                }
            }

            Item {
                id: networkItem
                width: netRow.implicitWidth + 16
                height: bar.contentHeight

                RowLayout {
                    id: netRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        text: bar.netIcon()
                        color: (bar.sys.net && bar.sys.net.type !== "none") ? Theme.text : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeLarge
                    }

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        text: bar.netText()
                        color: (bar.sys.net && bar.sys.net.type !== "none") ? Theme.text : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                    }
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            bar.showPopup("network", networkItem, "");
                        else
                            bar.schedulePopupHide();
                    }
                }
            }

            Item {
                id: vpnItem
                visible: !!(bar.vpn && bar.vpn.connected)
                width: visible ? vpnRow.implicitWidth + 16 : 0
                height: bar.contentHeight

                RowLayout {
                    id: vpnRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        text: "󰖂"
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeLarge
                    }

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        text: "VPN On"
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                    }
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            bar.showPopup("vpn", vpnItem, "");
                        else
                            bar.schedulePopupHide();
                    }
                }
            }

            Item {
                id: awakeItem
                width: awakeLabel.implicitWidth + 16
                height: bar.contentHeight

                Text {
                    id: awakeLabel
                    anchors.centerIn: parent
                    // md-eye / md-eye_off
                    text: root.keepAwake ? "󰈈" : "󰈉"
                    color: root.keepAwake ? Theme.text : Theme.muted
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeLarge
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.keepAwake = !root.keepAwake
                }
            }

            Item {
                id: volumeItem
                width: volumeRow.implicitWidth + 16
                height: bar.contentHeight

                RowLayout {
                    id: volumeRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        text: bar.volumeIcon()
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeLarge
                    }

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        text: bar.volumeText()
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                    }
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            bar.showPopup("volume", volumeItem, "");
                        else
                            bar.schedulePopupHide();
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: bar.toggleMute()
                    onWheel: function(wheel) {
                        bar.adjustVolume(wheel.angleDelta.y > 0 ? 0.02 : -0.02);
                    }
                }
            }

            Item {
                id: weatherItem
                visible: !!(bar.weather && bar.weather.ok)
                width: visible ? weatherRow.implicitWidth + 16 : 0
                height: bar.contentHeight

                RowLayout {
                    id: weatherRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        text: bar.weather.ok ? bar.weather.current.icon : ""
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeLarge
                    }

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        text: bar.weather.ok ? bar.weather.current.temp + "°" : ""
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                    }
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            bar.showPopup("weather", weatherItem, "");
                        else
                            bar.schedulePopupHide();
                    }
                }
            }
        }

        Row {
            id: right
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Item {
                id: systemItem
                width: systemLabel.implicitWidth + 16
                height: bar.contentHeight

                Text {
                    id: systemLabel
                    anchors.centerIn: parent
                    text: bar.cpuText() + " 󰻠   " + bar.memText() + " 󰍛   " + bar.tempText()
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            bar.showPopup("system", systemItem, "");
                        else
                            bar.schedulePopupHide();
                    }
                }
            }

            Item {
                id: backlightItem
                visible: !!bar.sys.backlight
                width: backlightLabel.implicitWidth + 16
                height: bar.contentHeight

                Text {
                    id: backlightLabel
                    anchors.centerIn: parent
                    text: bar.backlightText() + " 󰃠"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            bar.showPopup("brightness", backlightItem, "");
                        else
                            bar.schedulePopupHide();
                    }
                }
            }

            Item {
                id: batteryItem
                readonly property bool isRed: root.batteryCritical || root.batteryAlertLevel === "critical"
                readonly property bool isOrange: !isRed && (root.batteryLow || root.batteryAlertLevel === "low")
                visible: bar.batteryPercent() > 0 || root.batteryAlertLevel !== ""
                width: batteryLabel.implicitWidth + 16
                height: bar.contentHeight

                Text {
                    id: batteryLabel
                    anchors.centerIn: parent
                    text: bar.batteryPercent() + "% " + bar.batteryIcon()
                    color: batteryItem.isRed
                        ? Theme.red
                        : (batteryItem.isOrange ? Theme.orange : Theme.text)
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                    font.bold: batteryItem.isRed
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (root.batteryAlertLevel === "low")
                            return;
                        if (hovered)
                            bar.showPopup("battery", batteryItem, "");
                        else
                            bar.schedulePopupHide();
                    }
                }
            }

            Item {
                id: clockItem
                width: clockLabel.implicitWidth + 16
                height: bar.contentHeight

                Text {
                    id: clockLabel
                    anchors.centerIn: parent
                    text: Qt.formatDateTime(bar.now, "hh:mm AP")
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            bar.showPopup("clock", clockItem, "");
                        else
                            bar.schedulePopupHide();
                    }
                }
            }

            Row {
                id: trayRow
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter

                Repeater {
                    model: bar.trayVisible

                    delegate: Item {
                        id: trayIcon
                        required property var modelData
                        width: 20
                        height: bar.contentHeight

                        Image {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            source: modelData.icon || ""
                            sourceSize.width: 16
                            sourceSize.height: 16
                            visible: !!source
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !modelData.icon
                            text: "󰀻"
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton || modelData.onlyMenu) {
                                    bar.showTrayItem(modelData, trayIcon);
                                } else {
                                    modelData.activate();
                                    bar.hidePopup();
                                }
                            }
                        }

                        HoverHandler {
                            onHoveredChanged: {
                                if (hovered)
                                    bar.showTrayItem(trayIcon.modelData, trayIcon);
                                else
                                    bar.schedulePopupHide();
                            }
                        }
                    }
                }

                Item {
                    id: trayArrow
                    visible: bar.trayHasMore
                    width: 20
                    height: bar.contentHeight

                    Text {
                        anchors.centerIn: parent
                        text: "󰅀"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: bar.toggleTray(trayArrow)
                    }
                }
            }
        }

        Item {
            id: center
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(1100, parent.width - left.width - right.width - 40)
            height: bar.contentHeight
            clip: true

            RowLayout {
                id: centerContent
                anchors.centerIn: parent
                width: Math.min(parent.width, implicitWidth)
                spacing: 6

                Image {
                    id: centerIcon
                    Layout.preferredWidth: visible ? 16 : 0
                    Layout.preferredHeight: visible ? 16 : 0
                    Layout.alignment: Qt.AlignVCenter
                    source: bar.activeIcon()
                    visible: !!source
                    fillMode: Image.PreserveAspectFit
                }

                Text {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    text: bar.hypr.active && bar.hypr.active.title ? bar.hypr.active.title : (bar.hypr.active && bar.hypr.active.class ? bar.hypr.active.class : "")
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                    elide: Text.ElideRight
                }
            }
        }
    }
        }
    }
}
