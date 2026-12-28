import SwiftUI
import UIKit

/// Colori disponibili per i turni, salvati per nome (o come "#RRGGBB" se personalizzati).
enum ShiftPalette {
    /// Ordinati in file da 7: vivaci, classici, profondi, morbidi.
    static let names = [
        "red", "orange", "yellow", "green", "mint", "teal", "cyan",
        "blue", "indigo", "purple", "pink", "brown", "gray", "graphite",
        "bordeaux", "rust", "ochre", "forest", "petrol", "navy", "plum",
        "coral", "peach", "lime", "olive", "sky", "lavender", "magenta",
    ]

    private static let custom: [String: UInt32] = [
        "graphite": 0x48484A,
        "bordeaux": 0x8E1B3A,
        "rust": 0xB5481B,
        "ochre": 0xC08A1E,
        "forest": 0x2E7D32,
        "petrol": 0x00697A,
        "navy": 0x1F3A93,
        "plum": 0x6A1B9A,
        "coral": 0xFF6F61,
        "peach": 0xF6A06A,
        "lime": 0xA4D65E,
        "olive": 0x808B2E,
        "sky": 0x5AC8FA,
        "lavender": 0xA38BDB,
        "magenta": 0xD81B60,
    ]

    static func color(_ name: String) -> Color {
        if name.hasPrefix("#"), let rgb = UInt32(name.dropFirst(), radix: 16) {
            return Color(rgb: rgb)
        }
        if let rgb = custom[name] { return Color(rgb: rgb) }
        switch name {
        case "orange": return .orange
        case "yellow": return .yellow
        case "green": return .green
        case "mint": return .mint
        case "teal": return .teal
        case "cyan": return .cyan
        case "blue": return .blue
        case "indigo": return .indigo
        case "purple": return .purple
        case "pink": return .pink
        case "red": return .red
        case "brown": return .brown
        default: return .gray
        }
    }

    static func isCustom(_ name: String) -> Bool { name.hasPrefix("#") }

    /// "#RRGGBB" da un Color qualsiasi.
    static func hex(from color: Color) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        func c(_ v: CGFloat) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", c(r), c(g), c(b))
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var lightCache: [String: Bool] = [:]

    /// Vero se il colore è chiaro e serve testo scuro per leggerlo (risultato in cache).
    static func isLight(_ name: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        if let cached = lightCache[name] { return cached }
        let value = computeIsLight(name)
        lightCache[name] = value
        return value
    }

    private static func computeIsLight(_ name: String) -> Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color(name)).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
            .getRed(&r, green: &g, blue: &b, alpha: &a)
        let luminance = 0.299 * r + 0.587 * g + 0.114 * b
        return luminance > 0.66
    }

    /// Colore del testo sopra il colore pieno del turno.
    static func onColor(_ name: String) -> Color {
        isLight(name) ? Color.black.opacity(0.75) : .white
    }
}

extension Color {
    init(rgb: UInt32) {
        self.init(red: Double((rgb >> 16) & 0xFF) / 255,
                  green: Double((rgb >> 8) & 0xFF) / 255,
                  blue: Double(rgb & 0xFF) / 255)
    }
}
