import SwiftUI
import MapKit
import CoreLocation

struct QuestsTab: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        NavigationStack {
            List(model.state?.quests ?? []) { q in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(q.title).strikethrough(q.done)
                        Text("\(q.reward) coins and XP").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if q.done { Image(systemName: "checkmark").foregroundStyle(.secondary) }
                    else {
                        Button("Check in") { Task { await model.act("POST", "/quests/\(q.id)/complete") } }
                            .buttonStyle(.bordered)
                    }
                }
            }
            .screen().navigationTitle("Quests")
        }
    }
}

struct ShopTab: View {
    @EnvironmentObject var model: AppModel
    private let order = ["Defense", "Stealth", "Recon", "Offense", "Boost"]

    var body: some View {
        NavigationStack {
            let me = model.state?.me
            let coins = me?.coins ?? 0
            let shop = model.state?.shop ?? []
            List {
                if let me, !(me.inventory.isEmpty && me.active.isEmpty && me.armor == 0 && !me.boostReady) {
                    Section("Your items") {
                        ForEach(me.inventory) { i in
                            HStack {
                                Glyph(name: "ic-\(i.key)")
                                Text(i.name)
                                Text("x\(i.count)").foregroundStyle(.secondary)
                                Spacer()
                                Button("Use") { Task { await model.act("POST", "/shop/use", ["item": i.key]) } }
                                    .buttonStyle(.bordered)
                            }
                        }
                        if me.armor > 0 { LabeledContent("Armor plate", value: "Ready (\(me.armor))") }
                        if me.boostReady { LabeledContent("Double bounty", value: "Ready") }
                        ForEach(me.active) { a in
                            LabeledContent(a.name) {
                                Text(Date(timeIntervalSince1970: a.until / 1000), style: .timer).monospacedDigit()
                            }
                        }
                    }
                }
                ForEach(order, id: \.self) { cat in
                    Section(cat) {
                        ForEach(shop.filter { $0.cat == cat }) { item in
                            HStack {
                                Glyph(name: "ic-\(item.key)")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                    Text(item.detail).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("\(item.cost)") { Task { await model.act("POST", "/shop/buy", ["item": item.key]) } }
                                    .buttonStyle(.borderedProminent).disabled(coins < item.cost)
                            }
                        }
                    }
                }
            }
            .screen().navigationTitle("Shop")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Text("\(coins) coins").font(.subheadline.weight(.semibold)) } }
        }
    }
}

struct ChatTab: View {
    @EnvironmentObject var model: AppModel
    @State private var text = ""
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                List(model.state?.chat ?? []) { m in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(m.name).font(.caption.weight(.semibold))
                            .foregroundStyle(m.name == "System" ? Color.secondary : Theme.accent)
                        Text(m.text)
                    }
                    .contextMenu {
                        if m.name != "System" {
                            Button("Report message", role: .destructive) {
                                Task { await model.act("POST", "/report", ["targetName": m.name, "reason": m.text]) }
                            }
                        }
                    }
                }
                .listStyle(.plain).screen()
                HStack {
                    TextField("Message", text: $text).textFieldStyle(.roundedBorder)
                    Button("Send") {
                        let t = text; text = ""
                        Task { await model.act("POST", "/chat", ["text": t]) }
                    }
                    .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding()
            }
            .navigationTitle("Chat")
        }
    }
}
