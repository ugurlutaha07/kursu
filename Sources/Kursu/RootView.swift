import KursuCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayerController.self) private var player
    var body: some View {
        @Bindable var model = model
        NavigationSplitView { Sidebar().navigationSplitViewColumnWidth(min: 200, ideal: 224, max: 300) } detail: {
            NavigationStack(path: $model.path) {
                root.navigationDestination(for: Route.self) { destination($0).background(Color.desk) }
            }
            .background(Color.desk)
        }
        .searchable(text: $model.query, isPresented: $model.searching, placement: .toolbar, prompt: L("Ne öğrenmek istersen yaz", "Search anything to learn"))
        .searchSuggestions {
            if model.query.isEmpty, let recent = model.library.searches, !recent.isEmpty {
                SwiftUI.Section(L("Son aramalar", "Recent Searches")) { ForEach(recent.prefix(8), id: \.self) { Label($0, systemImage: "clock").searchCompletion($0) } }
            }
            ForEach(suggestions) { s in Label(s.name(model.lang), systemImage: s.icon).searchCompletion(s.name(model.lang)) }
        }
        .onSubmit(of: .search) { model.search(model.query) }
        .overlay(alignment: .bottom) { ToastView() }
        .sheet(isPresented: $model.choosingTopics) { TopicChooser() }
        .sheet(isPresented: $model.welcoming, onDismiss: { model.library.preferences.welcomed = true }) { WelcomeView() }
        .sheet(isPresented: $model.showingAbout) { AboutView() }
        .task {
            #if DEBUG
            if Tour.isOn { return }
            #endif
            await model.start()
        }
        .sheet(item: $model.webTask) { WebSheet(task: $0) }
        .background { KeyCatcher() }
    }
    private var suggestions: [Topic.Sub] {
        let q = EducationFilter.normalize(model.query); guard q.count > 1 else { return [] }
        return Array(Topic.tree.flatMap { $0.subs(model.lang) }.filter { EducationFilter.normalize($0.name(model.lang)).contains(q) }.prefix(6))
    }
    @ViewBuilder private var root: some View {
        switch model.section ?? .explore {
        case .explore: ExploreView()
        case .progress: ProgressScreen()
        case .reviews: ReviewScreen()
        case .liked: SavedScreen(title: L("Beğeniler", "Liked"), list: \.liked, icon: "heart", help: L("Beğendiğin video ve listeler burada toplanır. Kapaktaki kalbe tıklaman yeterli.", "Videos and playlists you like are kept here. Click the heart on a cover."))
        case .later: SavedScreen(title: L("Sonra izle", "Watch Later"), list: \.later, icon: "bookmark", help: L("Bir videoya sağ tıklayıp Sonra izle'yi seç.", "Right-click a video and choose Watch Later."))
        case .lists: SavedScreen(title: L("Listelerim", "My Playlists"), list: \.lists, icon: "rectangle.stack", help: L("Başkalarının hazırladığı oynatma listelerini buraya ekleyip ilerlemeni izleyebilirsin.", "Save playlists made by others and follow your progress."))
        case .channels: ChannelsScreen()
        case .finished: FinishedScreen()
        case .notes: NotesScreen()
        case .collection(let id): CollectionScreen(id: id).id(id)
        }
    }
    @ViewBuilder private func destination(_ r: Route) -> some View {
        switch r {
        case .topic(let id): TopicView(id: id)
        case .sub(let id): SubtopicView(id: id)
        case .search(let q): SearchView(query: q).id(q)
        case .list(let i): PlaylistView(item: i)
        case .channel(let c): ChannelView(channel: c)
        case .watch: WatchView()
        }
    }
}

struct Sidebar: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayerController.self) private var player
    var body: some View {
        @Bindable var model = model
        let l = model.library
        List(selection: $model.section) {
            row(.explore, L("Keşfet", "Explore"), "square.grid.2x2")
            SwiftUI.Section(L("Öğrendiklerim", "My Learning")) {
                row(.progress, L("Devam edenler", "In Progress"), "play.circle", l.inProgress.count)
                row(.reviews, L("Tekrar", "Review"), "arrow.counterclockwise", l.dueReviews().count)
                row(.notes, L("Notlar", "Notes"), "note.text")
                row(.finished, L("Bitenler", "Finished"), "checkmark.circle")
            }
            SwiftUI.Section(L("Kitaplık", "Library")) {
                row(.liked, L("Beğeniler", "Liked"), "heart")
                row(.later, L("Sonra izle", "Watch Later"), "bookmark")
                row(.lists, L("Listelerim", "My Playlists"), "rectangle.stack")
                row(.channels, L("Kanallar", "Channels"), "person.2")
            }
            SwiftUI.Section {
                ForEach(l.collections) { c in CollectionRow(collection: c).tag(Section.collection(c.id)) }
                    .onMove { model.library.collections.move(fromOffsets: $0, toOffset: $1) }
                Button { model.newCollection() } label: { Label(L("Yeni koleksiyon", "New Collection"), systemImage: "plus") }.buttonStyle(.plain).foregroundStyle(.secondary)
            } header: { Text(L("Koleksiyonlar", "Collections")) }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                if player.current != nil, model.path.last != .watch { MiniPlayer() }
                Divider(); AccountBar()
            }
        }
    }
    private func row(_ s: Section, _ title: String, _ icon: String, _ badge: Int = 0) -> some View { Label(title, systemImage: icon).badge(badge).tag(s) }
}
private struct CollectionRow: View {
    @Environment(AppModel.self) private var model
    let collection: Library.Collection
    @State private var name = ""
    @State private var target = false
    @FocusState private var focused: Bool
    static let icons = ["folder", "graduationcap", "book", "star", "flag", "function", "atom", "chevron.left.forwardslash.chevron.right", "character.bubble", "music.note", "paintbrush", "brain"]
    var body: some View {
        Label {
            if model.renaming == collection.id {
                TextField("", text: $name).focused($focused).onSubmit(commit).onExitCommand { model.renaming = nil }
                    .onAppear { name = collection.name; DispatchQueue.main.async { focused = true } }.onChange(of: focused) { if !focused { commit() } }
            } else { Text(collection.name) }
        } icon: { Image(systemName: collection.icon) }
        .badge(collection.items.count)
        .listRowBackground(target ? RoundedRectangle(cornerRadius: 6).fill(Color.brand.opacity(0.25)).padding(.horizontal, 10) : nil)
        .dropDestination(for: DraggedItem.self) { d, _ in d.filter { $0.item.kind == .video }.forEach { model.add($0.item, to: collection) }; return true } isTargeted: { target = $0 }
        .contextMenu {
            Button(L("Yeniden adlandır", "Rename")) { model.renaming = collection.id }
            Menu(L("Simge", "Icon")) { ForEach(Self.icons, id: \.self) { i in Button { edit { $0.icon = i } } label: { Image(systemName: i) } } }
            Divider()
            Button(L("Sil", "Delete"), role: .destructive) { model.delete(collection) }
        }
    }
    private func edit(_ f: (inout Library.Collection) -> Void) { if let k = model.library.collections.firstIndex(where: { $0.id == collection.id }) { f(&model.library.collections[k]) } }
    private func commit() { guard model.renaming == collection.id else { return }; let n = name.trimmingCharacters(in: .whitespaces); if !n.isEmpty { edit { $0.name = n } }; model.renaming = nil }
}

struct MiniPlayer: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayerController.self) private var player
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            PlayerHost(controller: player).aspectRatio(16 / 9, contentMode: .fit)
            HStack(spacing: 4) {
                Button { model.showPlayer() } label: { Text(player.current?.title ?? "").font(.callout.weight(.medium)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }.buttonStyle(.plain).help(L("Videoya dön", "Back to video"))
                Button(L("Oynat", "Play"), systemImage: player.paused ? "play.fill" : "pause.fill") { player.toggle() }
                Button(L("Kapat", "Close"), systemImage: "xmark") { player.close() }
            }.buttonStyle(.borderless).tint(.secondary).labelStyle(.iconOnly)
        }.padding(10)
    }
}

struct ToastView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        ZStack {
            if let t = model.toast {
                HStack(spacing: 14) {
                    Text(t.text).fontWeight(.medium).lineLimit(1)
                    if let undo = t.undo { Button(t.text.contains("?") || t.text == L("Bu video eğitim içeriği görünmüyor", "This video does not look educational") ? L("Yine de izle", "Watch Anyway") : L("Geri al", "Undo")) { model.toast = nil; undo() }.buttonStyle(.plain).fontWeight(.semibold).foregroundStyle(Color.brand) }
                }
                .padding(.horizontal, 18).padding(.vertical, 11).background(.regularMaterial, in: .capsule).overlay { Capsule().strokeBorder(.separator) }.shadow(color: .black.opacity(0.16), radius: 14, y: 5)
                .padding(.bottom, 22).transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: t.id) { AccessibilityNotification.Announcement(t.text).post(); try? await Task.sleep(for: .seconds(t.undo == nil ? 2.4 : 6)); if !Task.isCancelled, model.toast?.id == t.id { model.toast = nil } }
            }
        }.animation(.snappy(duration: 0.22), value: model.toast)
    }
}

/// İzleme ekranında boşluk, oklar ve N. Yazı yazılırken ya da YouTube oynatıcısı odaktayken karışmaz.
struct KeyCatcher: NSViewRepresentable {
    final class V: NSView {
        nonisolated(unsafe) var monitor: Any?
        override func viewDidMoveToWindow() {
            if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
                nonisolated(unsafe) let event = e
                return MainActor.assumeIsolated { self?.handle(event) == true } ? nil : e
            }
        }
        private func handle(_ e: NSEvent) -> Bool {
            let m = AppModel.shared, first = window?.firstResponder
            guard e.window === window, m.path.last == .watch, e.modifierFlags.intersection([.command, .option, .control]).isEmpty, !(first is NSText) else { return false }
            if e.charactersIgnoringModifiers?.lowercased() == "n" { m.writeNote(); return true }
            if (first as? NSView)?.isDescendant(of: m.player.webView) == true { return false }
            switch e.keyCode { case 49: m.player.toggle(); case 123: m.player.skip(-10); case 124: m.player.skip(10); default: return false }
            return true
        }
        deinit { if let monitor { NSEvent.removeMonitor(monitor) } }
    }
    func makeNSView(context: Context) -> V { V() }
    func updateNSView(_ v: V, context: Context) {}
}
