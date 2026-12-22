import Foundation
import KursuCore
import Observation

/// Bir ekranın video listesi. Sonuçlar gelir gelmez gösterilir, belirsiz olanların kategorisi arkada sorulur.
@MainActor @Observable final class Feed {
    enum Source: Hashable {
        case search(String), popular(String), lists(String), fresh(String)     // alt konu
        case topicPopular(String), topicLists(String)                          // dalın tamamı
        case channel(Library.Channel), playlist(String), channels([Library.Channel])
    }
    enum Phase: Equatable { case idle, loading, ready, failed(YouTubeError) }
    struct Row: Identifiable { let item: Item; var verdict: Verdict?; var id: String { item.id } }

    let source: Source
    private(set) var rows: [Row] = []
    private(set) var phase = Phase.idle
    private(set) var title = ""
    private(set) var busy = false
    private(set) var passed: [Item] = []
    private(set) var rejected: [Row] = []
    private(set) var checking = 0
    var hasMore: Bool { next != nil }
    @ObservationIgnored private var next: Continuation?
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private unowned let model: AppModel

    init(_ s: Source, model: AppModel) { source = s; self.model = model }

    func load(force: Bool = false) {
        guard force || phase == .idle || { if case .failed = phase { true } else { false } }() else { return }
        work?.cancel()
        if !force, let saved = readCache() { rows = saved.map { Row(item: $0, verdict: .init(true, .category)) }; phase = .ready; return refresh() }
        phase = .loading; if force { rows = []; refresh() }
        work = Task { await run { try await self.fetch() } }
    }
    func more() {
        guard let c = next, !busy else { return }
        busy = true
        work = Task { await run { try await self.model.client.more(c) }; busy = false }
    }
    private func run(_ job: () async throws -> Page) async {
        do {
            let page = try await job(); try Task.checkCancellation()
            if !page.title.isEmpty { title = page.title }
            next = page.next
            var seen = Set(rows.map(\.id)); let rules = model.library.rules, fresh = page.items.filter { seen.insert($0.id).inserted }
            rows += fresh.map { Row(item: $0, verdict: judges ? first($0, rules) : .init(true, .allowed)) }
            phase = .ready; refresh()
            try await check(rows.filter { $0.verdict == nil }.map(\.item))
            writeCache()
        } catch is CancellationError {} catch {
            let e = error as? YouTubeError ?? .network
            if rows.isEmpty { phase = .failed(e) } else { settle(); model.failed(e) }
        }
    }
    /// Konu listeleri zaten öğretici aramalardan gelir; açıkça uymayanlar elenir, gerisi için YouTube'a tek tek sorulmaz.
    private func first(_ i: Item, _ rules: EducationFilter.Rules) -> Verdict? {
        let v = model.filter.judge(i, category: .unasked, rules: rules)
        if v != nil || rules.strict { return v }
        if model.filter.signals(i.title).soft { return .init(false, .title) }
        return switch source { case .search, .channel, .channels, .playlist: nil; default: .init(true, .category) }
    }
    private var judges: Bool { if case .playlist = source { false } else { true } }

    private func fetch() async throws -> Page {
        let c = model.client, lang = model.lang
        switch source {
        case .search(let q): return try await c.search(q, lang: lang)
        case .popular(let id):
            guard let q = Topic.find(sub: id)?.sub.query(lang) else { throw YouTubeError.format }
            async let a = c.search(q, scope: .videos, lang: lang), b = c.search(q, scope: .popular, lang: lang)
            let (related, popular) = try await (a, b)
            return Page(items: TopicRanker.popular(related: related.items, popular: popular.items, query: q), next: related.next)
        case .lists(let id), .fresh(let id):
            guard let q = Topic.find(sub: id)?.sub.query(lang) else { throw YouTubeError.format }
            if case .lists = source { return try await c.search(q, scope: .lists, lang: lang) }
            return try await c.search(q, scope: .thisYear, lang: lang)
        case .topicPopular(let id), .topicLists(let id):
            guard let t = Topic.tree.first(where: { $0.id == id }) else { throw YouTubeError.format }
            var lists = false; if case .topicLists = source { lists = true }
            let queries = t.subs(lang).prefix(6).map { $0.query(lang) }
            let parts = try await Self.each(queries) { [lists] in try await c.search($0, scope: lists ? .lists : .videos, lang: lang).items }
            if lists { return Page(items: (0..<3).flatMap { k in parts.compactMap { $0.count > k ? $0[k] : nil } }) }
            // Her alt konudan en çok izlenen birkaçı: tek bir konu bütün dalı kaplamasın
            return Page(items: zip(parts, queries).flatMap { TopicRanker.popular(related: $0, popular: [], query: $1).prefix(4) }.sorted { $0.views > $1.views })
        case .channel(let ch): return try await c.channel(ch.id, name: ch.name, lang: lang)
        case .playlist(let id): return try await c.playlist(id, lang: lang)
        case .channels(let l):
            let parts = try await Self.each(Array(l.prefix(12))) { try await c.channel($0.id, name: $0.name, lang: lang).items }
            return Page(items: (0..<4).flatMap { k in parts.compactMap { $0.count > k ? $0[k] : nil } })
        }
    }
    /// İşleri birlikte yürütür, sonuçları istek sırasıyla döner. Biri düşerse diğerleri yine gösterilir.
    private static func each<T: Sendable>(_ input: [T], _ job: @escaping @Sendable (T) async throws -> [Item]) async throws -> [[Item]] {
        try await withThrowingTaskGroup(of: (Int, Result<[Item], any Error>).self) { g in
            for (k, x) in input.enumerated() { g.addTask { do { return (k, .success(try await job(x))) } catch { return (k, .failure(error)) } } }
            var out = [[Item]](repeating: [], count: input.count), last: (any Error)?
            for try await (k, r) in g { switch r { case .success(let v): out[k] = v; case .failure(let e): last = e } }
            if out.allSatisfy(\.isEmpty), let last { throw last }
            return out
        }
    }

    /// Kategoriler beşerli sorulur; ekrana tek tek değil toplu yansıtılır ki liste titremesin.
    private func check(_ items: [Item]) async throws {
        guard !items.isEmpty else { return }
        let client = model.client, player = model.player; var found: [String: KursuCore.Category] = [:], shown = ContinuousClock.now
        func flush() {
            let rules = model.library.rules
            for k in rows.indices where rows[k].verdict == nil { if let c = found[rows[k].id] { rows[k].verdict = model.filter.judge(rows[k].item, category: c, rules: rules) } }
            found = [:]; shown = .now; refresh()
        }
        // Kanal başına tek soru; sayfa başına en çok 12
        var groups: [[Item]] = [], place: [String: Int] = [:]
        for i in items {
            let key = i.kind == .list || i.channelID.isEmpty ? i.id : i.channelID
            if let k = place[key] { groups[k].append(i) } else { place[key] = groups.count; groups.append([i]) }
        }
        for g in groups.dropFirst(12) { for i in g { found[i.id] = .unknown } }
        try await withThrowingTaskGroup(of: ([Item], KursuCore.Category).self) { g in
            var left = groups.prefix(12)
            @MainActor func add() async throws {
                while player.loading { try await Task.sleep(for: .milliseconds(200)) }      // önce video açılsın
                if let l = left.popFirst(), let i = l.first { g.addTask { (l, i.coverID.isEmpty ? .unknown : try await client.category(i.coverID, channel: i.kind == .list ? "" : i.channelID)) } }
            }
            for _ in 0..<4 { try await add() }
            for try await (l, c) in g { for i in l { found[i.id] = c }; try await add(); if shown.duration(to: .now) > .milliseconds(350) { flush() } }
        }
        flush()
    }
    private func settle() { for k in rows.indices where rows[k].verdict == nil { rows[k].verdict = model.filter.judge(rows[k].item, category: .unknown) }; refresh() }
    private func refresh() {
        passed = rows.lazy.filter { $0.verdict?.passes == true }.map(\.item)
        rejected = rows.filter { $0.verdict?.passes == false }; checking = rows.count - passed.count - rejected.count
    }
    /// Kullanıcı bir kanalı ya da videoyu gizlediğinde açık listeler de hemen uyar.
    func apply(_ rules: EducationFilter.Rules) {
        guard judges else { return }
        for k in rows.indices { if let v = model.filter.judge(rows[k].item, category: .unasked, rules: rules), [.hidden, .blocked, .allowed, .trusted].contains(v.reason) { rows[k].verdict = v } }
        refresh(); writeCache()
    }
    func restore(_ id: String) { if let k = rows.firstIndex(where: { $0.id == id }) { rows[k].verdict = .init(true, .allowed); refresh() } }

    // MARK: Konu listeleri bir gün saklanır, dal açılır açılmaz görünür
    private var cacheFile: URL? {
        let name: String? = switch source { case .popular(let s): "populer-\(s)"; case .lists(let s): "liste-\(s)"; case .fresh(let s): "yeni-\(s)"; case .topicPopular(let s): "dal-populer-\(s)"; case .topicLists(let s): "dal-liste-\(s)"; default: nil }
        return name.map { model.cacheFolder.appendingPathComponent("konu-\(model.lang.rawValue)-\(model.library.preferences.strict ? "siki" : "dengeli")-\($0).json") }
    }
    private func readCache() -> [Item]? {
        guard let f = cacheFile, let at = try? f.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, at.timeIntervalSinceNow > -86400,
              let items = try? JSONDecoder().decode([Item].self, from: Data(contentsOf: f)), !items.isEmpty else { return nil }
        let r = model.library.rules
        return items.filter { !r.hidden.contains($0.id) && !r.blocked.contains($0.channelID) }
    }
    private func writeCache() { if let f = cacheFile, checking == 0, !passed.isEmpty { try? JSONEncoder().encode(passed).write(to: f, options: .atomic) } }
}
