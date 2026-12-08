import SwiftUI
import MapKit
import CoreLocation

struct TargetView: View {
    @EnvironmentObject var model: AppModel
    @State private var showChat = false

    var body: some View {
        if let s = model.state {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 16) {
                        if !s.game.started { lobby(s) }
                        else if s.game.over { finale(s) }
                        else if s.game.mode == "assassin" { dossier(s) }
                        else { freeForAll() }
                        if s.game.started && !s.game.over { windowCard(s) }
                        stats(s)
                    }
                    .padding()
                }
                .background(Theme.bg.ignoresSafeArea())
                .navigationTitle(s.game.name)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showChat = true } label: { Glyph(name: "ic-chat") }
                    }
                }
                .sheet(isPresented: $showChat) { ChatTab() }
            }
        }
    }

    @ViewBuilder private func dossier(_ s: StateResponse) -> some View {
        if !s.me.alive {
            Card {
                Eyebrow("STATUS")
                Text("You have been eliminated").font(.title3.weight(.semibold))
                Text("Stay in the chat and watch the ring close.").foregroundStyle(Theme.muted)
            }
        } else if let t = s.me.target {
            Card {
                Eyebrow("YOUR TARGET")
                HStack(spacing: 14) {
                    Avatar(symbol: t.avatar, color: t.color, size: 64)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(t.name).font(.title2.weight(.bold))
                        Text("Level \(t.level) \(t.rank)").foregroundStyle(Theme.muted)
                    }
                }
                Divider().overlay(Theme.line)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Eyebrow("DISTANCE")
                        Text(t.band).font(.title3.weight(.semibold))
                    }
                    Spacer()
                    if t.bounty > 0 {
                        VStack(alignment: .trailing, spacing: 2) {
                            Eyebrow("BOUNTY")
                            Text("\(t.bounty)").font(.title3.weight(.semibold)).foregroundStyle(Theme.accent)
                        }
                    }
                }
                if t.shielded { Chip(text: "Shielded") }
                Button("Attempt capture") { Task { await model.act("POST", "/capture", ["targetId": t.id]) } }
                    .buttonStyle(PrimaryButton()).disabled(!s.game.assassinActive)
            }
        } else {
            Card { Text("Waiting for your assignment.").foregroundStyle(Theme.muted) }
        }
    }

    private func freeForAll() -> some View {
        Card {
            Eyebrow("MODE")
            Text("Free for all").font(.title3.weight(.semibold))
            Text("Anyone within range during a capture window is fair game.").foregroundStyle(Theme.muted)
        }
    }

    private func finale(_ s: StateResponse) -> some View {
        Card {
            Eyebrow("GAME OVER")
            Text(s.game.winner.map { "\($0) wins" } ?? "No winner").font(.title.weight(.bold))
            Text("Final standings are on the Profile tab.").foregroundStyle(Theme.muted)
        }
    }

    private func lobby(_ s: StateResponse) -> some View {
        Card {
            Eyebrow("LOBBY")
            Text(s.game.code).font(.system(size: 40, weight: .bold, design: .monospaced))
            Text("Share this code. Targets are assigned when the host starts the game.")
                .font(.footnote).foregroundStyle(Theme.muted)
            ShareLink(item: "Join my Bounty game. Code: \(s.game.code)") {
                Label("Share code", systemImage: "square.and.arrow.up")
            }
            Divider().overlay(Theme.line)
            ForEach(s.board) { r in
                HStack { Text(r.name); Spacer(); Text("Level \(r.level)").foregroundStyle(Theme.muted) }
            }
            if s.game.isHost {
                Button("Start game") { Task { await model.act("POST", "/start") } }
                    .buttonStyle(PrimaryButton()).disabled(s.board.count < 2)
            } else {
                Text("Waiting for the host to start.").foregroundStyle(Theme.muted)
            }
        }
    }

    private func windowCard(_ s: StateResponse) -> some View {
        let now = Date().timeIntervalSince1970 * 1000
        let next = s.game.windows.filter { $0.end > now }.min { $0.start < $1.start }
        return Card {
            Eyebrow("CAPTURE WINDOW")
            if let n = next {
                let open = n.start <= now
                HStack {
                    Text(open ? "Open, closes in" : "Opens in").foregroundStyle(Theme.muted)
                    Spacer()
                    Text(Date(timeIntervalSince1970: (open ? n.end : n.start) / 1000), style: .timer)
                        .font(.title3.weight(.semibold)).monospacedDigit()
                }
            } else {
                Text("No windows left").foregroundStyle(Theme.muted)
            }
        }
    }

    private func stats(_ s: StateResponse) -> some View {
        Card {
            HStack {
                stat("LEVEL", "\(s.me.level)"); Spacer()
                stat("COINS", "\(s.me.coins)"); Spacer()
                stat("CAPTURES", "\(s.me.kills)"); Spacer()
                stat("ALIVE", "\(s.board.filter { $0.alive }.count)")
            }
        }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) { Eyebrow(label); Text(value).font(.title3.weight(.semibold)) }
    }
}
