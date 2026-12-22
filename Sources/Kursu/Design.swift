import ImageIO
import KursuCore
import SwiftUI

extension Color {
    static let brand = Color(light: 0xC2315A, dark: 0xF0819D)
    static let paper = Color(light: 0xFFFFFF, dark: 0x24262B)
    static let desk = Color(light: 0xF3F4F6, dark: 0x18191C)
    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(rgb: dark) : NSColor(rgb: light) })
    }
}
extension NSColor { convenience init(rgb: UInt32) { self.init(srgbRed: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255, blue: CGFloat(rgb & 255) / 255, alpha: 1) } }
extension Topic {
    /// Dalın zemini; üstündeki beyaz yazı okunsun diye hafif koyultulur.
    var fill: Color { Color(nsColor: NSColor(rgb: color).blended(withFraction: 0.16, of: .black)!) }
    /// Zeminde duran simgeler için, iki temada da seçilen ton
    var tone: Color { Color(nsColor: NSColor(name: nil) { [color] in $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(rgb: color).blended(withFraction: 0.45, of: .white)! : NSColor(rgb: color) }) }
}
extension Font {
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .bold).width(.condensed) }
}

@MainActor func views(_ n: Int) -> String {
    guard n > 0 else { return "" }
    let s = n.formatted(.number.notation(.compactName).precision(.significantDigits(1...3)).locale(Locale(identifier: AppModel.shared.lang.rawValue)))
    return L("\(s) izlenme", "\(s) views")
}
@MainActor func span(_ s: Double) -> String {
    let m = Int(s / 60), h = m / 60
    return h > 0 ? L("\(h) sa \(m % 60) dk", "\(h) h \(m % 60) min") : L("\(m) dk", "\(m) min")
}

/// Kapaklar bir kez, gösterileceği boyda çözülür ve bellekte tutulur; kaydırma bu yüzden akıcıdır.
actor ImageLoader {
    static let shared = ImageLoader()
    nonisolated(unsafe) private static let memory: NSCache<NSString, CGImage> = { let c = NSCache<NSString, CGImage>(); c.totalCostLimit = 96 << 20; return c }()
    private var running: [String: Task<CGImage?, Never>] = [:]
    private let session: URLSession = { let c = URLSessionConfiguration.default; c.urlCache = URLCache(memoryCapacity: 0, diskCapacity: 200 << 20); c.requestCachePolicy = .returnCacheDataElseLoad; return URLSession(configuration: c) }()

    nonisolated static func cached(_ id: String) -> CGImage? { memory.object(forKey: id as NSString) }
    func image(_ id: String) async -> CGImage? {
        if let i = Self.cached(id) { return i }
        if let t = running[id] { return await t.value }
        let t = Task.detached(priority: .userInitiated) { [session] () -> CGImage? in
            guard let (d, r) = try? await session.data(from: URL(string: "https://i.ytimg.com/vi/\(id)/hqdefault.jpg")!), (r as? HTTPURLResponse)?.statusCode == 200, let s = CGImageSourceCreateWithData(d as CFData, nil) else { return nil }
            return CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: 480] as CFDictionary)
        }
        running[id] = t; let i = await t.value; running[id] = nil
        if let i { Self.memory.setObject(i, forKey: id as NSString, cost: i.bytesPerRow * i.height) }
        return i
    }
}

struct Cover: View {
    @Environment(AppModel.self) private var model
    let item: Item
    var radius = Layout.item
    @State private var image: CGImage?
    private var tag: String { item.kind == .list ? (item.count > 0 ? L("\(item.count) video", "\(item.count) videos") : L("Liste", "Playlist")) : item.seconds > 0 ? clock(item.seconds) : "" }
    var body: some View {
        let done = model.library.fraction(item.id)
        Color.primary.opacity(0.08).aspectRatio(16 / 9, contentMode: .fit)
            .overlay { if let i = image ?? ImageLoader.cached(item.coverID) { Image(decorative: i, scale: 2).resizable().scaledToFill() } }
            .overlay(alignment: .bottomTrailing) {
                if !tag.isEmpty { Label(tag, systemImage: "rectangle.stack.fill").labelStyle(TagStyle(icon: item.kind == .list)).padding(7) }
            }
            .overlay(alignment: .bottom) { if done > 0 { GeometryReader { g in Rectangle().fill(.white.opacity(0.35)).overlay(alignment: .leading) { Color.brand.frame(width: g.size.width * done) } }.frame(height: 4) } }
            .clipShape(.rect(cornerRadius: radius, style: .continuous))
            .background(alignment: .top) { if item.kind == .list { RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.tertiary).padding(.horizontal, 10).frame(height: 30).offset(y: -5) } }
            .task(id: item.coverID) { if !item.coverID.isEmpty, ImageLoader.cached(item.coverID) == nil { image = await ImageLoader.shared.image(item.coverID) } }
            .accessibilityHidden(true)
    }
    private struct TagStyle: LabelStyle {
        let icon: Bool
        func makeBody(configuration c: Configuration) -> some View {
            HStack(spacing: 4) { if icon { c.icon.imageScale(.small) }; c.title }
                .font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(.white).padding(.horizontal, 6).padding(.vertical, 2).background(.black.opacity(0.78), in: .rect(cornerRadius: 5))
        }
    }
}

/// Bütün video ve listelerde aynı sağ tık menüsü
struct ItemMenu: View {
    @Environment(AppModel.self) private var model
    let item: Item
    var body: some View {
        Button(model.isLiked(item) ? L("Beğeniyi kaldır", "Remove Like") : L("Beğen", "Like"), systemImage: "heart") { model.toggleLike(item) }
        Button(model.isLater(item) ? L("Kayıttan çıkar", "Remove from Saved") : item.kind == .list ? L("Listelerime ekle", "Add to My Playlists") : L("Sonra izle", "Watch Later"), systemImage: "bookmark") { model.toggleLater(item) }
        if item.kind == .video {
            Menu(L("Koleksiyona ekle", "Add to Collection"), systemImage: "folder.badge.plus") { CollectionPicker(item: item) }
        }
        Divider()
        if let c = item.channelRef {
            Button(L("Kanala git", "Go to Channel"), systemImage: "person.crop.square") { model.path.append(.channel(c)) }
            Button(L("Bu kanala her zaman izin ver", "Always Allow This Channel"), systemImage: "checkmark.shield") { model.trust(c) }
            Button(L("Bu kanalı gizle", "Hide This Channel"), systemImage: "eye.slash") { model.block(c) }
        }
        Button(L("Bunu gösterme", "Don't Show This"), systemImage: "xmark.circle") { model.hide(item) }
        Divider()
        Button(L("Bağlantıyı kopyala", "Copy Link"), systemImage: "link") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(item.url.absoluteString, forType: .string) }
        Button(L("YouTube'da aç", "Open on YouTube"), systemImage: "arrow.up.right.square") { NSWorkspace.shared.open(item.url) }
    }
}
struct CollectionPicker: View {
    @Environment(AppModel.self) private var model
    let item: Item
    var body: some View {
        ForEach(model.library.collections) { c in Button(c.name, systemImage: c.icon) { model.add(item, to: c) } }
        if !model.library.collections.isEmpty { Divider() }
        Button(L("Yeni koleksiyon", "New Collection"), systemImage: "plus") { model.newCollection(with: [item]) }
    }
}

struct ItemCard: View {
    @Environment(AppModel.self) private var model
    let item: Item
    var queue: PlayerController.Queue?
    var note: String?
    @State private var hover = false
    var body: some View {
        Button { model.open(item, in: queue) } label: {
            VStack(alignment: .leading, spacing: 4) {
                if model.library.preferences.covers { Cover(item: item).padding(.top, item.kind == .list ? 5 : 0).padding(.bottom, 5) }
                Text(item.title).font(.body.weight(.semibold)).lineLimit(2, reservesSpace: model.library.preferences.covers).multilineTextAlignment(.leading).foregroundStyle(hover ? Color.brand : .primary)
                Text([item.channel, note ?? views(item.views)].filter { !$0.isEmpty }.joined(separator: " · ")).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(model.library.preferences.covers ? 0 : 14).background(model.library.preferences.covers ? .clear : Color.paper, in: .rect(cornerRadius: Layout.item, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) { if hover || model.isLiked(item) { HeartButton(item: item).padding(7).padding(.top, item.kind == .list ? 5 : 0) } }
        .onHover { hover = $0 }
        .contextMenu { ItemMenu(item: item) }
        .draggable(DraggedItem(item: item))
        .accessibilityElement(children: .combine)
    }
}
struct HeartButton: View {
    @Environment(AppModel.self) private var model
    let item: Item
    var body: some View {
        let on = model.isLiked(item)
        Button { model.toggleLike(item) } label: {
            Image(systemName: on ? "heart.fill" : "heart").font(.system(size: 13, weight: .semibold)).foregroundStyle(on ? Color(nsColor: NSColor(rgb: 0xF0819D)) : .white)
                .symbolEffect(.bounce, value: on).frame(width: 30, height: 30).background(.black.opacity(0.62), in: .circle)
        }
        .buttonStyle(.plain).help(on ? L("Beğeniyi kaldır", "Remove Like") : L("Beğen", "Like")).accessibilityLabel(L("Beğen", "Like")).accessibilityAddTraits(on ? .isSelected : [])
    }
}
struct DraggedItem: Codable, Transferable {
    let item: Item
    static var transferRepresentation: some TransferRepresentation { CodableRepresentation(contentType: .json); ProxyRepresentation(exporting: \.item.url) }
}

struct CardGrid: View {
    let items: [Item]
    var queue: PlayerController.Queue?
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 340), spacing: 20, alignment: .top)], alignment: .leading, spacing: 24) { ForEach(items) { ItemCard(item: $0, queue: queue) } }
    }
}
struct Shelf<Extra: View>: View {
    let title: String, items: [Item]
    var note: (Item) -> String? = { _ in nil }
    @ViewBuilder var extra: Extra
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) { Text(title).font(.title2.weight(.semibold)); Spacer(); extra }.padding(.horizontal, Layout.side)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 18) { ForEach(items) { ItemCard(item: $0, note: note($0)).frame(width: 232) } }.padding(.horizontal, Layout.side)
            }
        }
    }
}
/// Yüklenen bir liste, beklerken aynı ölçüde boş kart gösterir ki sayfa zıplamasın.
struct FeedShelf<Extra: View>: View {
    let title: String, feed: Feed
    var limit = 14
    @ViewBuilder var extra: Extra
    var body: some View {
        Group {
            if case .failed = feed.phase { EmptyView() }
            else if feed.passed.isEmpty && (feed.phase != .ready || feed.checking > 0) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(title).font(.title2.weight(.semibold))
                    HStack(alignment: .top, spacing: 18) { ForEach(0..<6, id: \.self) { _ in GhostCard().frame(width: 232) } }
                }.padding(.horizontal, Layout.side).frame(maxWidth: .infinity, alignment: .leading).clipped()
            } else if !feed.passed.isEmpty { Shelf(title: title, items: Array(feed.passed.prefix(limit))) { extra } }
        }.onAppear { feed.load() }
    }
}
struct GhostCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            RoundedRectangle(cornerRadius: Layout.item, style: .continuous).aspectRatio(16 / 9, contentMode: .fit)
            RoundedRectangle(cornerRadius: 4).frame(height: 13); RoundedRectangle(cornerRadius: 4).frame(width: 110, height: 11)
        }.foregroundStyle(.quaternary).accessibilityHidden(true)
    }
}
enum Layout { static let side: CGFloat = 32
    /// Tek köşe ölçeği: panelin içindeki satır, panelden iç boşluk kadar küçüktür; böylece köşeler iç içe oturur.
    static let panel: CGFloat = 16, item: CGFloat = 10, small: CGFloat = 6
}

/// Yükleniyor, hata ve boş durumlarıyla birlikte tam sayfa liste
struct FeedGrid: View {
    @Environment(AppModel.self) private var model
    let feed: Feed
    var items: [Item]?
    var body: some View {
        let shown = items ?? feed.passed
        VStack(spacing: 24) {
            if case .failed(let e) = feed.phase { Failure(error: e) { feed.load(force: true) } }
            else if shown.isEmpty && (feed.phase != .ready || feed.checking > 0) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 340), spacing: 20)], spacing: 24) { ForEach(0..<8, id: \.self) { _ in GhostCard() } }
            } else if shown.isEmpty {
                ContentUnavailableView(L("Burada eğitim içeriği çıkmadı", "No educational results here"), systemImage: "line.3.horizontal.decrease.circle", description: Text(L("Başka sözcüklerle ara ya da süreyi ve türü değiştir.", "Try other words, or change the type and length.")))
            } else { CardGrid(items: shown) }
            if feed.hasMore, feed.phase == .ready {
                Button { feed.more() } label: { Text(feed.busy ? L("Yükleniyor", "Loading") : L("Daha fazla göster", "Show More")).frame(minWidth: 130) }.controlSize(.large).disabled(feed.busy)
            }
        }
        .frame(maxWidth: .infinity)
        .onAppear { feed.load() }
        .onReceive(NotificationCenter.default.publisher(for: .reloadFeeds)) { _ in feed.load(force: true) }
    }
}
struct Failure: View {
    @Environment(AppModel.self) private var model
    let error: YouTubeError, retry: () -> Void
    var body: some View {
        ContentUnavailableView { Label(error.message.title, systemImage: "wifi.exclamationmark") } description: { Text(error.message.text) } actions: {
            if error == .consent || error == .verify { Button(L("YouTube sayfasını aç", "Open YouTube Page")) { model.webTask = .check }.buttonStyle(.borderedProminent) }
            Button(L("Yeniden dene", "Try Again"), action: retry)
        }
    }
}
