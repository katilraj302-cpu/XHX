import SwiftUI

// Dial brand gradient: #FB5C74 -> #FA233B
extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}

enum AppTheme {
    static let accent      = Color(hex: 0xFA233B)
    static let accentSoft  = Color(hex: 0xFB5C74)
    static let background  = Color(hex: 0x0B0B0F)
    static let surface     = Color(hex: 0x16161C)
    static let surfaceVariant = Color(hex: 0x22222B)
    static let onBackground = Color.white
    static let onSurfaceVariant = Color(hex: 0xB0B0BC)
    static let tabBar = Color(hex: 0x121218)

    static let brandGradient = LinearGradient(
        colors: [accentSoft, accent],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    // Fonts shipped in the original app (Resources/Fonts)
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        let name: String
        switch weight {
        case .heavy:  name = "SFProDisplay-Heavy"
        case .medium: name = "SFProDisplay-Medium"
        case .semibold: name = "SFProDisplay-Semibold"
        case .regular: name = "SFProDisplay-Regular"
        default: name = "SFProDisplay-Bold"
        }
        return .custom(name, size: size)
    }
}
