import Foundation

/// Arama, liste, kanal ve kategori okur. İstekler bu bilgisayardan doğrudan YouTube'a gider; arada sunucu yok.
public final class YouTubeClient: Sendable {
    /// YouTube arama sayfasının kendi süzgeçleri
    public enum Scope: String, Sendable { case all = "", videos = "EgIQAQ==", lists = "EgIQAw==", popular = "CAMSBBABGAI=", thisYear = "EgQIBRAB" }

    private let session: URLSession, home = "https://www.youtube.com"
    public let cookies: HTTPCookieStorage
    private let categories: CategoryCache
    private let ration: Ration

    public init(userAgent: String, cacheFolder: URL) {
        let c = URLSessionConfiguration.default
        c.httpAdditionalHeaders = ["User-Agent": userAgent]
        c.timeoutIntervalForRequest = 20; c.urlCache = nil; c.httpMaximumConnectionsPerHost = 8
        cookies = c.httpCookieStorage ?? .shared
        session = URLSession(configuration: c)
        categories = CategoryCache(file: cacheFolder.appendingPathComponent("kategoriler.json"))
        ration = Ration(file: cacheFolder.appendingPathComponent("istekler.json"))
    }

    public func search(_ q: String, scope: Scope = .all, lang: Language) async throws -> Page {
        var query = [URLQueryItem(name: "search_query", value: q), .init(name: "hl", value: lang.rawValue)]
        if !scope.rawValue.isEmpty { query.append(.init(name: "sp", value: scope.rawValue)) }
        return try await page("/results", query, lang, "search")
    }
    public func playlist(_ id: String, lang: Language) async throws -> Page {
        var p = try await page("/playlist", [.init(name: "list", value: id), .init(name: "hl", value: lang.rawValue)], lang, "browse")
        p.items.removeAll { $0.kind != .video }
        return p
    }
    public func channel(_ id: String, name: String, lang: Language) async throws -> Page {
        var p = try await page("/channel/\(id)/videos", [.init(name: "hl", value: lang.rawValue)], lang, "browse")
        if p.title.isEmpty { p.title = name }
        for i in p.items.indices { p.items[i].channel = p.title; p.items[i].channelID = id }
        return p
    }
    public func more(_ c: Continuation) async throws -> Page {
        var r = URLRequest(url: URL(string: "\(home)/youtubei/v1/\(c.endpoint)?prettyPrint=false")!)
        r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.setValue(home, forHTTPHeaderField: "Origin")
        r.httpBody = try JSONSerialization.data(withJSONObject: ["context": JSONSerialization.jsonObject(with: c.context), "continuation": c.token])
        let found = PageParser.items(in: try? JSONSerialization.jsonObject(with: try await load(r)))
        return Page(items: found.items, next: found.token.map { Continuation(endpoint: c.endpoint, token: $0, context: c.context) })
    }
    /// Yapıştırılan bağlantının bilgileri
    public func video(_ id: String, lang: Language) async throws -> (item: Item, category: Category) {
        let html = try await load(request("/watch", [.init(name: "v", value: id), .init(name: "hl", value: lang.rawValue)], lang))
        guard let raw = PageParser.object("ytInitialPlayerResponse", in: html), let o = try? JSONSerialization.jsonObject(with: raw) as? [String: Any], let d = o["videoDetails"] as? [String: Any] else { throw YouTubeError.format }
        let s = { (k: String) in d[k] as? String ?? "" }, name = PageParser.first("category", o["microformat"]) as? String
        if let name { await categories.set(id, name) }
        return (Item(id: id, title: s("title"), channel: s("author"), channelID: s("channelId"), seconds: Int(s("lengthSeconds")) ?? 0, views: Int(s("viewCount")) ?? 0), name.map(Category.named) ?? .unknown)
    }
    /// Videonun kategorisi. Sayfanın tamamı beklenmez, bilgi görülünce indirme kesilir.
    /// Aynı kanalın videoları genelde aynı kategoridedir; bu yüzden kanal başına bir kez sorulur ve hatırlanır.
    public func category(_ id: String, channel: String = "") async throws -> Category {
        let shared = channel.isEmpty ? nil : "kanal:" + channel
        if let known = await categories.get(id) { return .named(known) }
        if let shared, let known = await categories.get(shared) { return .named(known) }
        guard await ration.take() else { return .unknown }
        let scanner = CategoryScanner(), task = session.dataTask(with: request("/watch", [.init(name: "v", value: id), .init(name: "hl", value: "en")], .en))
        let name = try await withTaskCancellationHandler { try await scanner.run(task) } onCancel: { task.cancel() }
        guard let name else { return .unknown }
        await categories.set(id, name)
        if let shared { await categories.set(shared, name) }
        return .named(name)
    }

    /// YouTube oynatmayı durdurduysa bir saat boyunca hiçbir kategori sorulmaz.
    public func rest() async { await ration.rest() }

    private func request(_ path: String, _ query: [URLQueryItem], _ lang: Language) -> URLRequest {
        var u = URLComponents(string: home + path)!; u.queryItems = query
        u.percentEncodedQuery = u.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        var r = URLRequest(url: u.url!)
        r.setValue(lang == .tr ? "tr-TR,tr;q=0.9,en;q=0.6" : "en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
        return r
    }
    static func check(_ response: URLResponse?) throws {
        guard let r = response as? HTTPURLResponse else { throw YouTubeError.network }
        if r.url?.host()?.hasPrefix("consent.") == true { throw YouTubeError.consent }
        if r.statusCode == 429 || r.url?.path().hasPrefix("/sorry") == true { throw YouTubeError.verify }
        if r.statusCode != 200 { throw YouTubeError.network }
    }
    private func load(_ r: URLRequest) async throws -> Data {
        let (data, response): (Data, URLResponse)
        do { (data, response) = try await session.data(for: r) } catch { if Task.isCancelled { throw CancellationError() }; throw YouTubeError.network }
        try Self.check(response)
        return data
    }
    private func page(_ path: String, _ query: [URLQueryItem], _ lang: Language, _ endpoint: String) async throws -> Page {
        let html = try await load(request(path, query, lang))
        guard let raw = PageParser.object("ytInitialData", in: html), let o = try? JSONSerialization.jsonObject(with: raw) as? [String: Any] else { throw YouTubeError.format }
        let found = PageParser.items(in: o["contents"]), context = PageParser.object("INNERTUBE_CONTEXT", in: html)
        let meta = o["metadata"] as? [String: Any], info = (meta?["playlistMetadataRenderer"] ?? meta?["channelMetadataRenderer"]) as? [String: Any]
        return Page(title: info?["title"] as? String ?? "", items: found.items, next: found.token.flatMap { t in context.map { Continuation(endpoint: endpoint, token: t, context: $0) } })
    }
}

/// İzleme sayfası isteklerinin saatlik payı. YouTube kısa sürede çok sayfa isteyen oturumda oynatmayı durdurur;
/// süzgeç bu sınıra yaklaşmasın diye istekler sayılır, sayaç uygulama kapanınca da korunur.
public actor Ration {
    private let limit: Int, file: URL?
    private var used: [Date], resting = Date.distantPast
    public init(limit: Int = 60, file: URL? = nil) {
        self.limit = limit; self.file = file
        used = file.flatMap { try? JSONDecoder().decode([Date].self, from: Data(contentsOf: $0)) } ?? []
    }
    public func take(now: Date = .now) -> Bool {
        used.removeAll { now.timeIntervalSince($0) > 3600 || $0 > now }
        guard now >= resting, used.count < limit else { return false }
        used.append(now); if let file { try? JSONEncoder().encode(used).write(to: file, options: .atomic) }
        return true
    }
    public func rest(now: Date = .now) { resting = now + 3600 }
}

/// Akan sayfada `"category":"..."` bilgisini arar.
final class CategoryScanner: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var tail = Data(), result: String?, done: CheckedContinuation<String?, any Error>?
    func run(_ task: URLSessionDataTask) async throws -> String? {
        try await withCheckedThrowingContinuation { c in lock.withLock { done = c }; task.delegate = self; task.resume() }
    }
    /// Bulursa `true` döner.
    func feed(_ chunk: Data) -> String? {
        tail.append(chunk)
        let key = Data(#""category":""#.utf8)
        if let r = tail.range(of: key), let end = tail[r.upperBound...].firstIndex(of: 0x22) {
            return try? JSONDecoder().decode(String.self, from: Data([0x22]) + tail[r.upperBound..<end] + Data([0x22]))
        }
        tail = Data(tail.suffix(160))
        return nil
    }
    func urlSession(_ s: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard result == nil, let found = feed(data) else { return }
        result = found; dataTask.cancel()
    }
    func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        guard let c = lock.withLock({ let c = done; done = nil; return c }) else { return }
        if let result { return c.resume(returning: result) }
        do { try YouTubeClient.check(task.response); c.resume(returning: nil) }
        catch let e as YouTubeError where e != .network { c.resume(throwing: e) } catch { c.resume(returning: nil) }
    }
}

actor CategoryCache {
    private let file: URL
    private var names: [String: String], pending: Task<Void, Never>?
    init(file: URL) { self.file = file; names = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))) ?? [:] }
    func get(_ id: String) -> String? { names[id] }
    func set(_ id: String, _ name: String) {
        if names.count > 8000 { names.keys.prefix(2000).forEach { names[$0] = nil } }
        names[id] = name; pending?.cancel()
        pending = Task { try? await Task.sleep(for: .seconds(2)); if !Task.isCancelled { try? JSONEncoder().encode(names).write(to: file, options: .atomic) } }
    }
}
