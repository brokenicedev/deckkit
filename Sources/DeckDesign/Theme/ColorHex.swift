import AppKit
import SwiftUI

extension Color {
    /// Accepts rgb, rgba, rrggbb and rrggbbaa, with or without a leading `#`.
    /// Unparsable input falls back to opaque black.
    public init(hex: String) {
        let c = HexColor(hex)
        self.init(.sRGB, red: c.red, green: c.green, blue: c.blue, opacity: c.alpha)
    }

    /// Best-effort RGB hex (opacity dropped), e.g. for a stored avatar color.
    public var hexString: String {
        let resolved = NSColor(self).usingColorSpace(.deviceRGB) ?? NSColor(self)
        let r = Int((resolved.redComponent * 255).rounded())
        let g = Int((resolved.greenComponent * 255).rounded())
        let b = Int((resolved.blueComponent * 255).rounded())
        return String(format: "%02X%02X%02X", r, g, b)
    }
}

/// Parsed hex color components (0…1). Separate from `Color` so parsing is testable.
public struct HexColor: Equatable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(_ hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 3 || s.count == 4 { s = s.map { "\($0)\($0)" }.joined() }
        if s.count == 6 { s += "ff" }
        let v = (s.count == 8 ? UInt64(s, radix: 16) : nil) ?? 0x0000_00ff
        red = Double((v >> 24) & 0xff) / 255
        green = Double((v >> 16) & 0xff) / 255
        blue = Double((v >> 8) & 0xff) / 255
        alpha = Double(v & 0xff) / 255
    }
}
