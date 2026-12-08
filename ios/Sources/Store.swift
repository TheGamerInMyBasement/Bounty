import SwiftUI
import StoreKit

@MainActor final class StoreModel: ObservableObject {
    @Published var plus: Product?
    @Published var busy = false
    weak var app: AppModel?
    private var listener: Task<Void, Never>?
    static let plusID = "com.example.bounty.plus"

    func attach(_ app: AppModel) {
        guard self.app == nil else { return }
        self.app = app
        listener = Task { for await result in StoreKit.Transaction.updates { await handle(result) } }
        Task { plus = (try? await Product.products(for: [Self.plusID]))?.first }
    }

    func buy() async {
        guard let plus, let app else { return }
        busy = true
        defer { busy = false }
        do {
            switch try await plus.purchase() {
            case .success(let verification): await handle(verification)
            case .pending: app.message = "Waiting for approval from a parent or guardian."
            default: break
            }
        } catch { app.message = error.localizedDescription }
    }

    func restore() async {
        try? await AppStore.sync()
        for await result in StoreKit.Transaction.currentEntitlements { await handle(result) }
        await app?.refreshAccount()
    }

    private func handle(_ result: VerificationResult<StoreKit.Transaction>) async {
        guard let app, case .verified(let t) = result, t.productID == Self.plusID else { return }
        do {
            let _: Empty = try await app.request("POST", "/iap/verify", ["signedTransaction": result.jwsRepresentation])
            await t.finish()
            await app.refreshAccount()
        } catch { app.message = "Purchase saved but not confirmed yet. It will retry." }
    }
}

struct PerksSection: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var store: StoreModel
    @State private var code = ""

    var body: some View {
        Section("Perks") {
            if let a = model.account {
                LabeledContent("Career level", value: "\(a.level)")
                if a.friend || a.plus { LabeledContent("Status", value: a.friend ? "Friend, all perks" : "Plus, all perks") }
                ForEach(a.perks) { p in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.name)
                            Text(p.unlocked ? "Unlocked" : "Unlocks at career level \(p.level)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: p.unlocked ? "checkmark.seal.fill" : "lock")
                            .foregroundStyle(p.unlocked ? Theme.accent : Color.secondary)
                    }
                }
            }
            Text("Every perk can be earned by playing. Career level grows with the XP you earn in every game.")
                .font(.footnote).foregroundStyle(.secondary)
            if let p = store.plus, !(model.account?.plus ?? false), !(model.account?.friend ?? false) {
                Button("Unlock everything now for \(p.displayPrice)") { Task { await store.buy() } }.disabled(store.busy)
            }
            Button("Restore purchases") { Task { await store.restore() } }
            HStack {
                TextField("Friend code", text: $code).textInputAutocapitalization(.characters).autocorrectionDisabled()
                Button("Redeem") { Task { await model.redeem(code); code = "" } }.disabled(code.isEmpty)
            }
        }
    }
}
