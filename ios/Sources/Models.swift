import SwiftUI
import MapKit
import CoreLocation

struct Point: Codable { var lat: Double; var lng: Double }
struct GameZone: Codable, Identifiable { var id: String; var name: String; var type: String; var lat: Double; var lng: Double; var radius: Double }
struct TargetInfo: Codable {
    var id: String; var name: String; var avatar: String; var color: String
    var level: Int; var rank: String; var bounty: Int; var shielded: Bool
    var band: String; var lastSeen: Double?
}
struct Badge: Codable, Identifiable { var name: String; var detail: String; var earned: Bool; var id: String { name } }
struct ActiveEffect: Codable, Identifiable { var key: String; var name: String; var until: Double; var id: String { key } }
struct InvItem: Codable, Identifiable { var key: String; var name: String; var count: Int; var id: String { key } }
struct Zone: Codable { var lat: Double; var lng: Double; var radius: Double }
struct ActiveWindow: Codable { var start: Double; var end: Double }
struct GameInfo: Codable {
    var code: String; var name: String; var zone: Zone; var endsAt: Double
    var windows: [ActiveWindow]; var captureRange: Double; var homeRadius: Double
    var assassinActive: Bool; var over: Bool; var winner: String?
    var mode: String; var started: Bool; var isHost: Bool; var zones: [GameZone]
}
struct Me: Codable {
    var id: String; var name: String; var avatar: String; var color: String
    var coins: Int; var xp: Int; var level: Int; var rank: String; var kills: Int
    var alive: Bool; var hidden: Bool; var home: Point?; var curLevelXp: Int; var nextLevelXp: Int
    var bounty: Int; var armor: Int; var boostReady: Bool; var target: TargetInfo?
    var badges: [Badge]; var active: [ActiveEffect]; var inventory: [InvItem]
}
struct Other: Codable, Identifiable {
    var id: String; var name: String; var avatar: String; var color: String
    var level: Int; var rank: String; var lat: Double; var lng: Double; var shielded: Bool; var bounty: Int
}
struct Quest: Codable, Identifiable { var id: String; var title: String; var reward: Int; var lat: Double; var lng: Double; var done: Bool }
struct ShopEntry: Codable, Identifiable { var key: String; var name: String; var cat: String; var cost: Int; var detail: String; var id: String { key } }
struct ChatMsg: Codable, Identifiable { var t: Double; var name: String; var text: String; var id: String { "\(t)-\(name)" } }
struct BoardRow: Codable, Identifiable { var id: String; var name: String; var level: Int; var xp: Int; var coins: Int; var kills: Int; var alive: Bool; var bounty: Int; var flair: Bool }
struct StateResponse: Codable {
    var game: GameInfo; var me: Me; var players: [Other]; var board: [BoardRow]
    var quests: [Quest]; var shop: [ShopEntry]; var chat: [ChatMsg]
}
struct JoinResult: Decodable { var code: String; var token: String }
struct Empty: Decodable {}
struct Perk: Codable, Identifiable { var key: String; var name: String; var level: Int; var unlocked: Bool; var id: String { key } }
struct Account: Codable { var plus: Bool; var friend: Bool; var xp: Int; var level: Int; var perks: [Perk] }

struct APIError: LocalizedError {
    var message: String; var code = 0
    var errorDescription: String? { message }
}
