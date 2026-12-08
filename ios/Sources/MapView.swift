import SwiftUI
import MapKit
import CoreLocation

struct MapTab: View {
    @EnvironmentObject var model: AppModel
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)

    private func meters(_ lat: Double, _ lng: Double) -> Double {
        model.location?.distance(from: CLLocation(latitude: lat, longitude: lng)) ?? .infinity
    }

    var body: some View {
        if let s = model.state {
            let g = s.game
            let near = s.players.filter { meters($0.lat, $0.lng) <= g.captureRange + 5 }
            ZStack {
                Map(position: $position) {
                    UserAnnotation()
                    MapCircle(center: .init(latitude: g.zone.lat, longitude: g.zone.lng), radius: g.zone.radius)
                        .foregroundStyle(Theme.accent.opacity(0.08)).stroke(Theme.accent, lineWidth: 2)
                    if let h = s.me.home {
                        MapCircle(center: .init(latitude: h.lat, longitude: h.lng), radius: g.homeRadius)
                            .foregroundStyle(.green.opacity(0.15))
                    }
                    ForEach(s.quests.filter { !$0.done }) { q in
                        Marker(q.title, systemImage: "flag.fill", coordinate: .init(latitude: q.lat, longitude: q.lng))
                            .tint(.orange)
                    }
                    ForEach(s.players) { p in
                        Annotation(p.bounty > 0 ? "\(p.name), bounty \(p.bounty)" : p.name, coordinate: .init(latitude: p.lat, longitude: p.lng)) {
                            Avatar(symbol: p.avatar, color: p.color, size: 34)
                        }
                    }
                }
                .mapStyle(.standard(elevation: .realistic))

                VStack {
                    HStack(spacing: 10) {
                        Avatar(symbol: s.me.avatar, color: s.me.color, size: 36)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(s.me.name).font(.subheadline.weight(.semibold))
                            Text("Level \(s.me.level) \(s.me.rank)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(s.me.coins) coins").font(.subheadline.weight(.semibold))
                    }
                    .padding(12).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12)).padding(.horizontal)
                    HStack(spacing: 6) {
                        ForEach(s.me.active) { a in
                            HStack(spacing: 5) {
                                Text(a.name)
                                Text(Date(timeIntervalSince1970: a.until / 1000), style: .timer).monospacedDigit()
                            }
                            .font(.caption.weight(.medium)).padding(.horizontal, 10).padding(.vertical, 5)
                            .background(.regularMaterial, in: Capsule())
                        }
                        Spacer()
                    }
                    .padding(.horizontal)
                    Spacer()
                    VStack(spacing: 10) {
                        if s.me.hidden { Label("Hidden: you are inside your home zone", systemImage: "eye.slash").font(.footnote) }
                        Text(g.over ? "Game over. Winner: \(g.winner ?? "none")" : g.assassinActive ? "Capture window open" : "Capture window closed")
                            .font(.subheadline.weight(.semibold))
                        ForEach(near) { p in
                            Button {
                                Task { await model.act("POST", "/capture", ["targetId": p.id]) }
                            } label: { Text(p.bounty > 0 ? "Capture \(p.name), bounty \(p.bounty)" : "Capture \(p.name)").frame(maxWidth: .infinity) }
                            .buttonStyle(.borderedProminent).tint(Color(hex: "9B1C1C"))
                            .disabled(!g.assassinActive || g.over)
                        }
                    }
                    .padding(14).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12)).padding()
                }
            }
        }
    }
}
