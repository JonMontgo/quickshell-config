import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

Item {
    id: root
    property var weather: ({})

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    readonly property var cur: weather && weather.current ? weather.current : ({})
    readonly property var today: weather && weather.today ? weather.today : ({})
    readonly property var hourly: weather && weather.hourly ? weather.hourly : []
    readonly property var daily: weather && weather.daily ? weather.daily : []

    component DetailLine: RowLayout {
        property string glyph: ""
        property string label: ""
        property string value: ""
        spacing: 6

        Text {
            text: glyph
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
        }

        Text {
            text: label
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
            Layout.fillWidth: true
        }

        Text {
            text: value
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
        }
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Weather"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSizeLarge
                font.bold: true
                Layout.fillWidth: true
            }

            Text {
                text: root.weather.location || ""
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: Theme.fontSizeSmall
                elide: Text.ElideRight
                Layout.maximumWidth: 180
                horizontalAlignment: Text.AlignRight
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: root.cur.icon || ""
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 46
            }

            ColumnLayout {
                spacing: 0

                Text {
                    text: (root.cur.temp === undefined ? "--" : root.cur.temp) + "°"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 32
                    font.bold: true
                }

                Text {
                    text: (root.cur.text || "") + (root.weather.stale ? " · stale" : "")
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeSmall
                }
            }

            Item { Layout.fillWidth: true }

            ColumnLayout {
                spacing: 3

                Text {
                    text: "H " + root.today.high + "°   L " + root.today.low + "°"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeSmall
                }

                Text {
                    text: "Feels like " + root.cur.feels + "°"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeSmall
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 18

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5

                DetailLine {
                    glyph: "\ue373"
                    label: "Humidity"
                    value: root.cur.humidity + "%"
                }

                DetailLine {
                    glyph: "\ue3a9"
                    label: "Wind"
                    value: (root.cur.wind_compass ? root.cur.wind_compass + " " : "")
                           + root.cur.wind + " " + (root.weather.wind_unit || "mph")
                }

                DetailLine {
                    glyph: "\ue371"
                    label: "Rain chance"
                    value: root.today.rain + "%"
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5

                DetailLine {
                    glyph: "\ue34b"
                    label: "Gusts"
                    value: root.cur.gusts + " " + (root.weather.wind_unit || "mph")
                }

                DetailLine {
                    glyph: "\ue34c"
                    label: "Sunrise"
                    value: root.today.sunrise || "—"
                }

                DetailLine {
                    glyph: "\ue34d"
                    label: "Sunset"
                    value: root.today.sunset || "—"
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "Next hours"
                color: Theme.accent
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                font.bold: true
            }

            Row {
                id: hourlyRow
                Layout.fillWidth: true
                spacing: 2

                readonly property int count: Math.max(1, root.hourly.length)

                Repeater {
                    model: root.hourly

                    delegate: Column {
                        required property var modelData
                        width: (hourlyRow.width - hourlyRow.spacing * (hourlyRow.count - 1)) / hourlyRow.count
                        spacing: 2

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.time
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeHint
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.icon
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeLarge
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.temp + "°"
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeSmall
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            visible: modelData.rain > 0
                            text: modelData.rain + "%"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeHint
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "5 day forecast"
                color: Theme.accent
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                font.bold: true
            }

            Row {
                id: dailyRow
                Layout.fillWidth: true
                spacing: 2

                readonly property int count: Math.max(1, root.daily.length)

                Repeater {
                    model: root.daily

                    delegate: Column {
                        required property var modelData
                        width: (dailyRow.width - dailyRow.spacing * (dailyRow.count - 1)) / dailyRow.count
                        spacing: 2

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.day
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeHint
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.icon
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeLarge
                        }

                        RowLayout {
                            width: parent.width
                            spacing: 3

                            Item { Layout.fillWidth: true }

                            Text {
                                text: modelData.high + "°"
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSizeSmall
                            }

                            Text {
                                text: modelData.low + "°"
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSizeSmall
                            }

                            Item { Layout.fillWidth: true }
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            visible: modelData.rain > 0
                            text: modelData.rain + "%"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSizeHint
                        }
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: (root.weather.stale ? "Stale · " : "") + "Updated " + (root.weather.updated || "—")
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeHint
            horizontalAlignment: Text.AlignRight
        }
    }
}
