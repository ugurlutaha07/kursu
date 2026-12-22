import KursuCore
import SwiftUI
import UniformTypeIdentifiers
import WebKit

enum Section: Hashable { case explore, progress, reviews, liked, later, lists, channels, finished, notes, collection(UUID) }
enum Route: Hashable { case topic(String), sub(String), search(String), list(Item), channel(Library.Channel), watch }

/// Uygulamanın durumu: gezinme, kayıt ve listeler.
@MainActor @Observable final class AppModel {
    static let shared = AppModel()

    var library: Library { didSet { scheduleSave() } }
    var section: Section? = .explore { didSet { if section != oldValue { path = [] } } }
    var path: [Route] = []
    var searching = false { didSet { if !searching { pick = nil; typed = nil } } }
    /// Arama önerilerinde klavyeyle seçilen satır ve seçimden önce yazılan metin
    var pick: Int? { didSet { if pick == nil { typed = nil } } }
    var typed: String?
    var hints: [(text: String, icon: String)] {
        let text = typed ?? query, q = EducationFilter.normalize(text)
        if text.isEmpty { return (library.searches ?? []).prefix(8).map { ($0, "history") } }
        guard q.count > 1 else { return [] }
        return Array(Topic.tree.flatMap { $0.subs(lang) }.filter { EducationFilter.normalize($0.name(lang)).contains(q) }.prefix(6)).map { ($0.name(lang), $0.symbol) }
    }
    func show(_ s: Section) { path = []; section = s }
    var query = ""
    var choosingTopics = false
    var welcoming = false
    var showingAbout = false
    private(set) var signedIn = false
    var toast: Toast?
    var webTask: WebTask?
    var renaming: UUID?
    var noteFocus = 0
    var showSide = true

    let player = PlayerController()
    let client: YouTubeClient
    let filter = EducationFilter()
    @ObservationIgnored private var feeds: [Feed.Source: Feed] = [:]
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var accountKnown = false
    @ObservationIgnored private let file: URL
    @ObservationIgnored let cacheFolder: URL

    struct Toast: Equatable { let id = UUID(); let text: String; var undo: (@MainActor () -> Void)?; static func == (a: Self, b: Self) -> Bool { a.id == b.id } }
    enum WebTask: String, Identifiable { case signIn, check; var id: String { rawValue } }

    private init() {
        let fm = FileManager.default, custom = ProcessInfo.processInfo.environment["KURSU_DATA"].map { URL(fileURLWithPath: $0) }
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0], id = "io.github.ugurlutaha07.kursu"
        let folder = custom ?? support.appendingPathComponent(id)
        cacheFolder = custom ?? fm.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent(id)
        for u in [folder, cacheFolder] { try? fm.createDirectory(at: u, withIntermediateDirectories: true) }
        file = folder.appendingPathComponent("kitaplik.json")
        library = Self.load(file, old: custom == nil ? support.appendingPathComponent("Kürsü/kayit.json") : nil)
        client = YouTubeClient(userAgent: PlayerController.userAgent, cacheFolder: cacheFolder)
        player.onProgress = { [weak self] item, time, duration, ended in self?.library.record(item, time: time, duration: duration, ended: ended) }
        player.onWatched = { [weak self] in self?.library.addWatched($0) }
        player.onRefused = { [weak self] in if let c = self?.client { Task { await c.rest() } } }
        player.rate = library.preferences.rate
    }
    private static func load(_ file: URL, old: URL?) -> Library {
        if let d = try? Data(contentsOf: file) {
            if let l = try? JSONDecoder().decode(Library.self, from: d) { return l }
            // Okunamayan kaydın üstüne yazma, kenara al
            try? FileManager.default.moveItem(at: file, to: file.deletingLastPathComponent().appendingPathComponent("kitaplik-okunamadi-\(Int(Date.now.timeIntervalSince1970)).json"))
        } else if let old, let d = try? Data(contentsOf: old), let l = Library(electron: d) { return l }
        var l = Library()
        l.preferences.language = Locale.current.region?.identifier == "TR" || Locale.preferredLanguages.first?.hasPrefix("tr") == true ? .tr : .en
        return l
    }
    var lang: Language { library.preferences.language }

    // MARK: Kayıt
    private func scheduleSave() {
        guard saveTask == nil else { return }
        saveTask = Task { try? await Task.sleep(for: .seconds(1)); saveTask = nil; saveInBackground() }
    }
    /// Olağan kayıt ana iş parçacığını bekletmez, video oynarken takılma olmaz.
    private func saveInBackground() { let l = library, f = file; Task.detached(priority: .utility) { try? JSONEncoder().encode(l).write(to: f, options: .atomic) } }
    func saveNow() { try? JSONEncoder().encode(library).write(to: file, options: .atomic) }
    func applyTheme() { NSApp.appearance = switch library.preferences.theme { case "light": NSAppearance(named: .aqua); case "dark": NSAppearance(named: .darkAqua); default: nil } }

    // MARK: Gezinme
    func open(_ item: Item, in queue: PlayerController.Queue? = nil) {
        if item.kind == .list { path.append(.list(item)) } else { play(item, in: queue) }
    }
    func play(_ item: Item, in queue: PlayerController.Queue? = nil, at time: Double? = nil) {
        if library.preferences.inBrowser == true { NSWorkspace.shared.open(item.url); return }
        let p = library.progress[item.id]
        player.play(item, at: time ?? (p?.done == false ? p!.time : 0), queue: queue, lang: lang)
        if path.last != .watch { path.append(.watch) }
    }
    func showPlayer() { if path.last != .watch { path.append(.watch) } }
    func back() { if !path.isEmpty { path.removeLast() } }
    func writeNote() { showPlayer(); showSide = true; noteFocus += 1 }
    func search(_ text: String) {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines); guard !q.isEmpty else { return }
        if let l = PageParser.link(q) { query = ""; return openLink(l) }
        let name = EducationFilter.normalize(q)
        if let s = Topic.tree.flatMap({ $0.subs(lang) }).first(where: { EducationFilter.normalize($0.name(lang)) == name }) { query = ""; push(.sub(s.id)); return }
        library.addSearch(q); push(.search(q))
    }
    private func push(_ r: Route) { if path.last == r { return }; if case .search = path.last, case .search = r { path.removeLast() }; path.append(r) }
    /// Yapıştırılan bağlantı da aynı süzgeçten geçer.
    private func openLink(_ link: (kind: Item.Kind, id: String)) {
        if link.kind == .list { return path.append(.list(Item(kind: .list, id: link.id, title: "", coverID: ""))) }
        Task {
            do {
                let (item, category) = try await client.video(link.id, lang: lang), v = filter.judge(item, category: category, rules: library.rules)
                if v?.passes == true { play(item) }
                else { say(L("Bu video eğitim içeriği görünmüyor", "This video does not look educational"), action: { [self] in library.allowed.append(item.id); play(item) }) }
            } catch { failed(error as? YouTubeError ?? .network) }
        }
    }
    func failed(_ e: YouTubeError) { if e == .consent || e == .verify { webTask = .check } else { say(e.message.title) } }
    func say(_ text: String, action: (@MainActor () -> Void)? = nil) { toast = Toast(text: text, undo: action) }

    func surprise() { if let s = Topic.tree.flatMap({ $0.subs(lang) }).randomElement() { path.append(.sub(s.id)) } }

    // MARK: Hesap
    /// Yalnızca oturum çerezinin varlığına bakılır; içeriği okunmaz, bir yere gönderilmez.
    func checkAccount() async {
        let on = await WKWebsiteDataStore.default().httpCookieStore.allCookies().contains { $0.name == "SAPISID" && $0.domain.hasSuffix("youtube.com") }
        guard on != signedIn else { return }
        let first = !accountKnown; accountKnown = true; signedIn = on
        if !first { player.accountChanged(lang: lang) }
    }
    func signOut() async {
        player.close(); await WKWebsiteDataStore.default().removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast); signedIn = false
        say(L("Çıkış yapıldı", "Signed out"))
    }
    func start() async { await checkAccount(); accountKnown = true; if library.preferences.welcomed != true { welcoming = true } }

    // MARK: Yedek
    func exportLibrary() {
        let p = NSSavePanel(); p.nameFieldStringValue = "Kürsü yedeği.json"; p.allowedContentTypes = [.json]
        guard p.runModal() == .OK, let u = p.url else { return }
        do { try JSONEncoder().encode(library).write(to: u, options: .atomic); say(L("Yedek kaydedildi", "Backup saved")) } catch { say(L("Yedek kaydedilemedi", "Backup could not be saved")) }
    }
    func importLibrary() {
        let p = NSOpenPanel(); p.allowedContentTypes = [.json]
        guard p.runModal() == .OK, let u = p.url else { return }
        guard let d = try? Data(contentsOf: u), let l = try? JSONDecoder().decode(Library.self, from: d) else { return say(L("Bu dosya bir Kürsü yedeği değil", "This file is not a Kürsü backup")) }
        let old = library; section = .explore; library = l; applyTheme(); dropFeeds()
        say(L("Kitaplık yedekten yüklendi", "Library restored")) { [self] in library = old; applyTheme(); dropFeeds() }
    }

    // MARK: Listeler
    func feed(_ s: Feed.Source) -> Feed {
        if let f = feeds[s] { return f }
        if feeds.count > 60 { feeds.removeAll() }
        let f = Feed(s, model: self); feeds[s] = f; return f
    }
    func reload() { NotificationCenter.default.post(name: .reloadFeeds, object: nil) }
    func dropFeeds() { feeds.removeAll() }
    private func rulesChanged() { let r = library.rules; feeds.values.forEach { $0.apply(r) } }

    // MARK: Kitaplık
    func isLiked(_ i: Item) -> Bool { library.liked.contains { $0.id == i.id } }
    func isLater(_ i: Item) -> Bool { (i.kind == .list ? library.lists : library.later).contains { $0.id == i.id } }
    func toggleLike(_ i: Item) { say(Library.toggle(i, in: &library.liked) ? L("Beğenilenlere eklendi", "Added to Liked") : L("Beğeni kaldırıldı", "Like removed")) }
    func toggleLater(_ i: Item) {
        let on = i.kind == .list ? Library.toggle(i, in: &library.lists) : Library.toggle(i, in: &library.later)
        say(on ? (i.kind == .list ? L("Listelerine eklendi", "Added to your playlists") : L("Sonra izlenecek", "Added to Watch Later")) : L("Kaldırıldı", "Removed"))
    }
    func add(_ i: Item, to c: Library.Collection) { say(library.add(i, to: c.id) ? L("\(c.name) koleksiyonuna eklendi", "Added to \(c.name)") : L("Zaten \(c.name) içinde", "Already in \(c.name)")) }
    func newCollection(with items: [Item] = [], name: String? = nil) {
        let c = Library.Collection(name: name ?? L("Yeni koleksiyon", "New Collection"), items: items)
        library.collections.append(c)
        if name == nil { renaming = c.id } else { say(L("\(c.name) koleksiyonu oluşturuldu", "\(c.name) created")) }
        if items.isEmpty { section = .collection(c.id) }
    }
    func delete(_ c: Library.Collection) {
        guard let k = library.collections.firstIndex(where: { $0.id == c.id }) else { return }
        let removed = library.collections.remove(at: k)
        if section == .collection(c.id) { section = .explore }
        say(L("\(c.name) silindi", "\(c.name) deleted")) { [self] in library.collections.insert(removed, at: min(k, library.collections.count)) }
    }
    func toggleTopic(_ id: String) { if let k = library.topics.firstIndex(of: id) { library.topics.remove(at: k) } else { library.topics.append(id) } }
    func isFollowed(_ c: Library.Channel) -> Bool { library.channels.contains { $0.id == c.id } }
    func toggleFollow(_ c: Library.Channel) { if isFollowed(c) { library.channels.removeAll { $0.id == c.id } } else { library.channels.append(c) } }
    func trust(_ c: Library.Channel) { library.blocked.removeAll { $0.id == c.id }; if !library.trusted.contains(c) { library.trusted.append(c) }; rulesChanged(); say(L("Kanala her zaman izin verilecek", "Channel will always be allowed")) }
    func block(_ c: Library.Channel) {
        let old = library; library.trusted.removeAll { $0.id == c.id }; library.channels.removeAll { $0.id == c.id }; library.blocked.append(c); rulesChanged()
        say(L("\(c.name) gizlendi", "\(c.name) hidden")) { [self] in library.trusted = old.trusted; library.channels = old.channels; library.blocked = old.blocked; dropFeeds(); reload() }
    }
    func hide(_ i: Item) {
        library.hidden.append(i); rulesChanged()
        say(L("Bir daha gösterilmeyecek", "It will not be shown again")) { [self] in library.hidden.removeAll { $0.id == i.id }; feeds.values.forEach { $0.restore(i.id) } }
    }
    func allow(_ i: Item) { library.allowed.append(i.id); rulesChanged() }
}

extension Notification.Name { static let reloadFeeds = Notification.Name("reloadFeeds") }
extension Item { var channelRef: Library.Channel? { channelID.isEmpty ? nil : .init(id: channelID, name: channel) } }

/// Arayüz metni: seçili dile göre biri döner.
@MainActor func L(_ tr: String, _ en: String) -> String { AppModel.shared.lang == .tr ? tr : en }

extension YouTubeError {
    @MainActor var message: (title: String, text: String) {
        switch self {
        case .network: (L("YouTube'a ulaşılamadı", "Could not reach YouTube"), L("İnternet bağlantını kontrol edip yeniden dene.", "Check your internet connection and try again."))
        case .consent: (L("YouTube çerez seçimini soruyor", "YouTube is asking about cookies"), L("YouTube'un kendi sayfasında bir kez seçim yapman gerekiyor.", "You need to choose once on YouTube's own page."))
        case .verify: (L("YouTube doğrulama istiyor", "YouTube wants a verification"), L("YouTube'un kendi sayfasında doğrulamayı tamamla.", "Complete it on YouTube's own page."))
        case .format: (L("Bu sayfa okunamadı", "This page could not be read"), L("İçerik kaldırılmış olabilir ya da YouTube sayfa düzenini değiştirmiş olabilir.", "It may have been removed, or YouTube may have changed its layout."))
        }
    }
}
