import SwiftUI
import MapKit
import CoreLocation

struct ProfileTab: View {
    @EnvironmentObject var model: AppModel
    @State private var name = ""
    @State private var symbol = "person.fill"
    @State private var color = "1F3A60"
    private let symbols = ["person.fill", "bolt.fill", "flame.fill", "leaf.fill", "star.fill", "shield.fill", "moon.fill", "pawprint.fill"]
    private let colors = ["1F3A60", "7A1F2B", "2E6B4F", "5B3F8C", "B26A00", "3B3B3B"]

    var body: some View {
        if let s = model.state {
            let me = s.me
            let span = Double(max(1, me.nextLevelXp - me.curLevelXp))
            NavigationStack {
                Form {
                    Section {
                        HStack(spacing: 12) {
                            Avatar(symbol: me.avatar, color: me.color, size: 52)
                            VStack(alignment: .leading) {
                                Text(me.name).font(.headline)
                                Text("Level \(me.level) \(me.rank)").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            ProgressView(value: Double(me.xp - me.curLevelXp) / span)
                            Text("\(me.xp - me.curLevelXp) of \(me.nextLevelXp - me.curLevelXp) XP to level \(me.level + 1)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Section("Stats") {
                        LabeledContent("Coins", value: "\(me.coins)")
                        LabeledContent("Total XP", value: "\(me.xp)")
                        LabeledContent("Captures", value: "\(me.kills)")
                        LabeledContent("Status", value: me.alive ? "Active" : "Out")
                    }
                    Section("Badges") {
                        ForEach(me.badges) { b in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(b.name)
                                    Text(b.detail).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: b.earned ? "checkmark.seal.fill" : "lock")
                                    .foregroundStyle(b.earned ? Theme.accent : .secondary)
                            }
                        }
                    }
                    Section("Leaderboard") {
                        ForEach(Array(s.board.enumerated()), id: \.element.id) { i, r in
                            HStack {
                                Text("\(i + 1)").frame(width: 24, alignment: .leading).foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(r.name)
                                    if r.bounty > 0 {
                                        Text("Bounty \(r.bounty)").font(.caption).foregroundStyle(Color(hex: "9B1C1C"))
                                    }
                                }
                                Spacer()
                                Text("Lv \(r.level)").foregroundStyle(.secondary)
                                Text("\(r.xp) XP").monospacedDigit()
                                if r.id != me.id && r.alive && !s.game.over {
                                    Menu {
                                        ForEach([50, 100, 250], id: \.self) { a in
                                            Button("Place \(a) coin bounty") {
                                                Task { await model.act("POST", "/bounty", ["targetId": r.id, "amount": a]) }
                                            }
                                        }
                                    } label: { Image(systemName: "scope") }
                                }
                            }
                            .opacity(r.alive ? 1 : 0.4)
                        }
                    }
                    Section("Appearance") {
                        TextField("Name", text: $name)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                            ForEach(symbols, id: \.self) { sym in
                                Button { symbol = sym } label: {
                                    Avatar(symbol: sym, color: color, size: 44)
                                        .overlay(Circle().stroke(Theme.accent, lineWidth: symbol == sym ? 3 : 0).padding(-3))
                                }.buttonStyle(.plain)
                            }
                        }
                        HStack {
                            ForEach(colors, id: \.self) { c in
                                Button { color = c } label: {
                                    Circle().fill(Color(hex: c)).frame(width: 30, height: 30)
                                        .overlay(Circle().stroke(Color.primary, lineWidth: color == c ? 2 : 0).padding(-3))
                                }.buttonStyle(.plain)
                                Spacer()
                            }
                        }
                        Button("Save") {
                            Task { await model.act("PUT", "/me", ["name": name, "avatar": symbol, "color": color]) }
                        }
                    }
                    Section("Game") {
                        LabeledContent("Name", value: s.game.name)
                        LabeledContent("Code", value: s.game.code)
                        TextField("Server", text: $model.server)
                            .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                        LabeledContent("Ends", value: Date(timeIntervalSince1970: s.game.endsAt / 1000).formatted(date: .abbreviated, time: .shortened))
                        Button("Leave game", role: .destructive) { model.signOut() }
                    }
                }
                .navigationTitle("Profile")
                .onAppear { name = me.name; symbol = me.avatar; color = me.color }
            }
        }
    }
}
