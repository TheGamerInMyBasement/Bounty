import SwiftUI
import MapKit
import CoreLocation

// Change this when you have a domain, for example https://api.yourdomain.com.
// It can also be edited on the sign-in screen without rebuilding.
enum Config { static let defaultServer = "https://example.trycloudflare.com" }

enum Theme { static let accent = Color(red: 0.12, green: 0.22, blue: 0.38) }

extension Color {
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
    }
}
