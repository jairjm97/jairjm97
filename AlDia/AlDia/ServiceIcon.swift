import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let brand = Color(hex: 0xD90429)
}

enum Presets {
    static let all: [(name: String, hex: UInt32)] = [
        ("Netflix", 0xB20710), ("Spotify", 0x137A39), ("YouTube", 0xC4001A), ("Disney+", 0x0B2F8A),
        ("HBO Max", 0x5A1FA8), ("Prime Video", 0x00658F), ("iCloud+", 0x1769C2), ("Google One", 0x2B62C9),
        ("ChatGPT", 0x0B7A5E), ("Claude", 0xB0502F), ("Gimnasio", 0x444444), ("Internet", 0x7A4A00),
    ]
    private static let palette: [UInt32] = [0xB3261E, 0x7A35D9, 0x0F62A8, 0x0B6E4F, 0xA3480F, 0xAD1A72, 0x3D4A5C, 0x6B5200]

    static func color(_ name: String) -> Color {
        if let p = all.first(where: { $0.name.lowercased() == name.lowercased() }) { return Color(hex: p.hex) }
        let h = name.lowercased().unicodeScalars.reduce(UInt32(0)) { $0 &* 31 &+ $1.value }
        return Color(hex: palette[Int(h % UInt32(palette.count))])
    }
}

/// Inicial del servicio sobre su color.
struct ServiceIcon: View {
    let name: String
    var size: CGFloat = 40

    var body: some View {
        Text(name.prefix(1).uppercased())
            .font(.system(size: size * 0.48, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Presets.color(name), in: RoundedRectangle(cornerRadius: size * 0.2))
            .accessibilityHidden(true)
    }
}
