import SwiftUI

/// Immutable sRGB palette shared by the app and its WidgetKit extension.
struct PocketlyPalette {
    static let original = 0xD61740
    let rgb: Int

    init(_ value: Int = original) {
        rgb = (0...0xFFFFFF).contains(value) ? value : Self.original
    }

    private static func color(_ rgb: Int, gain: Double = 1, white: Double = 0) -> Color {
        func channel(_ shift: Int) -> Double {
            min(1, Double((rgb >> shift) & 255) / 255 * gain + white)
        }
        return Color(.sRGB, red: channel(16), green: channel(8), blue: channel(0))
    }

    var selected: Color { Self.color(rgb) }
    // Even a black selection has legible accents; bright tints are restrained under white labels.
    var accent: Color { rgb == Self.original ? Self.color(0xFF758A) : Self.color(rgb, gain: 0.64, white: 0.51) }
    var control: Color { rgb == Self.original ? selected : Self.color(rgb, gain: 0.42, white: 0.035) }
    var highlight: LinearGradient { gradient([0x641428, 0x270B12, 0x381119], strengths: [0.34, 0.10, 0.18]) }
    var account: LinearGradient { gradient([0xAC344B, 0x632231, 0x29121B], strengths: [0.40, 0.26, 0.10]) }
    var actionTray: LinearGradient { gradient([0x41121C, 0x181216, 0x0C080A], strengths: [0.22, 0.07, 0.02]) }

    private func gradient(_ defaults: [Int], strengths: [Double]) -> LinearGradient {
        let colors = rgb == Self.original ? defaults.map { Self.color($0) }
            : strengths.map { Self.color(rgb, gain: $0, white: 0.05) }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
