import SwiftUI
import MapKit
import CoreLocation

@MainActor final class AppModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var server: String { didSet { UserDefaults.standard.set(server, forKey: "server") } }
    @Published var token: String? { didSet { Keychain.set("token", token) } }
    @Published var state: StateResponse?
    @Published var account: Account?
    let installId: String
    @Published var message: String?
    @Published var location: CLLocation?
    private let manager = CLLocationManager()
    private var poller: Task<Void, Never>?

    override init() {
        server = UserDefaults.standard.string(forKey: "server") ?? Config.defaultServer
        token = Keychain.get("token")
        let iid = Keychain.get("install") ?? UUID().uuidString.lowercased()
        Keychain.set("install", iid)
        installId = iid
        API.installId = iid
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
        if token != nil { startPolling() }
    }

    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        Task { @MainActor in self.location = l.last }
    }

    func request<T: Decodable>(_ method: String, _ path: String, _ body: [String: Any]? = nil) async throws -> T {
        try await API.call(base: server, token: token, method: method, path: path, body: body)
    }

    func refresh() async {
        do {
            state = try await request("GET", "/state")
            message = nil
        } catch let e as APIError where e.code == 401 {
            signOut()
        } catch {
            message = error.localizedDescription
        }
    }

    func startPolling() {
        manager.startUpdatingLocation()
        poller?.cancel()
        poller = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if let c = self.location?.coordinate {
                    _ = try? await self.request("POST", "/me/location", ["lat": c.latitude, "lng": c.longitude]) as Empty
                }
                await self.refresh()
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }
    }

    func beginLocation() { manager.startUpdatingLocation() }
    func refreshAccount() async { if let a: Account = try? await request("GET", "/account") { account = a } }
    func unlocked(_ key: String) -> Bool { account?.perks.first { $0.key == key }?.unlocked ?? false }
    func redeem(_ code: String) async { await act("POST", "/redeem", ["code": code]); await refreshAccount() }
    func leave() async { _ = try? await request("POST", "/leave") as Empty; signOut() }

    func signOut() {
        manager.stopUpdatingLocation()
        poller?.cancel()
        token = nil
        state = nil
    }

    func act(_ method: String, _ path: String, _ body: [String: Any]? = nil) async {
        do {
            let _: Empty = try await request(method, path, body)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            await refresh()
        } catch {
            message = error.localizedDescription
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }

    private func geocode(_ address: String) async -> CLLocationCoordinate2D? {
        guard !address.isEmpty else { return nil }
        return try? await CLGeocoder().geocodeAddressString(address).first?.location?.coordinate
    }

    private func finishSignIn(_ r: JoinResult, home: String) async {
        token = r.token
        if let c = await geocode(home) {
            _ = try? await request("PUT", "/me", ["home": ["lat": c.latitude, "lng": c.longitude]]) as Empty
        }
        startPolling()
    }

    func create(name: String, gameName: String, radius: Double, days: Int, startHour: Int, endHour: Int, mode: String, home: String) async {
        var center = location?.coordinate
        if center == nil { center = await geocode(home) }
        guard let center else { message = "Turn on location or enter a home address to place the zone."; return }
        let cal = Calendar.current
        var windows: [[String: Double]] = []
        for d in 0..<days {
            guard let day = cal.date(byAdding: .day, value: d, to: Date()),
                  let s = cal.date(bySettingHour: startHour, minute: 0, second: 0, of: day),
                  var e = cal.date(bySettingHour: endHour, minute: 0, second: 0, of: day) else { continue }
            if e <= s { e = e.addingTimeInterval(86400) }
            windows.append(["start": s.timeIntervalSince1970 * 1000, "end": e.timeIntervalSince1970 * 1000])
        }
        let body: [String: Any] = [
            "name": name, "gameName": gameName,
            "zone": ["lat": center.latitude, "lng": center.longitude, "radius": radius],
            "endsAt": Date().addingTimeInterval(Double(days) * 86400).timeIntervalSince1970 * 1000,
            "mode": mode, "windows": windows, "captureRange": 15, "homeRadius": 150,
        ]
        do {
            let r: JoinResult = try await request("POST", "/games", body)
            await finishSignIn(r, home: home)
        } catch { message = error.localizedDescription }
    }

    func join(name: String, code: String, home: String) async {
        do {
            let r: JoinResult = try await request("POST", "/games/\(code.uppercased())/join", ["name": name])
            await finishSignIn(r, home: home)
        } catch { message = error.localizedDescription }
    }
}
