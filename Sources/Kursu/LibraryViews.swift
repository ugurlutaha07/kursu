import KursuCore
import SwiftUI
import UniformTypeIdentifiers

private struct Screen<Content: View, Extra: View>: View {
    let title: String
    @ViewBuilder var extra: Extra
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 24) { HStack(alignment: .lastTextBaseline) { Text(title).font(.title(34)); Spacer(); extra }; content }.padding(.horizontal, Layout.side).padding(.top, 20).padding(.bottom, 44) }.navigationTitle(title)
    }
}
private struct Blank: View {
    @Environment(AppModel.self) private var model
    let title: String, icon: String, help: String
    var body: some View { ContentUnavailableView { Label(title, systemImage: icon) } description: { Text(help) } actions: { Button(L("Konulara bak", "Browse Topics")) { model.section = .explore } }.frame(maxWidth: .infinity, minHeight: 340) }
}

struct SavedScreen: View {
    enum Sort { case added, title, channel, length }
    @Environment(AppModel.self) private var model
    let title: String, list: WritableKeyPath<Library, [Item]>, icon: String, help: String
    @State private var sort = Sort.added
    @State private var find = ""
    var body: some View {
        let all = model.library[keyPath: list], shown = sorted(all.filter { find.isEmpty || EducationFilter.normalize($0.title + " " + $0.channel).contains(EducationFilter.normalize(find)) })
        Screen(title: title) {
            if all.count > 1 {
                HStack {
                    TextField(L("Listede bul", "Find in List"), text: $find).textFieldStyle(.roundedBorder).frame(width: 170)
                    Picker(L("Sırala", "Sort"), selection: $sort) { Text(L("Son eklenen", "Recently Added")).tag(Sort.added); Text(L("Başlık", "Title")).tag(Sort.title); Text(L("Kanal", "Channel")).tag(Sort.channel); Text(L("Süre", "Length")).tag(Sort.length) }.labelsHidden().fixedSize()
                }
            }
        } content: {
            if all.isEmpty { Blank(title: L("Henüz boş", "Nothing Here Yet"), icon: icon, help: help) } else { CardGrid(items: shown, queue: shown.contains { $0.kind == .list } ? nil : .init(title: title, items: shown)) }
        }
    }
    private func sorted(_ l: [Item]) -> [Item] {
        switch sort { case .added: l; case .title: l.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }; case .channel: l.sorted { $0.channel.localizedStandardCompare($1.channel) == .orderedAscending }; case .length: l.sorted { $0.seconds < $1.seconds } }
    }
}

struct ProgressScreen: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let l = model.library.inProgress
        Screen(title: L("Devam edenler", "In Progress")) {} content: {
            if l.isEmpty { Blank(title: L("Yarım kalan video yok", "No Unfinished Videos"), icon: "play.circle", help: L("Bir videoyu yarıda bıraktığında buradan devam edersin.", "Videos you start and leave wait here.")) }
            else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 340), spacing: 20, alignment: .top)], spacing: 24) {
                    ForEach(l, id: \.item.id) { p in ItemCard(item: p.item, note: L("\(span(p.duration - p.time)) kaldı", "\(span(p.duration - p.time)) left")).overlay(alignment: .topLeading) { ForgetButton(id: p.item.id) } }
                }
            }
        }
    }
}
private struct ForgetButton: View {
    @Environment(AppModel.self) private var model
    let id: String
    @State private var hover = false
    var body: some View {
        Button { let old = model.library.progress[id]; model.library.progress[id] = nil; model.say(L("Listeden çıkarıldı", "Removed from list")) { model.library.progress[id] = old } } label: { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white).frame(width: 26, height: 26).background(.black.opacity(0.62), in: .circle) }
            .buttonStyle(.plain).padding(8).opacity(hover ? 1 : 0.55).onHover { hover = $0 }.accessibilityLabel(L("Listeden çıkar", "Remove from list"))
    }
}
struct FinishedScreen: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let l = model.library.finished
        Screen(title: L("Bitenler", "Finished")) { if !l.isEmpty { Text(L("\(l.count) video", "\(l.count) videos")).foregroundStyle(.secondary) } } content: {
            if l.isEmpty { Blank(title: L("Henüz biten video yok", "No Finished Videos Yet"), icon: "checkmark.circle", help: L("Sonuna kadar izlediğin videolar burada toplanır.", "Videos you watch to the end are collected here.")) } else { CardGrid(items: l.map(\.item)) }
        }
    }
}
struct ReviewScreen: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let due = model.library.dueReviews(), ids = Set(due.map(\.item.id)), later = model.library.reviews.values.filter { !ids.contains($0.item.id) }.sorted { $0.due < $1.due }
        Screen(title: L("Tekrar", "Review")) {} content: {
            if due.isEmpty && later.isEmpty { Blank(title: L("Tekrar listen boş", "Your Review List Is Empty"), icon: "arrow.counterclockwise", help: L("Unutmak istemediğin video bitince Tekrara ekle'yi seç. Video 1, 7 ve 30 gün sonra burada görünür.", "Choose Add to Review when a video ends. It comes back after 1, 7 and 30 days.")) }
            if !due.isEmpty { group(L("Bugün", "Today"), due, true) }
            if !later.isEmpty { group(L("Sırada", "Upcoming"), later, false) }
        }
    }
    private func group(_ title: String, _ l: [Library.Review], _ today: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title2.weight(.semibold))
            VStack(spacing: 0) {
                ForEach(l, id: \.item.id) { r in
                    HStack(spacing: 14) {
                        Button { model.play(r.item, at: 0) } label: { HStack(spacing: 14) { if model.library.preferences.covers { Cover(item: r.item, radius: Layout.small).frame(width: 104) }; VStack(alignment: .leading, spacing: 2) { Text(r.item.title).fontWeight(.semibold).lineLimit(2); Text(note(r)).font(.callout).foregroundStyle(.secondary) }; Spacer(minLength: 0) }.contentShape(.rect) }.buttonStyle(.plain)
                        if today { Button(L("Hatırlıyorum", "I Remember")) { model.library.reviewed(r.item.id) } }
                        Button(L("Çıkar", "Remove"), systemImage: "xmark") { model.library.reviews[r.item.id] = nil }.labelStyle(.iconOnly).buttonStyle(.borderless).tint(.secondary)
                    }.padding(10)
                }
            }.background(Color.paper, in: .rect(cornerRadius: Layout.panel, style: .continuous))
        }
    }
    private func note(_ r: Library.Review) -> String {
        let n = model.library.notebooks[r.item.id]?.notes.count ?? 0, when = r.due.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: model.lang.rawValue)))
        return [r.item.channel, r.due > .now ? when : "", n > 0 ? L("\(n) not", "\(n) notes") : ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

struct CollectionScreen: View {
    @Environment(AppModel.self) private var model
    let id: UUID
    var body: some View {
        if let k = model.library.collections.firstIndex(where: { $0.id == id }) {
            let c = model.library.collections[k], queue = PlayerController.Queue(title: c.name, items: c.items), next = c.items.first { model.library.progress[$0.id]?.done != true } ?? c.items.first
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) { Text(c.name).font(.title(34)); if !c.items.isEmpty { Text(L("\(c.items.count) video · \(span(Double(c.items.reduce(0) { $0 + $1.seconds })))", "\(c.items.count) videos · \(span(Double(c.items.reduce(0) { $0 + $1.seconds })))")).foregroundStyle(.secondary) } }
                    Spacer()
                    if let next { Button { model.play(next, in: queue) } label: { Label(L("Sırayla izle", "Watch in Order"), systemImage: "play.fill") }.buttonStyle(.borderedProminent).controlSize(.large) }
                }.padding(.horizontal, Layout.side).padding(.top, 20).padding(.bottom, 14)
                if c.items.isEmpty { Blank(title: L("Koleksiyon boş", "Empty Collection"), icon: c.icon, help: L("Videoları kenar çubuğundaki koleksiyona sürükle ya da sağ tıklayıp Koleksiyona ekle'yi seç.", "Drag videos onto the collection in the sidebar, or right-click and choose Add to Collection.")); Spacer() }
                else {
                    List {
                        ForEach(c.items) { i in
                            HStack(spacing: 14) {
                                Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary).accessibilityHidden(true)
                                if model.library.preferences.covers { Cover(item: i, radius: Layout.small).frame(width: 118) }
                                VStack(alignment: .leading, spacing: 2) { Text(i.title).fontWeight(.semibold).lineLimit(2); Text(i.channel).font(.callout).foregroundStyle(.secondary) }
                                Spacer(minLength: 8)
                                if model.library.progress[i.id]?.done == true { Image(systemName: "checkmark.circle.fill").foregroundStyle(.secondary).accessibilityLabel(L("Bitti", "Finished")) }
                                Button(L("İzle", "Watch"), systemImage: "play.fill") { model.play(i, in: queue) }.labelStyle(.iconOnly)
                            }.padding(.vertical, 4).contextMenu { Button(L("Koleksiyondan çıkar", "Remove from Collection"), systemImage: "minus.circle") { remove(i) }; Divider(); ItemMenu(item: i) }
                        }
                        .onMove { model.library.collections[k].items.move(fromOffsets: $0, toOffset: $1) }
                        .onDelete { model.library.collections[k].items.remove(atOffsets: $0) }
                    }.listStyle(.inset).scrollContentBackground(.hidden).padding(.horizontal, 14)
                }
            }.navigationTitle(c.name).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }
    private func remove(_ i: Item) { if let k = model.library.collections.firstIndex(where: { $0.id == id }) { model.library.collections[k].items.removeAll { $0.id == i.id } } }
}

struct ChannelsScreen: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let l = model.library.channels
        Screen(title: L("Kanallar", "Channels")) {} content: {
            if l.isEmpty { Blank(title: L("Takip ettiğin kanal yok", "You Follow No Channels"), icon: "person.2", help: L("Bir videoya sağ tıklayıp Kanala git'i seç, oradan takip et. Yeni videolarını burada görürsün.", "Right-click a video, choose Go to Channel, then follow it. New videos appear here.")) }
            else {
                ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(l) { c in Button(c.name) { model.path.append(.channel(c)) }.controlSize(.large).contextMenu { Button(L("Takibi bırak", "Unfollow")) { model.toggleFollow(c) } } } } }
                Text(L("Yeni videolar", "New Videos")).font(.title2.weight(.semibold))
                FeedGrid(feed: model.feed(.channels(l))).id(l)
            }
        }
    }
}

struct NotesScreen: View {
    @Environment(AppModel.self) private var model
    @State private var find = ""
    var body: some View {
        let q = EducationFilter.normalize(find), all = model.library.notebooks.values.sorted { ($0.notes.map(\.at).max() ?? .distantPast) > ($1.notes.map(\.at).max() ?? .distantPast) }
        let books = q.isEmpty ? all : all.compactMap { b in
            if EducationFilter.normalize(b.item.title).contains(q) { return b }
            var b = b; b.notes.removeAll { !EducationFilter.normalize($0.text).contains(q) }; return b.notes.isEmpty ? nil : b
        }
        Screen(title: L("Notlar", "Notes")) { if !all.isEmpty { TextField(L("Notlarda bul", "Find in Notes"), text: $find).textFieldStyle(.roundedBorder).frame(width: 190) } } content: {
            if all.isEmpty { Blank(title: L("Henüz not yok", "No Notes Yet"), icon: "note.text", help: L("İzlerken N tuşuna basıp not yaz. Not, o dakikayla birlikte kaydedilir.", "Press N while watching to write a note. It is saved with that minute.")) }
            else if books.isEmpty { ContentUnavailableView.search(text: find) }
            ForEach(books, id: \.item.id) { b in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) { VStack(alignment: .leading, spacing: 1) { Text(b.item.title).font(.headline); Text(b.item.channel).font(.callout).foregroundStyle(.secondary) }; Spacer(); Button(L("Dışa aktar", "Export")) { export(b.item.id) } }.padding(.bottom, 4)
                    ForEach(b.notes) { n in Divider(); NoteRow(note: n) { model.play(b.item, at: Double(n.time)) } delete: { model.library.removeNote(n.id, from: b.item.id) } }
                }.padding(18).background(Color.paper, in: .rect(cornerRadius: Layout.panel, style: .continuous))
            }
        }
    }
    private func export(_ id: String) {
        guard let b = model.library.notebooks[id] else { return }
        let p = NSSavePanel(); p.nameFieldStringValue = b.item.title.replacingOccurrences(of: "/", with: "-").prefix(80) + ".md"; p.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        if p.runModal() == .OK, let u = p.url { do { try Library.markdown(b).write(to: u, atomically: true, encoding: .utf8); model.say(L("Notlar kaydedildi", "Notes saved")) } catch { model.say(L("Notlar kaydedilemedi", "Notes could not be saved")) } }
    }
}
