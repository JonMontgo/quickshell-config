// Top-center pill with live voice bars, shown while Handy is recording.
//
// Handy only holds a microphone stream open while it records, so the stream
// appearing in PipeWire is the start signal and it vanishing is the stop.

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import "Theme.js" as Theme

PanelWindow {
    id: osd

    readonly property int barCount: 24
    readonly property int shadowSize: 18
    // Room around the pill for the glow and shadow to fade out in.
    readonly property int glowPad: 80
    readonly property int topGap: 48
    property var levels: []

    // Overall loudness (0-1), which drives the glow. Normal speech averages
    // around 0.3 across the bars, so it is scaled up to use the full range.
    property real voice: {
        var sum = 0;
        for (var i = 0; i < osd.levels.length; ++i)
            sum += osd.levels[i];
        return Math.min(1, 2.2 * sum / osd.barCount);
    }
    Behavior on voice { NumberAnimation { duration: 120 } }

    // Handy names its stream "cpal-pulseaudio-<pid>". Other apps built on the
    // same audio library do too, so the pid is checked against the process name.
    readonly property string streamPid: {
        var nodes = Pipewire.nodes.values;
        for (var i = 0; i < nodes.length; ++i) {
            var match = nodes[i].isStream && /^cpal-pulseaudio-(\d+)$/.exec(nodes[i].name);
            if (match && !nodes[i].isSink)
                return match[1];
        }
        return "";
    }
    readonly property bool active: osd.streamPid !== "" && processName.text().trim() === "handy"

    onActiveChanged: osd.levels = []

    visible: active || pill.opacity > 0
    implicitWidth: pill.width + glowPad * 2
    implicitHeight: topGap + pill.height + glowPad
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-dictation-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    focusable: false
    mask: Region {}

    anchors.top: true

    FileView {
        id: processName
        path: osd.streamPid !== "" ? "/proc/" + osd.streamPid + "/comm" : ""
        blockLoading: true
        printErrors: false
    }

    Process {
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/bar/scripts/bar-dictation.py", String(osd.barCount)]
        running: osd.active
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    if (osd.active)
                        osd.levels = JSON.parse(line);
                } catch (e) {
                }
            }
        }
    }

    Item {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        y: osd.topGap
        width: bars.width + 60
        height: 68

        scale: osd.active ? 1.0 : 0.9
        opacity: osd.active ? 1.0 : 0.0
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 140 } }

        // Soft shadow below the pill only. Built from stacked slivers that each
        // reach 1px further below the bottom edge and taper off at the sides,
        // so nothing darkens the see-through fill.
        Repeater {
            model: osd.shadowSize

            Shape {
                id: sliver
                required property int index
                readonly property real drop: index + 1
                readonly property real r: pill.height / 2
                function shade(step) {
                    return step < osd.shadowSize ? 0.4 * Math.pow(1 - (step + 0.5) / osd.shadowSize, 2) : 0;
                }
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: -1
                    fillColor: Qt.rgba(0, 0, 0, 1 - (1 - sliver.shade(sliver.index)) / (1 - sliver.shade(sliver.index + 1)))
                    startX: 0
                    startY: sliver.r

                    PathArc { x: sliver.r; y: pill.height; radiusX: sliver.r; radiusY: sliver.r; direction: PathArc.Counterclockwise }
                    PathLine { x: pill.width - sliver.r; y: pill.height }
                    PathArc { x: pill.width; y: sliver.r; radiusX: sliver.r; radiusY: sliver.r; direction: PathArc.Counterclockwise }
                    PathArc { x: pill.width - sliver.r; y: pill.height + sliver.drop; radiusX: sliver.r; radiusY: sliver.r + sliver.drop }
                    PathLine { x: sliver.r; y: pill.height + sliver.drop }
                    PathArc { x: 0; y: sliver.r; radiusX: sliver.r; radiusY: sliver.r + sliver.drop }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Theme.withAlpha(Theme.nord0, "cc")
        }

        PillGlow {
            spread: 64
            blur: 0.4 + 0.6 * osd.voice
            maxGrow: 22
            grow: maxGrow * osd.voice
            brightness: 0.1 + 0.15 * osd.voice
            opacity: 0.2 + 0.7 * osd.voice
        }
        PillGlow {
            spread: 8
            brightness: 0.15 * osd.voice
            opacity: 0.35 + 0.65 * osd.voice
        }

        Row {
            id: bars
            anchors.centerIn: parent
            height: 48
            spacing: 5

            Repeater {
                model: osd.barCount

                Rectangle {
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    width: 5
                    height: 5 + (bars.height - 5) * (osd.levels[index] || 0)
                    radius: width / 2
                    color: Theme.textBright
                    Behavior on height { NumberAnimation { duration: 50 } }
                }
            }
        }
    }
}
