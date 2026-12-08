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
    @StateObject private var store = StoreModel()
    var body: some Scene {
        WindowGroup {
            Group {
                if model.token == nil { SignInView() }
                else if model.state == nil { ProgressView() }
                else { MainTabs() }
            }
            .environmentObject(model)
            .environmentObject(store)
            .task { store.attach(model) }
            .tint(Theme.accent)
            .preferredColorScheme(.dark)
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
            TargetView().tabItem { Label("Target", image: "ic-crosshair") }
            MapTab().tabItem { Label("Map", image: "ic-map") }
            QuestsTab().tabItem { Label("Quests", image: "ic-flag") }
            ShopTab().tabItem { Label("Shop", image: "ic-bag") }
            ProfileTab().tabItem { Label("Profile", image: "ic-user") }
        }
    }
}
