import SwiftUI
import MapKit
import CoreLocation

struct ZoneEditor: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    var center: CLLocationCoordinate2D?
    @State private var name = ""
    @State private var type = "safe"
    @State private var radius = 100.0

    var body: some View {
        NavigationStack {
            Form {
                Section("New zone at the crosshair") {
                    TextField("Name (school, home, work)", text: $name)
                    Picker("Type", selection: $type) {
                        Text("Safe zone").tag("safe")
                        Text("Hot zone").tag("hot")
                    }
                    .pickerStyle(.segmented)
                    VStack(alignment: .leading) {
                        Text("Radius \(Int(radius)) m")
                        Slider(value: $radius, in: 20...2000, step: 10)
                    }
                    Button("Place zone") { place() }.disabled(center == nil)
                    Text(type == "safe"
                         ? "Nobody can capture or be captured inside a safe zone."
                         : "Captures made inside a hot zone pay 50 percent more.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Zones in this game") {
                    ForEach(model.state?.game.zones ?? []) { z in
                        HStack {
                            Glyph(name: "ic-zone")
                            VStack(alignment: .leading) {
                                Text(z.name)
                                Text("\(z.type == "safe" ? "Safe" : "Hot"), \(Int(z.radius)) m")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Remove", role: .destructive) { Task { await model.act("DELETE", "/zones/\(z.id)") } }
                        }
                    }
                }
            }
            .screen()
            .navigationTitle("Zones")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
    }

    private func place() {
        guard let c = center else { return }
        let n = name.isEmpty ? "Zone" : name
        Task {
            await model.act("POST", "/zones", ["name": n, "type": type, "lat": c.latitude, "lng": c.longitude, "radius": radius])
            name = ""
        }
    }
}
