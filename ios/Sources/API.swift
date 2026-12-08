import SwiftUI
import MapKit
import CoreLocation

enum API {
    static var installId = ""
    static func call<T: Decodable>(base: String, token: String?, method: String, path: String, body: [String: Any]?) async throws -> T {
        let root = base.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: root + path) else { throw APIError(message: "Invalid server address") }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 10
        req.setValue(installId, forHTTPHeaderField: "X-Install-Id")
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if code >= 400 {
            let msg = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
            throw APIError(message: msg ?? "Request failed (\(code))", code: code)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
