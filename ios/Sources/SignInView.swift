import SwiftUI
import MapKit
import CoreLocation

struct SignInView: View {
    @EnvironmentObject var model: AppModel
    @State private var mode = 0
    @State private var gameMode = "assassin"
    @State private var name = ""
    @State private var home = ""
    @State private var gameName = ""
    @State private var code = ""
    @State private var radius = 600.0
    @State private var days = 7
    @State private var startHour = 18
    @State private var endHour = 21
    @State private var busy = false

    private func hour(_ h: Int) -> String { "\(h % 12 == 0 ? 12 : h % 12) \(h < 12 ? "AM" : "PM")" }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Mode", selection: $mode) { Text("Create game").tag(0); Text("Join game").tag(1) }
                        .pickerStyle(.segmented)
                }
                Section("Player") {
                    TextField("Display name", text: $name)
                    TextField("Home address (optional)", text: $home).textContentType(.fullStreetAddress)
                }
                if mode == 0 {
                    Section("Game") {
                        TextField("Game name", text: $gameName)
                        Picker("Mode", selection: $gameMode) {
                            Text("Assassin ring").tag("assassin")
                            Text("Free for all").tag("ffa")
                        }
                        Picker("Zone size", selection: $radius) {
                            Text("Yard").tag(60.0); Text("Neighborhood").tag(600.0); Text("Town").tag(6000.0)
                            Text("Region").tag(60000.0); Text("State").tag(400000.0)
                        }
                        Stepper("Length: \(days) days", value: $days, in: 1...60)
                        Text(model.unlocked("bigGames") ? "Your games hold up to 100 players." : "Free games hold up to 12 players. Reach career level 10 or get Plus for 100.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    Section("Daily capture hours") {
                        Picker("Opens", selection: $startHour) { ForEach(0..<24, id: \.self) { Text(hour($0)).tag($0) } }
                        Picker("Closes", selection: $endHour) { ForEach(0..<24, id: \.self) { Text(hour($0)).tag($0) } }
                    }
                } else {
                    Section("Game") {
                        TextField("Game code", text: $code).textInputAutocapitalization(.characters).autocorrectionDisabled()
                    }
                }
                Section("Server") {
                    TextField("https://", text: $model.server)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                }
                Section {
                    Button(mode == 0 ? "Create game" : "Join game") {
                        Task {
                            busy = true
                            if mode == 0 {
                                await model.create(name: name, gameName: gameName, radius: radius, days: days, startHour: startHour, endHour: endHour, mode: gameMode, home: home)
                            } else {
                                await model.join(name: name, code: code, home: home)
                            }
                            busy = false
                        }
                    }
                    .disabled(name.isEmpty || busy || (mode == 1 && code.isEmpty))
                } footer: {
                    Text("Your home address is only used to hide you near your house. It is stored on the server and never sent to other players.")
                }
            }
            .screen().navigationTitle("Bounty")
            .onAppear { model.beginLocation(); Task { await model.refreshAccount() } }
        }
    }
}
