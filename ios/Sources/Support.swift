import SwiftUI
import MapKit
import CoreLocation

// Change this when you have a domain, for example https://api.yourdomain.com.
// It can also be edited on the sign-in screen without rebuilding.
enum Config { static let defaultServer = "https://example.trycloudflare.com" }

enum Theme {
    static let bg = Color(hex: "0A0B0F")
    static let panel = Color(hex: "15171D")
    static let line = Color.white.opacity(0.08)
    static let accent = Color(hex: "E03A3E")
    static let muted = Color.white.opacity(0.55)
}

extension Color {
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
    }
}

extension View {
    func screen() -> some View { scrollContentBackground(.hidden).background(Theme.bg.ignoresSafeArea()) }
}

struct Card<Content: View>: View {
    let content: Content
    init(@ViewBuilder _ content: () -> Content) { self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line))
    }
}

struct PrimaryButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundStyle(.white)
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(Theme.accent.opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.3), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct Glyph: View {
    var name: String
    var size: CGFloat = 22
    var body: some View { Image(name).renderingMode(.template).resizable().scaledToFit().frame(width: size, height: size) }
}

struct Eyebrow: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.caption2.weight(.bold)).tracking(1.4).foregroundStyle(Theme.muted) }
}

struct Chip: View {
    var text: String
    var body: some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
            .padding(.horizontal, 9).padding(.vertical, 4).background(Theme.accent.opacity(0.18), in: Capsule())
    }
}
