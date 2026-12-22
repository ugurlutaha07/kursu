import Foundation

/// YouTube sayfalarının içindeki JSON'u okur. Ağ erişimi yok.
public enum PageParser {
    typealias Object = [String: Any]

    /// `name = {...}` ya da `"name":{...}` biçimindeki nesneyi bulur.
    static func object(_ name: String, in page: Data) -> Data? {
        var from = page.startIndex
        while let r = page.range(of: Data(name.utf8), in: from..<page.endIndex) {
            var i = r.upperBound
            while i < page.endIndex, [0x20, 0x22, 0x3A, 0x3D, 0x5D].contains(page[i]) { i += 1 }   // boşluk " : = ]
            if i < page.endIndex, page[i] == 0x7B, let end = closing(of: i, in: page) { return page[i...end] }
            from = r.upperBound
        }
        return nil
    }
    private static func closing(of start: Int, in page: Data) -> Int? {
        page.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
            let base = page.startIndex; var i = start - base, depth = 0, quoted = false
            while i < b.count {
                let c = b[i]
                if quoted { if c == 0x5C { i += 1 } else if c == 0x22 { quoted = false } }
                else if c == 0x22 { quoted = true } else if c == 0x7B { depth += 1 }
                else if c == 0x7D { depth -= 1; if depth == 0 { return i + base } }
                i += 1
            }
            return nil
        }
    }

    // Shorts, reklam kartı, kanal kartı ve "bunlar da ilgini çekebilir" rafları bilerek alınmaz.
    private static let skipped: Set = ["adSlotRenderer", "searchPyvRenderer", "reelShelfRenderer", "gridShelfViewModel", "shortsLockupViewModel", "horizontalCardListRenderer", "shelfRenderer", "topbar", "desktopTopbarRenderer"]

    static func items(in root: Any?) -> (items: [Item], token: String?) {
        var out: [Item] = [], seen = Set<String>(), token: String?
        func add(_ i: Item?) { if let i, seen.insert(i.id).inserted { out.append(i) } }
        func walk(_ v: Any?) {
            if let a = v as? [Any] { a.forEach(walk) }
            guard let o = v as? Object else { return }
            for (k, x) in o {
                if skipped.contains(k) { continue }
                switch k {
                case "videoRenderer", "playlistVideoRenderer", "gridVideoRenderer": add(video(x as? Object ?? [:]))
                case "lockupViewModel": add(lockup(x as? Object ?? [:]))
                case "continuationItemRenderer": if let c = first("continuationCommand", x) as? Object { token = c["token"] as? String ?? token }
                default: walk(x)
                }
            }
        }
        walk(root)
        return (out, token)
    }

    private static func video(_ v: Object) -> Item? {
        guard let id = v["videoId"] as? String, isVideoID(id), v["upcomingEventData"] == nil else { return nil }
        let owner = v["ownerText"] ?? v["longBylineText"] ?? v["shortBylineText"]
        return Item(id: id, title: text(v["title"]), channel: text(owner), channelID: channelID(owner), seconds: seconds(text(v["lengthText"])), views: views(text(v["viewCountText"])), age: text(v["publishedTimeText"]))
    }
    private static func lockup(_ l: Object) -> Item? {
        guard let type = l["contentType"] as? String, let id = l["contentId"] as? String,
              let meta = (l["metadata"] as? Object)?["lockupMetadataViewModel"] as? Object else { return nil }
        let title = text(meta["title"]); guard !title.isEmpty else { return nil }
        let rows = (((meta["metadata"] as? Object)?["contentMetadataViewModel"] as? Object)?["metadataRows"] as? [Object] ?? []).map { row in
            (row["metadataParts"] as? [Object] ?? []).map { ($0["accessibilityLabel"] as? String) ?? text($0["text"]) }.filter { !$0.isEmpty }
        }.filter { !$0.isEmpty }
        let badges = all("thumbnailBadgeViewModel", l["contentImage"]).map { text(($0 as? Object)?["text"]) }
        if ["PLAYLIST", "COURSE", "PODCAST"].contains(where: { type.hasSuffix("_" + $0) }) {
            guard isListID(id) else { return nil }
            let cover = strings(l["contentImage"]).lazy.compactMap { s in s.range(of: "/vi/").map { String(s[$0.upperBound...].prefix(11)) } }.first(where: isVideoID)
            let count = badges.lazy.compactMap { Int($0.filter(\.isNumber)) }.first ?? 0
            return Item(kind: .list, id: id, title: title, channel: rows.first?.first ?? "", channelID: channelID(meta), coverID: cover ?? "", count: count, isCourse: type.hasSuffix("_COURSE"))
        }
        guard type.hasSuffix("_VIDEO"), isVideoID(id) else { return nil }
        let label = (first("a11yLabel", meta) as? String).flatMap { $0.contains(": ") ? $0.components(separatedBy: ": ").dropFirst().joined(separator: ": ") : nil }
        let info = rows.last ?? [], seen = info.first { views($0) > 0 }
        return Item(id: id, title: title, channel: rows.count > 1 ? rows[0][0] : label ?? "", channelID: channelID(meta), seconds: badges.lazy.map(seconds).first { $0 > 0 } ?? 0, views: seen.map(views) ?? 0, age: info.last { $0 != seen } ?? "")
    }

    static func first(_ key: String, _ v: Any?) -> Any? {
        if let o = v as? Object { if let x = o[key] { return x }; for x in o.values { if let r = first(key, x) { return r } } }
        if let a = v as? [Any] { for x in a { if let r = first(key, x) { return r } } }
        return nil
    }
    static func all(_ key: String, _ v: Any?) -> [Any] {
        if let o = v as? Object { return o.flatMap { $0.key == key ? [$0.value] : all(key, $0.value) } }
        return (v as? [Any])?.flatMap { all(key, $0) } ?? []
    }
    private static func strings(_ v: Any?) -> [String] {
        if let s = v as? String { return [s] }
        if let o = v as? Object { return o.values.flatMap(strings) }
        return (v as? [Any])?.flatMap(strings) ?? []
    }
    private static func channelID(_ v: Any?) -> String { all("browseId", v).lazy.compactMap { $0 as? String }.first { $0.hasPrefix("UC") } ?? "" }
    static func text(_ v: Any?) -> String {
        if let s = v as? String { return s }
        guard let o = v as? Object else { return "" }
        return o["simpleText"] as? String ?? o["content"] as? String ?? (o["runs"] as? [Object])?.compactMap { $0["text"] as? String }.joined() ?? ""
    }
    static func seconds(_ s: String) -> Int {
        let p = s.split(separator: ":").map { Int($0) }
        return p.count > 1 && !p.contains(nil) ? p.reduce(0) { $0 * 60 + $1! } : 0
    }
    /// "1.634.640 görüntüleme", "1,3 milyon görüntüleme", "245 B görüntüleme", "2.1M views"
    static func views(_ s: String) -> Int {
        let l = s.lowercased(); guard l.contains("görüntüleme") || l.contains("view") else { return 0 }
        guard let r = l.range(of: #"\d[\d.,]*"#, options: .regularExpression) else { return 0 }
        let number = String(l[r]), unit = l[r.upperBound...].trimmingCharacters(in: .whitespaces)
        let scale: Double = ["milyar", "mr", "billion"].contains(where: unit.hasPrefix) || (unit.hasPrefix("b") && l.contains("view")) ? 1e9 : ["milyon", "mn", "million", "m"].contains(where: unit.hasPrefix) ? 1e6 : ["bin", "b", "thousand", "k"].contains(where: unit.hasPrefix) ? 1e3 : 1
        if scale == 1 { return Int(number.filter(\.isNumber)) ?? 0 }
        return Int((Double(number.replacingOccurrences(of: ",", with: ".")) ?? 0) * scale)
    }

    static func isVideoID(_ s: String) -> Bool { s.range(of: #"^[\w-]{11}$"#, options: .regularExpression) != nil }
    static func isListID(_ s: String) -> Bool { s.range(of: #"^[\w-]{12,64}$"#, options: .regularExpression) != nil }

    /// Arama kutusuna yapıştırılan bağlantıyı tanır.
    public static func link(_ s: String) -> (kind: Item.Kind, id: String)? {
        let s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.contains(" "), let u = URLComponents(string: s.hasPrefix("http") ? s : "https://" + s), var host = u.host?.lowercased() else { return nil }
        for p in ["www.", "m.", "music."] where host.hasPrefix(p) { host.removeFirst(p.count) }
        guard ["youtube.com", "youtu.be", "youtube-nocookie.com"].contains(host) else { return nil }
        let query = { (n: String) in u.queryItems?.first { $0.name == n }?.value }, path = u.path.split(separator: "/").map(String.init)
        let id = host == "youtu.be" ? path.first : query("v") ?? (path.count > 1 && ["embed", "live", "shorts"].contains(path[0]) ? path[1] : nil)
        if let id, isVideoID(id) { return (.video, id) }
        if let l = query("list"), isListID(l) { return (.list, l) }
        return nil
    }
}
