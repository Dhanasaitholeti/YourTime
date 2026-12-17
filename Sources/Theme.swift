import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

enum Theme {
    static let bg = Color(hex: 0x0B0B0D)
    static let panel = Color(hex: 0x141417)
    static let stroke = Color.white.opacity(0.09)
    static let fill = Color.white.opacity(0.06)
    static let fillHover = Color.white.opacity(0.11)
    static let text = Color.white.opacity(0.94)
    static let text2 = Color.white.opacity(0.70)
    static let text3 = Color.white.opacity(0.50)

    static let clock = Color(hex: 0xE9E9EC)
    static let focus = Color(hex: 0xFF6A3D)
    static let rest = Color(hex: 0x3DD6B0)
    static let timer = Color(hex: 0xFFD23F)
    static let stopwatch = Color(hex: 0x5AB0FF)
    static let best = Color(hex: 0x3DD68C)
    static let worst = Color(hex: 0xFF5A5F)

    static func digits(_ size: CGFloat) -> Font {
        .system(size: size, weight: .light, design: .rounded)
    }
}

// MARK: - Formatting

func formatDuration(_ t: TimeInterval, roundUp: Bool = true) -> String {
    let total = max(0, roundUp ? Int(t.rounded(.up)) : Int(t))
    let h = total / 3600, m = total % 3600 / 60, s = total % 60
    return h > 0
        ? String(format: "%d:%02d:%02d", h, m, s)
        : String(format: "%02d:%02d", m, s)
}

/// Stopwatch text split into "MM:SS" and ".cc".
func formatStopwatch(_ t: TimeInterval) -> (main: String, frac: String) {
    let t = max(0, t)
    let cs = Int((t - t.rounded(.down)) * 100)
    return (formatDuration(t, roundUp: false), String(format: ".%02d", cs))
}

func presetTitle(_ seconds: Int) -> String {
    let m = seconds / 60
    if m <= 60 { return "\(m) min" }
    return m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60)"
}

/// Rough width of a digit string in ems for the rounded light face.
func emWidth(_ s: String) -> CGFloat {
    s.reduce(0) { $0 + ($1 == ":" || $1 == "." ? 0.34 : 0.62) }
}
