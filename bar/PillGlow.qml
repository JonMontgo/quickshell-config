// Blurred outline in the colors of Hyprland's active window border.

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "Theme.js" as Theme

Shape {
    id: glow
    property int spread: 8
    property real blur: 1.0
    property real brightness: 0
    // How far the outline reaches out past the pill before it is blurred.
    // Animate `grow`; `maxGrow` only reserves room for it.
    property real grow: 0
    property int maxGrow: 0
    readonly property real inset: maxGrow - grow

    anchors.fill: parent
    anchors.margins: -maxGrow
    preferredRendererType: Shape.CurveRenderer
    layer.enabled: true
    layer.effect: MultiEffect {
        blurEnabled: true
        blur: glow.blur
        blurMax: glow.spread
        brightness: glow.brightness
    }

    ShapePath {
        strokeWidth: -1
        fillRule: ShapePath.OddEvenFill
        fillGradient: LinearGradient {
            x2: glow.width
            GradientStop { position: 0.0; color: Theme.nord7 }
            GradientStop { position: 1.0; color: Theme.nord9 }
        }

        PathRectangle {
            x: glow.inset
            y: glow.inset
            width: glow.width - glow.inset * 2
            height: glow.height - glow.inset * 2
            radius: height / 2
        }
        PathRectangle {
            x: glow.maxGrow + 3
            y: glow.maxGrow + 3
            width: glow.width - x * 2
            height: glow.height - y * 2
            radius: height / 2
        }
    }
}
