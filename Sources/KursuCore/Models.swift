import Foundation

public enum Language: String, Codable, Sendable, CaseIterable { case tr, en }

public struct Item: Codable, Hashable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable { case video, list }
    public var kind: Kind
    public var id, title, channel, channelID: String
    public var seconds = 0
    public var views = 0
    public var age = ""
    public var coverID: String
    public var count = 0
    public var isCourse = false

    public init(kind: Kind = .video, id: String, title: String, channel: String = "", channelID: String = "", seconds: Int = 0, views: Int = 0, age: String = "", coverID: String? = nil, count: Int = 0, isCourse: Bool = false) {
        (self.kind, self.id, self.title, self.channel, self.channelID, self.seconds) = (kind, id, title, channel, channelID, seconds)
        (self.views, self.age, self.coverID, self.count, self.isCourse) = (views, age, coverID ?? id, count, isCourse)
    }
    public var url: URL { URL(string: kind == .list ? "https://www.youtube.com/playlist?list=\(id)" : "https://www.youtube.com/watch?v=\(id)")! }
}

public enum Category: Hashable, Sendable { case unasked, unknown, named(String) }

public struct Verdict: Codable, Hashable, Sendable {
    public enum Reason: String, Codable, Sendable { case allowed, hidden, blocked, trusted, title, course, category, unknown }
    public let passes: Bool, reason: Reason, category: String?
    public init(_ passes: Bool, _ reason: Reason, _ category: String? = nil) { (self.passes, self.reason, self.category) = (passes, reason, category) }
}

public struct Page: Sendable {
    public var title = ""
    public var items: [Item]
    public var next: Continuation?
    public init(title: String = "", items: [Item], next: Continuation? = nil) { (self.title, self.items, self.next) = (title, items, next) }
}
/// Sayfanın devamını istemek için gereken bilgi.
public struct Continuation: Sendable { let endpoint: String, token: String, context: Data }

public enum YouTubeError: Error, Equatable, Sendable { case network, consent, verify, format }
