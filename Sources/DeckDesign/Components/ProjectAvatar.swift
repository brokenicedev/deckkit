import AppKit
import SwiftUI

/// Project avatar as in Snowflake Desktop: a rounded square in the project's color with two
/// initials in a contrasting color. Projects without a color get a stable one from `seed`.
public struct ProjectAvatar: View {
    let name: String
    let colorHex: String?
    let seed: String
    let size: CGFloat

    /// The palette offered to choose from (and used for automatic colors).
    public nonisolated static let presets: [(name: String, hex: String)] = [
        ("Indigo", "6366F1"), ("Periwinkle", "787BF3"), ("Teal", "14B8A6"), ("Green", "22C55E"),
        ("Amber", "CA8A04"), ("Orange", "EA580C"), ("Red", "DC2626"), ("Purple", "A855F7"),
        ("Pink", "EC4899"), ("Sky", "0EA5E9"), ("Slate", "475569"), ("Graphite", "1F2937"),
    ]

    public init(name: String, colorHex: String?, seed: String? = nil, size: CGFloat = 28) {
        self.name = name
        self.colorHex = colorHex
        self.seed = seed ?? name
        self.size = size
    }

    public var body: some View {
        let background = Self.background(colorHex: colorHex, seed: seed)
        let shape = RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
        Text(Self.initials(name))
            .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
            .foregroundStyle(Self.isLight(background) ? Color(hex: "0F172A") : .white)
            .frame(width: size, height: size)
            .background(shape.fill(Color(hex: background).gradient))
            .overlay(shape.strokeBorder(.black.opacity(0.06), lineWidth: 0.5))
            .shadow(color: Color(hex: background).opacity(0.3), radius: size * 0.12, y: size * 0.06)
            .accessibilityHidden(true)
    }

    /// Two letters: first letters of the first two words (also split on - _ .), else the first two characters.
    public nonisolated static func initials(_ name: String) -> String {
        let parts = name.split { $0.isWhitespace || $0 == "-" || $0 == "_" || $0 == "." }
        if parts.count >= 2, let a = parts[0].first, let b = parts[1].first {
            return String([a, b]).uppercased()
        }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "?" : String(trimmed.prefix(2)).uppercased()
    }

    /// The hex actually shown: the chosen color, else a preset picked by hashing `seed`.
    public nonisolated static func background(colorHex: String?, seed: String) -> String {
        if let colorHex, !colorHex.trimmingCharacters(in: .whitespaces).isEmpty { return colorHex }
        return automaticColor(seed)
    }

    /// Same hash as Snowflake (h * 31 + UTF-16 unit, unsigned 32 bit) over the first eight presets.
    public nonisolated static func automaticColor(_ seed: String) -> String {
        var h: UInt32 = 0
        for unit in (seed.isEmpty ? "x" : seed).utf16 { h = h &* 31 &+ UInt32(unit) }
        return presets[Int(h % 8)].hex
    }

    public nonisolated static func isLight(_ hex: String) -> Bool {
        let c = HexColor(hex)
        return 0.299 * c.red + 0.587 * c.green + 0.114 * c.blue > 0.62
    }

    /// A colored dot image for menu items (menus ignore SwiftUI tints).
    public static func swatch(_ hex: String, size: CGFloat = 12) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            NSColor(Color(hex: hex)).setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 0.5, dy: 0.5)).fill()
            return true
        }
        image.isTemplate = false
        return image
    }
}

/// Name, swatches, a custom color and Automatic: for a popover or a sheet. Without `onRename`
/// the name is shown read-only.
public struct ProjectAvatarColorPicker: View {
    let name: String
    let seed: String
    let colorHex: String?
    let onChange: (String?) -> Void
    let onRename: ((String) -> Void)?
    @State private var custom: Color
    @State private var draftName: String

    public init(name: String, seed: String, colorHex: String?, onRename: ((String) -> Void)? = nil,
                onChange: @escaping (String?) -> Void) {
        self.name = name
        self.seed = seed
        self.colorHex = colorHex
        self.onChange = onChange
        self.onRename = onRename
        _custom = State(initialValue: Color(hex: ProjectAvatar.background(colorHex: colorHex, seed: seed)))
        _draftName = State(initialValue: name)
    }

    private func commitName() {
        let trimmed = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let onRename, !trimmed.isEmpty, trimmed != name else { draftName = name; return }
        onRename(trimmed)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ProjectAvatar(name: onRename == nil ? name : draftName, colorHex: colorHex, seed: seed, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    if onRename != nil {
                        TextField("Name", text: $draftName)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit(commitName)
                    } else {
                        Text(name).font(.headline).lineLimit(1)
                    }
                    Text(colorHex == nil ? "Automatic color" : "#\(colorHex!.uppercased())")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(26), spacing: 8), count: 6), spacing: 8) {
                ForEach(ProjectAvatar.presets, id: \.hex) { preset in
                    let selected = colorHex?.uppercased() == preset.hex
                    Button { onChange(preset.hex) } label: {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color(hex: preset.hex).gradient)
                            .frame(width: 26, height: 26)
                            .overlay {
                                if selected {
                                    Image(systemName: "checkmark").font(.caption.bold())
                                        .foregroundStyle(ProjectAvatar.isLight(preset.hex) ? .black : .white)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .help(preset.name)
                }
            }
            HStack {
                ColorPicker("Custom", selection: $custom, supportsOpacity: false)
                    .onChange(of: custom) { _, color in onChange(color.hexString) }
                Spacer()
                Button("Automatic") { onChange(nil) }
                    .disabled(colorHex == nil)
            }
            .font(.callout)
        }
        .padding(16)
        .frame(width: 260)
        // Closing the popover keeps a typed name, as Return does.
        .onDisappear(perform: commitName)
    }
}
