import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

Item {
    id: root
    property var sys: ({})
    property string focusSection: "cpu"

    readonly property var cpu: root.sys && root.sys.cpu ? root.sys.cpu : ({})
    readonly property var mem: root.sys && root.sys.mem ? root.sys.mem : ({})
    readonly property var temps: root.sys && root.sys.temps ? root.sys.temps : []
    readonly property var disk: root.sys && root.sys.disk ? root.sys.disk : ({})
    implicitHeight: Math.min(flick.contentHeight, 560)

    function fmtBytes(n) {
        if (!n || n <= 0)
            return "0 B";
        var units = ["B", "KiB", "MiB", "GiB", "TiB"];
        var i = 0;
        var v = n;
        while (v >= 1024 && i < units.length - 1) {
            v /= 1024;
            ++i;
        }
        return (i === 0 ? v.toFixed(0) : v.toFixed(1)) + " " + units[i];
    }

    function pct(v) {
        return Math.round(v || 0) + "%";
    }

    function tempF(c) {
        return Math.round((c || 0) * 9 / 5 + 32) + "°F";
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: parent.width
            spacing: 10

            Text {
                text: "System"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSizeLarge
                font.bold: true
                width: parent.width
            }

            // ------------------------------------------------------ CPU
            Rectangle {
                width: parent.width
                height: cpuInner.implicitHeight + 20
                radius: Theme.radius
                color: root.focusSection === "cpu" ? Theme.base : "transparent"
                border.width: root.focusSection === "cpu" ? 1 : 0
                border.color: Theme.accentAlpha

                Column {
                    id: cpuInner
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 6

                    Row {
                        width: parent.width

                        Text {
                            text: "CPU"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                            width: parent.width - 60
                        }

                        Text {
                            text: root.pct(root.cpu.usage)
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeLarge
                            font.bold: true
                            width: 60
                            horizontalAlignment: Text.AlignRight
                        }
                    }

                    Flow {
                        width: parent.width
                        height: implicitHeight
                        spacing: 3

                        Repeater {
                            model: root.cpu.cores || []

                            delegate: Rectangle {
                                required property var modelData
                                width: 14
                                height: 28
                                radius: 2
                                color: Theme.base2

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: parent.height * Math.max(0.03, Math.min(1, (modelData.usage || 0) / 100))
                                    radius: 2
                                    color: (modelData.usage || 0) > 80
                                           ? Theme.red
                                           : ((modelData.usage || 0) > 50 ? Theme.yellow : Theme.green)
                                }
                            }
                        }
                    }

                    Text {
                        text: "Load  " + (root.cpu.load || []).join("   ")
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeSmall
                        width: parent.width
                    }

                    Column {
                        width: parent.width
                        height: implicitHeight
                        spacing: 2

                        Repeater {
                            model: root.cpu.top || []

                            delegate: Row {
                                required property var modelData
                                width: parent.width

                                Text {
                                    text: modelData.name
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSizeSmall
                                    width: parent.width - 55
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: (modelData.cpu || 0).toFixed(1) + "%"
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSizeSmall
                                    width: 55
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }
                }
            }

            // --------------------------------------------------- memory
            Rectangle {
                width: parent.width
                height: memInner.implicitHeight + 20
                radius: Theme.radius
                color: root.focusSection === "mem" ? Theme.base : "transparent"
                border.width: root.focusSection === "mem" ? 1 : 0
                border.color: Theme.accentAlpha

                Column {
                    id: memInner
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 6

                    Row {
                        width: parent.width

                        Text {
                            text: "Memory"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                            width: parent.width - 60
                        }

                        Text {
                            text: root.pct(root.mem.percent)
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeLarge
                            font.bold: true
                            width: 60
                            horizontalAlignment: Text.AlignRight
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Theme.border

                        Rectangle {
                            width: parent.width * Math.min(1, (root.mem.percent || 0) / 100)
                            height: parent.height
                            radius: 3
                            color: Theme.accent
                        }
                    }

                    Text {
                        text: "Used " + root.fmtBytes(root.mem.used) + " / " + root.fmtBytes(root.mem.total)
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeSmall
                        width: parent.width
                    }

                    Text {
                        text: "Cached " + root.fmtBytes(root.mem.cached) + " · Buffers " + root.fmtBytes(root.mem.buffers) + " · Free " + root.fmtBytes(root.mem.free)
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeSmall
                        width: parent.width
                        wrapMode: Text.Wrap
                    }

                    Text {
                        text: "Swap " + root.fmtBytes(root.mem.swap_used) + " / " + root.fmtBytes(root.mem.swap_total)
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeSmall
                        width: parent.width
                    }
                }
            }

            // ---------------------------------------------------- temps
            Rectangle {
                width: parent.width
                height: tempsInner.implicitHeight + 20
                radius: Theme.radius
                color: root.focusSection === "temp" ? Theme.base : "transparent"
                border.width: root.focusSection === "temp" ? 1 : 0
                border.color: Theme.accentAlpha

                Column {
                    id: tempsInner
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 6

                    Text {
                        text: "Temperatures"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        font.bold: true
                        width: parent.width
                    }

                    Text {
                        visible: (root.temps || []).length === 0
                        text: "No sensors"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeSmall
                        width: parent.width
                    }

                    Column {
                        width: parent.width
                        height: implicitHeight
                        spacing: 2

                        Repeater {
                            model: (root.temps || []).slice(0, 6)

                            delegate: Row {
                                required property var modelData
                                width: parent.width

                                Text {
                                    text: (modelData.chip || "") + " · " + (modelData.label || "")
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSizeSmall
                                    width: parent.width - 100
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: root.tempF(modelData.c) + "  (" + (modelData.c || 0).toFixed(1) + "°C)"
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSizeSmall
                                    width: 100
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }
                }
            }

            // ----------------------------------------------------- disk
            Rectangle {
                width: parent.width
                height: diskInner.implicitHeight + 20
                radius: Theme.radius
                color: root.focusSection === "disk" ? Theme.base : "transparent"
                border.width: root.focusSection === "disk" ? 1 : 0
                border.color: Theme.accentAlpha

                Column {
                    id: diskInner
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 6

                    Row {
                        width: parent.width

                        Text {
                            text: "Disk"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                            width: parent.width - 60
                        }

                        Text {
                            text: root.pct(root.disk.percent)
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeLarge
                            font.bold: true
                            width: 60
                            horizontalAlignment: Text.AlignRight
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Theme.border

                        Rectangle {
                            width: parent.width * Math.min(1, (root.disk.percent || 0) / 100)
                            height: parent.height
                            radius: 3
                            color: Theme.orange
                        }
                    }

                    Text {
                        text: "Used " + root.fmtBytes(root.disk.used) + " / " + root.fmtBytes(root.disk.total)
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeSmall
                        width: parent.width
                    }
                }
            }
        }
    }
}
