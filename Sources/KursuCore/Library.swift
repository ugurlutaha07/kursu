import Foundation

/// Kullanıcının bütün kaydı. Yalnızca bu bilgisayarda durur.
public struct Library: Codable, Sendable, Equatable {
    public struct Progress: Codable, Sendable, Equatable { public var item: Item, time, duration: Double, at: Date, done: Bool }
    public struct Note: Codable, Sendable, Identifiable, Equatable { public var id = UUID(); public var time: Int, text: String; public var at = Date.now }
    public struct Notebook: Codable, Sendable, Equatable { public var item: Item, notes: [Note] }
    public struct Collection: Codable, Sendable, Identifiable, Hashable {
        public var id = UUID(); public var name: String; public var icon = "folder"; public var items: [Item] = []
        public init(name: String, icon: String = "folder", items: [Item] = []) { (self.name, self.icon, self.items) = (name, icon, items) }
    }
    /// Bitirilen dersi hatırlamak için artan aralıklarla yeniden gösterme
    public struct Review: Codable, Sendable, Equatable { public var item: Item; public var step = 0; public var due: Date }
    public static let reviewDays = [1, 7, 30]
    public struct Channel: Codable, Sendable, Identifiable, Hashable { public var id, name: String; public init(id: String, name: String) { (self.id, self.name) = (id, name) } }
    public struct Preferences: Codable, Sendable, Equatable { public var language = Language.tr, theme = "system", strict = false, covers = true, rate = 1.0
        // Sonradan eklenenler isteğe bağlıdır ki eski kayıtlar okunabilsin
        public var welcomed: Bool?, inBrowser: Bool?
    }

    public var preferences = Preferences()
    public var liked: [Item] = [], later: [Item] = [], lists: [Item] = []
    public var collections: [Collection] = []
    public var progress: [String: Progress] = [:]
    public var notebooks: [String: Notebook] = [:]
    public var topics: [String] = [], channels: [Channel] = []
    public var allowed: [String] = [], hidden: [Item] = [], trusted: [Channel] = [], blocked: [Channel] = []
    public var reviews: [String: Review] = [:]
    public var watched: [String: Double] = [:]             // gün → saniye

    public var searches: [String]?                         // son aramalar, yeniden eskiye

    public init() {}

    public mutating func addSearch(_ q: String) { searches = Array(([q] + (searches ?? []).filter { $0 != q }).prefix(12)) }

    // MARK: İzleme
    /// Dersi bitmiş saymak için sonuna 30 saniye (kısa videolarda yüzde 5) kalmış olması yeter.
    public mutating func record(_ item: Item, time: Double, duration: Double, ended: Bool = false, now: Date = .now) {
        guard duration > 0 else { return }
        var i = item; i.seconds = Int(duration)
        let finished = ended || duration - time < min(30, duration * 0.05)
        progress[item.id] = Progress(item: i, time: time, duration: duration, at: now, done: finished || progress[item.id]?.done == true)
    }
    public var inProgress: [Progress] { progress.values.filter { !$0.done && $0.time > 20 }.sorted { $0.at > $1.at } }
    public var finished: [Progress] { progress.values.filter(\.done).sorted { $0.at > $1.at } }
    public func fraction(_ id: String) -> Double { progress[id].map { $0.done ? 1 : $0.duration > 0 ? $0.time / $0.duration : 0 } ?? 0 }
    public static func day(_ d: Date) -> String { d.formatted(.iso8601.year().month().day().dateSeparator(.dash)) }
    public mutating func addWatched(_ seconds: Double, now: Date = .now) { watched[Self.day(now), default: 0] += seconds }
    public func watchedThisWeek(now: Date = .now, calendar: Calendar = .current) -> Double {
        (0..<7).compactMap { calendar.date(byAdding: .day, value: -$0, to: now) }.reduce(0) { $0 + (watched[Self.day($1)] ?? 0) }
    }

    // MARK: Tekrar
    public mutating func startReview(_ item: Item, now: Date = .now) { reviews[item.id] = .init(item: item, due: now + Double(Self.reviewDays[0]) * 86400) }
    /// Son aralık da geçildiyse ders tekrardan çıkar.
    public mutating func reviewed(_ id: String, now: Date = .now) {
        guard var r = reviews[id] else { return }
        r.step += 1
        if r.step >= Self.reviewDays.count { reviews[id] = nil; return }
        r.due = now + Double(Self.reviewDays[r.step]) * 86400; reviews[id] = r
    }
    /// Gün bazında bakılır: akşam bitirilen ders ertesi sabah da sırada görünür.
    public func dueReviews(now: Date = .now, calendar: Calendar = .current) -> [Review] {
        reviews.values.filter { calendar.startOfDay(for: $0.due) <= now }.sorted { $0.due < $1.due }
    }

    // MARK: Düzenleme
    @discardableResult public static func toggle(_ item: Item, in list: inout [Item]) -> Bool {
        if let k = list.firstIndex(where: { $0.id == item.id }) { list.remove(at: k); return false }
        list.insert(item, at: 0); return true
    }
    @discardableResult public mutating func add(_ item: Item, to id: UUID) -> Bool {
        guard let k = collections.firstIndex(where: { $0.id == id }), !collections[k].items.contains(where: { $0.id == item.id }) else { return false }
        collections[k].items.append(item); return true
    }
    public mutating func addNote(_ text: String, at time: Int, to item: Item) {
        notebooks[item.id, default: .init(item: item, notes: [])].notes.append(.init(time: time, text: text))
        notebooks[item.id]!.notes.sort { $0.time < $1.time }
    }
    public mutating func removeNote(_ id: UUID, from item: String) {
        notebooks[item]?.notes.removeAll { $0.id == id }
        if notebooks[item]?.notes.isEmpty == true { notebooks[item] = nil }
    }
    public var rules: EducationFilter.Rules {
        var r = EducationFilter.Rules()
        r.strict = preferences.strict; r.allowed = Set(allowed); r.hidden = Set(hidden.map(\.id)); r.trusted = Set(trusted.map(\.id)); r.blocked = Set(blocked.map(\.id))
        return r
    }
    public static func markdown(_ n: Notebook) -> String {
        "# \(n.item.title)\n\n\(n.item.channel) · \(n.item.url)\n\n" + n.notes.map { "- **[\(clock($0.time))](\(n.item.url)&t=\($0.time)s)** \($0.text.replacingOccurrences(of: "\n", with: "\n  "))\n" }.joined()
    }

    // MARK: 1.0 sürümünden aktarma
    public init?(electron data: Data) {
        struct Old: Decodable {
            struct I: Decodable { let kind: String?, id, title: String, channel, channelId: String?, seconds: Double?, cover: String?, count: Int?, course: Bool?
                var item: Item { Item(kind: kind == "list" ? .list : .video, id: id, title: title, channel: channel ?? "", channelID: channelId ?? "", seconds: Int(seconds ?? 0), coverID: cover, count: count ?? 0, isCourse: course ?? false) } }
            struct H: Decodable { let item: I, t, d, at: Double, done: Bool }
            struct N: Decodable { struct X: Decodable { let t: Double, x: String, at: Double }; let item: I, list: [X] }
            struct C: Decodable { let id, name: String }
            struct P: Decodable { let lang, theme: String?, strict, covers: Bool?, rate: Double? }
            let prefs: P, saved: [I], hist: [String: H], notes: [String: N], allowed: [String], trusted, blocked: [C]
        }
        guard let o = try? JSONDecoder().decode(Old.self, from: data) else { return nil }
        let date = { Date(timeIntervalSince1970: $0 / 1000) }
        preferences = .init(language: Language(rawValue: o.prefs.lang ?? "") ?? .tr, theme: o.prefs.theme ?? "system", strict: o.prefs.strict ?? false, covers: o.prefs.covers ?? true, rate: o.prefs.rate ?? 1)
        later = o.saved.map(\.item).filter { $0.kind == .video }; lists = o.saved.map(\.item).filter { $0.kind == .list }
        progress = o.hist.mapValues { .init(item: $0.item.item, time: $0.t, duration: $0.d, at: date($0.at), done: $0.done) }
        notebooks = o.notes.filter { !$0.value.list.isEmpty }.mapValues { n in .init(item: n.item.item, notes: n.list.map { .init(time: Int($0.t), text: $0.x, at: date($0.at)) }) }
        allowed = o.allowed; trusted = o.trusted.map { .init(id: $0.id, name: $0.name) }; blocked = o.blocked.map { .init(id: $0.id, name: $0.name) }
    }
}

public func clock(_ s: Int) -> String {
    let s = max(0, s), h = s / 3600, m = s / 60 % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, s % 60) : String(format: "%d:%02d", m, s % 60)
}
