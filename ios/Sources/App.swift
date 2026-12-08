import SwiftUI
import MapKit
import CoreLocation

struct Avatar: View {
    var symbol: String; var color: String; var size: CGFloat = 40
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color(hex: color), in: Circle())
    }
}

@main struct BountyApp: App {
    @StateObject private var model = AppModel()
    var body: some Scene {
        WindowGroup {
            Group {
                if model.token == nil { SignInView() }
                else if model.state == nil { ProgressView() }
                else { MainTabs() }
            }
            .environmentObject(model)
            .tint(Theme.accent)
            .overlay(alignment: .top) {
                if let m = model.message {
                    Text(m).font(.footnote.weight(.medium)).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Color(hex: "9B1C1C"), in: Capsule()).padding(.top, 8)
                }
            }
        }
    }
}

struct MainTabs: View {
    var body: some View {
        TabView {
            MapTab().tabItem { Label("Map", systemImage: "map") }
            QuestsTab().tabItem { Label("Quests", systemImage: "list.bullet.clipboard") }
            ShopTab().tabItem { Label("Shop", systemImage: "bag") }
            ChatTab().tabItem { Label("Chat", systemImage: "bubble.left") }
            ProfileTab().tabItem { Label("Profile", systemImage: "person.crop.circle") }
        }
    }
}
