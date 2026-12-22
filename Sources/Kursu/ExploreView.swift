import KursuCore
import SwiftUI

struct ExploreView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let l = model.library, going = l.inProgress, due = l.dueReviews(), week = l.watchedThisWeek()
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 36) {
                HStack(alignment: .lastTextBaseline) {
                    Text(L("Ne öğrenmek istiyorsun?", "What do you want to learn?")).font(.title(38))
                    Spacer()
                    if week >= 60 { Text(L("Bu hafta \(span(week)) izledin", "\(span(week)) watched this week")).foregroundStyle(.secondary) }
                }.padding(.horizontal, Layout.side)
                if !going.isEmpty {
                    Shelf(title: L("Kaldığın yerden", "Pick Up Where You Left Off"), items: going.prefix(8).map(\.item), note: { i in l.progress[i.id].map { L("\(span($0.duration - $0.time)) kaldı", "\(span($0.duration - $0.time)) left") } }) { more(.progress) }
                }
                if !due.isEmpty { Shelf(title: L("Bugün tekrar", "Review Today"), items: due.prefix(8).map(\.item)) { more(.reviews) } }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 210, maximum: 360), spacing: 14)], spacing: 14) {
                    ForEach(Topic.tree) { TopicTile(topic: $0) }
                    InterestTile()
                    SideTile(title: L("Şaşırt beni", "Surprise Me"), text: L("Rastgele bir konu aç", "Open a random topic"), icon: "dice") { model.surprise() }
                }.padding(.horizontal, Layout.side)
                ForEach(shelves, id: \.sub.id) { t, s in
                    FeedShelf(title: L("\(s.name(model.lang)): oynatma listeleri", "\(s.name(model.lang)): playlists"), feed: model.feed(.lists(s.id))) {
                        Button(L("Konuyu aç", "Open Topic")) { model.path.append(.sub(s.id)) }.buttonStyle(.plain).foregroundStyle(Color.brand).fontWeight(.medium)
                    }
                }
                HStack(spacing: 6) {
                    Text(L("Kürsü ücretsiz ve açık kaynaktır. © 2026 Taha Uğurlu, MIT lisansı.", "Kürsü is free and open source. © 2026 Taha Uğurlu, MIT License.")).foregroundStyle(.secondary)
                    Button(L("Hakkında", "About")) { model.showingAbout = true }.buttonStyle(.plain).foregroundStyle(Color.brand).fontWeight(.medium)
                }.font(.callout).padding(.horizontal, Layout.side)
            }.padding(.top, 20).padding(.bottom, 32)
        }
        .navigationTitle(L("Keşfet", "Explore"))
    }
    private func more(_ s: Section) -> some View { Button(L("Tümü", "See All")) { model.section = s }.buttonStyle(.plain).foregroundStyle(Color.brand).fontWeight(.medium) }
    /// Takip edilen konular; hiç yoksa her gün değişen üç öneri
    private var shelves: [(topic: Topic, sub: Topic.Sub)] {
        let mine = model.library.topics.compactMap(Topic.find(sub:)).filter { !$0.sub.query(model.lang).isEmpty }
        if !mine.isEmpty { return mine }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 0
        return (0..<3).map { k in let t = Topic.tree[(day + k * 4) % Topic.tree.count], s = t.subs(model.lang); return (t, s[(day / 3) % s.count]) }
    }
}

/// Takip edilecek konuların tek ekrandan seçimi
struct TopicChooser: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 0) {
            HStack { Text(L("Neler ilgini çekiyor?", "What Interests You?")).font(.title(26)); Spacer(); Button(L("Bitti", "Done")) { dismiss() }.keyboardShortcut(.defaultAction).controlSize(.large) }.padding(20)
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    ForEach(Topic.tree) { t in
                        VStack(alignment: .leading, spacing: 9) {
                            Text(t.name(model.lang)).font(.headline)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 158), spacing: 8)], alignment: .leading, spacing: 8) {
                                ForEach(t.subs(model.lang)) { s in
                                    let on = model.library.topics.contains(s.id)
                                    Button { model.toggleTopic(s.id) } label: {
                                        Label(s.name(model.lang), systemImage: on ? "checkmark" : s.icon).lineLimit(1).fontWeight(.medium).foregroundStyle(on ? .white : .primary).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 36, alignment: .leading).background(on ? t.fill : Color.primary.opacity(0.06), in: .rect(cornerRadius: Layout.item, style: .continuous)).contentShape(.rect)
                                    }.buttonStyle(PressStyle()).accessibilityAddTraits(on ? .isSelected : [])
                                }
                            }
                        }
                    }
                }.padding(20)
            }
        }.frame(width: 760, height: 620)
    }
}

struct TopicTile: View {
    @Environment(AppModel.self) private var model
    let topic: Topic
    @State private var hover = false
    var body: some View {
        Button { model.path.append(.topic(topic.id)) } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(topic.name(model.lang)).font(.title(23)).multilineTextAlignment(.leading)
                Text(topic.subs(model.lang).prefix(4).map { $0.name(model.lang) }.joined(separator: ", ")).font(.callout).opacity(0.86).lineLimit(2).multilineTextAlignment(.leading).frame(maxWidth: 170, alignment: .leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white).padding(16).frame(maxWidth: .infinity, alignment: .leading).frame(height: 116)
            .background(alignment: .bottomTrailing) {
                Image(systemName: topic.icon).font(.system(size: 80, weight: .semibold)).foregroundStyle(.white.opacity(0.2)).rotationEffect(.degrees(-10)).offset(x: hover ? 8 : 16, y: hover ? 14 : 24)
            }
            .background(topic.fill).clipShape(.rect(cornerRadius: Layout.panel, style: .continuous)).contentShape(.rect)
        }
        .buttonStyle(PressStyle()).onHover { h in withAnimation(.snappy(duration: 0.22)) { hover = h } }
    }
}
/// Karoların sonunda durur; seçilen konuların listeleri Keşfet'e gelir.
private struct InterestTile: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let n = model.library.topics.count
        SideTile(title: L("İlgi alanların", "Your Interests"), text: n == 0 ? L("Seç, bu sayfa sana göre dolsun", "Pick some and this page fills with them") : L("\(n) konu takipte", "Following \(n) topics"), icon: "star") { model.choosingTopics = true }
    }
}
private struct SideTile: View {
    let title: String, text: String, icon: String, action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.title(23)); Text(text).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading); Spacer(minLength: 0)
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading).frame(height: 116)
                .background(alignment: .bottomTrailing) { Image(systemName: icon).font(.system(size: 80, weight: .semibold)).foregroundStyle(Color.brand.opacity(0.13)).rotationEffect(.degrees(-10)).offset(x: 16, y: 24) }
                .background(Color.paper).clipShape(.rect(cornerRadius: Layout.panel, style: .continuous)).contentShape(.rect)
        }.buttonStyle(PressStyle())
    }
}
struct PressStyle: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.98 : 1).animation(.snappy(duration: 0.14), value: c.isPressed) } }

struct TopicView: View {
    @Environment(AppModel.self) private var model
    let id: String
    var body: some View {
        if let t = Topic.tree.first(where: { $0.id == id }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 34) {
                    HStack { Text(t.name(model.lang)).font(.title(46)); Spacer() }
                        .foregroundStyle(.white).padding(.horizontal, 22).padding(.top, 52).padding(.bottom, 18)
                        .background(alignment: .bottomTrailing) { Image(systemName: t.icon).font(.system(size: 190, weight: .semibold)).foregroundStyle(.white.opacity(0.16)).rotationEffect(.degrees(-10)).offset(x: -20, y: 62) }
                        .background(t.fill).clipShape(.rect(cornerRadius: Layout.panel, style: .continuous)).padding(.horizontal, Layout.side).padding(.top, 20)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 190, maximum: 300), spacing: 10)], spacing: 10) {
                        ForEach(t.subs(model.lang)) { s in
                            Button { model.path.append(.sub(s.id)) } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: s.icon).font(.system(size: 17, weight: .medium)).foregroundStyle(t.tone).frame(width: 26)
                                    Text(s.name(model.lang)).fontWeight(.semibold).lineLimit(1)
                                    Spacer(minLength: 0)
                                    if model.library.topics.contains(s.id) { Image(systemName: "star.fill").font(.caption).foregroundStyle(t.tone) }
                                }.padding(.horizontal, 14).frame(height: 50).background(Color.paper, in: .rect(cornerRadius: Layout.item, style: .continuous)).contentShape(.rect)
                            }.buttonStyle(PressStyle())
                        }
                    }.padding(.horizontal, Layout.side)
                    FeedShelf(title: L("En çok izlenenler", "Most Watched"), feed: model.feed(.topicPopular(id)), limit: 24) {}
                    FeedShelf(title: L("Oynatma listeleri", "Playlists"), feed: model.feed(.topicLists(id)), limit: 18) {}
                }.padding(.bottom, 44)
            }.navigationTitle(t.name(model.lang))
        }
    }
}

struct SubtopicView: View {
    enum Tab { case popular, lists, fresh }
    @Environment(AppModel.self) private var model
    let id: String
    @State private var tab = Tab.popular
    var body: some View {
        if let (t, s) = Topic.find(sub: id) {
            let on = model.library.topics.contains(id)
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(spacing: 16) {
                        Image(systemName: s.icon).font(.system(size: 26, weight: .semibold)).foregroundStyle(.white).frame(width: 58, height: 58).background(t.fill, in: .rect(cornerRadius: 15, style: .continuous))
                        VStack(alignment: .leading, spacing: 1) { Text(s.name(model.lang)).font(.title(32)); Text(t.name(model.lang)).foregroundStyle(.secondary) }
                        Spacer()
                        Button { model.toggleTopic(id) } label: { Label(on ? L("Takipte", "Following") : L("Takip et", "Follow"), systemImage: on ? "star.fill" : "star") }.controlSize(.large).help(L("Takip ettiğin konular Keşfet'te görünür", "Topics you follow appear in Explore"))
                    }
                    Picker("", selection: $tab) { Text(L("En çok izlenen", "Most Watched")).tag(Tab.popular); Text(L("Oynatma listeleri", "Playlists")).tag(Tab.lists); Text(L("Bu yıl", "This Year")).tag(Tab.fresh) }.pickerStyle(.segmented).labelsHidden().fixedSize()
                    FeedGrid(feed: model.feed(tab == .popular ? .popular(id) : tab == .lists ? .lists(id) : .fresh(id))).id(tab)
                }.padding(.horizontal, Layout.side).padding(.top, 20).padding(.bottom, 44)
            }.navigationTitle(s.name(model.lang))
        }
    }
}

struct SearchView: View {
    enum Length { case any, short, mid, long }
    @Environment(AppModel.self) private var model
    let query: String
    @State private var kind: Item.Kind?
    @State private var length = Length.any
    @State private var showOut = false
    var body: some View {
        let feed = model.feed(.search(query))
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(query).font(.title(32)).lineLimit(2)
                if !feed.rows.isEmpty {
                    Sieve(rows: feed.rows)
                    HStack {
                        Text(feed.checking > 0 ? L("\(feed.checking) sonuç inceleniyor", "Checking \(feed.checking) results") : L("\(feed.rows.count) sonuçtan \(feed.passed.count) tanesi eğitim içeriği", "\(feed.passed.count) of \(feed.rows.count) results are educational")).foregroundStyle(.secondary).contentTransition(.numericText())
                        Spacer()
                        Picker(L("Tür", "Type"), selection: $kind) { Text(L("Tümü", "All")).tag(Item.Kind?.none); Text(L("Videolar", "Videos")).tag(Item.Kind?.some(.video)); Text(L("Listeler", "Playlists")).tag(Item.Kind?.some(.list)) }.pickerStyle(.segmented).labelsHidden().fixedSize()
                        Picker(L("Süre", "Length"), selection: $length) { Text(L("Her süre", "Any Length")).tag(Length.any); Text(L("10 dakikadan kısa", "Under 10 Minutes")).tag(Length.short); Text(L("10 – 30 dakika", "10 – 30 Minutes")).tag(Length.mid); Text(L("30 dakikadan uzun", "Over 30 Minutes")).tag(Length.long) }.labelsHidden().fixedSize()
                    }
                }
                FeedGrid(feed: feed, items: feed.passed.filter(matches)).padding(.top, 4)
                if !feed.rejected.isEmpty {
                    DisclosureGroup(L("Elenen \(feed.rejected.count) sonuç", "\(feed.rejected.count) Filtered Out"), isExpanded: $showOut) {
                        VStack(spacing: 0) {
                            ForEach(feed.rejected) { r in
                                HStack {
                                    VStack(alignment: .leading, spacing: 1) { Text(r.item.title).lineLimit(1); Text("\(r.item.channel) · \(reason(r.verdict!))").font(.callout).foregroundStyle(.secondary).lineLimit(1) }
                                    Spacer()
                                    Button(L("Listeye al", "Put Back")) { model.allow(r.item) }
                                }.padding(.vertical, 9)
                                Divider()
                            }
                        }.padding(.top, 8)
                    }.foregroundStyle(.secondary)
                }
            }.padding(.horizontal, Layout.side).padding(.top, 20).padding(.bottom, 44)
        }.navigationTitle(L("Arama", "Search"))
    }
    private func matches(_ i: Item) -> Bool {
        if let kind, i.kind != kind { return false }
        switch length { case .any: return true; case .short: return i.kind == .video && i.seconds > 0 && i.seconds < 600; case .mid: return i.kind == .video && (600...1800).contains(i.seconds); case .long: return i.kind == .video && i.seconds > 1800 }
    }
    private func reason(_ v: Verdict) -> String {
        switch v.reason {
        case .category: L("YouTube kategorisi: \(Self.categories[v.category ?? ""] ?? v.category ?? "")", "YouTube category: \(v.category ?? "")")
        case .blocked: L("Bu kanalı gizledin", "You hid this channel"); case .hidden: L("Bunu gizledin", "You hid this"); case .unknown: L("Kategorisi öğrenilemedi", "Category could not be read")
        default: L("Başlığı ders içeriğine uymuyor", "The title does not look like a lesson")
        }
    }
    private static let categories = ["Music": "Müzik", "Gaming": "Oyun", "Entertainment": "Eğlence", "Comedy": "Komedi", "Sports": "Spor", "Film & Animation": "Film ve animasyon", "People & Blogs": "Kişiler ve bloglar", "Howto & Style": "Nasıl yapılır ve stil", "News & Politics": "Haber ve siyaset", "Travel & Events": "Seyahat ve etkinlik", "Autos & Vehicles": "Otomobil", "Pets & Animals": "Hayvanlar", "Science & Technology": "Bilim ve teknoloji", "Nonprofits & Activism": "Sivil toplum"]
}
/// Her daire bir sonuç: dolan geçti, küçülen elendi.
private struct Sieve: View {
    let rows: [Feed.Row]
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 13, maximum: 13), spacing: 6)], alignment: .leading, spacing: 6) {
            ForEach(rows) { r in
                let ok = r.verdict?.passes
                Circle().fill(ok == true ? AnyShapeStyle(.primary) : AnyShapeStyle(.clear)).strokeBorder(ok == true ? Color.primary : Color.brand.opacity(0.55), lineWidth: 1.5).frame(width: 13, height: 13).scaleEffect(ok == false ? 0.55 : 1)
            }
        }.animation(.snappy(duration: 0.25), value: rows.map { $0.verdict?.passes }).accessibilityHidden(true)
    }
}

struct PlaylistView: View {
    @Environment(AppModel.self) private var model
    let item: Item
    var body: some View {
        let feed = model.feed(.playlist(item.id)), lessons = feed.passed, full = resolved(feed)
        let done = lessons.count { model.library.progress[$0.id]?.done == true }, next = lessons.first { model.library.progress[$0.id]?.done != true }
        let queue = PlayerController.Queue(title: full.title, items: lessons)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top, spacing: 24) {
                    if model.library.preferences.covers { Cover(item: full, radius: Layout.item).frame(width: 260).padding(.top, 5) }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(full.title.isEmpty ? " " : full.title).font(.title(30)).lineLimit(3)
                        Text([full.channel, full.count > 0 ? L("\(full.count) video", "\(full.count) videos") : "", lessons.isEmpty || feed.hasMore ? "" : span(Double(lessons.reduce(0) { $0 + $1.seconds }))].filter { !$0.isEmpty }.joined(separator: " · ")).foregroundStyle(.secondary)
                        if done > 0 { ProgressView(value: Double(done), total: Double(max(full.count, lessons.count))) { Text(L("\(done) video bitti", "\(done) videos finished")).font(.callout).foregroundStyle(.secondary) }.frame(maxWidth: 320) }
                        HStack {
                            if let next { Button { model.play(next, in: queue) } label: { Label(model.library.progress[next.id] != nil || done > 0 ? L("Devam et", "Continue") : L("İzlemeye başla", "Start"), systemImage: "play.fill") }.buttonStyle(.borderedProminent) }
                            Button { model.toggleLater(full) } label: { Label(model.isLater(full) ? L("Listelerimde", "Saved") : L("Listelerime ekle", "Save"), systemImage: model.isLater(full) ? "bookmark.fill" : "bookmark") }
                            Button { model.toggleLike(full) } label: { Label(L("Beğen", "Like"), systemImage: model.isLiked(full) ? "heart.fill" : "heart") }
                            Button { model.newCollection(with: lessons, name: full.title) } label: { Label(L("Koleksiyona kopyala", "Copy to Collection"), systemImage: "folder.badge.plus") }.labelStyle(.iconOnly).help(L("Kendi sıranla düzenlemek için koleksiyona kopyala", "Copy to a collection you can rearrange")).disabled(lessons.isEmpty)
                        }.controlSize(.large).padding(.top, 6)
                    }
                    Spacer(minLength: 0)
                }
                if lessons.isEmpty { FeedGrid(feed: feed) } else {
                    LazyVStack(spacing: 0) { ForEach(Array(lessons.enumerated()), id: \.element.id) { n, i in LessonRow(item: i, number: n + 1) { model.play(i, in: queue) } } }.padding(6).background(Color.paper, in: .rect(cornerRadius: Layout.panel, style: .continuous))
                    if feed.hasMore { Button(feed.busy ? L("Yükleniyor", "Loading") : L("Daha fazla göster", "Show More")) { feed.more() }.controlSize(.large).disabled(feed.busy).frame(maxWidth: .infinity) }
                }
            }.padding(.horizontal, Layout.side).padding(.top, 20).padding(.bottom, 44)
        }.navigationTitle(full.title).onAppear { feed.load() }
    }
    private func resolved(_ f: Feed) -> Item {
        var i = item; guard let first = f.passed.first else { return i }
        if i.title.isEmpty { i.title = f.title }; if i.coverID.isEmpty { i.coverID = first.id }; if i.channel.isEmpty { i.channel = first.channel }; if i.count == 0 { i.count = f.passed.count }
        return i
    }
}
struct LessonRow: View {
    @Environment(AppModel.self) private var model
    let item: Item, number: Int
    var current = false, compact = false
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        let f = model.library.fraction(item.id)
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().strokeBorder(f == 1 ? Color.primary : Color.brand.opacity(0.5), lineWidth: 1.5)
                    if f == 1 { Circle().fill(.primary) } else if f > 0 { Circle().trim(from: 0, to: f).stroke(Color.brand, lineWidth: 2.5).rotationEffect(.degrees(-90)).padding(1) }
                    Text("\(number)").font(.system(size: 11, weight: .semibold)).monospacedDigit().foregroundStyle(f == 1 ? Color(nsColor: .windowBackgroundColor) : .primary)
                }.frame(width: 27, height: 27)
                Text(item.title).lineLimit(2).multilineTextAlignment(.leading).font(compact ? .callout : .body).fontWeight(current ? .semibold : .regular)
                Spacer(minLength: 8)
                if item.seconds > 0 { Text(clock(item.seconds)).font(.callout.monospacedDigit()).foregroundStyle(.secondary) }
            }.padding(.horizontal, 10).padding(.vertical, compact ? 7 : 9).background(current ? Color.brand.opacity(0.14) : hover ? Color.primary.opacity(0.05) : .clear, in: .rect(cornerRadius: Layout.item, style: .continuous)).contentShape(.rect)
        }.buttonStyle(.plain).onHover { hover = $0 }.contextMenu { ItemMenu(item: item) }.accessibilityValue(f == 1 ? L("Bitti", "Finished") : "")
    }
}

struct ChannelView: View {
    @Environment(AppModel.self) private var model
    let channel: Library.Channel
    var body: some View {
        let on = model.isFollowed(channel)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text(channel.name).font(.title(34)); Spacer()
                    Button { model.toggleFollow(channel) } label: { Label(on ? L("Takipte", "Following") : L("Takip et", "Follow"), systemImage: on ? "checkmark" : "plus") }.controlSize(.large)
                }
                FeedGrid(feed: model.feed(.channel(channel)))
            }.padding(.horizontal, Layout.side).padding(.top, 20).padding(.bottom, 44)
        }.navigationTitle(channel.name)
    }
}
