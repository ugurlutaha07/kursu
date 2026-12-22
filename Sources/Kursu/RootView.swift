import KursuCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayerController.self) private var player
    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            TopBar()
            HStack(spacing: 0) {
                Sidebar().frame(width: 240)
                NavigationStack(path: $model.path) {
                    root.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.desk).navigationDestination(for: Route.self) { destination($0).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.desk).navigationBarBackButtonHidden() }
                }
                .toolbar(.hidden, for: .windowToolbar)
                .overlay(alignment: .bottomTrailing) { if player.current != nil, model.path.last != .watch { MiniPlayer().padding(20) } }
                .clipShape(.rect(topLeadingRadius: Layout.panel))
                .overlay { UnevenRoundedRectangle(topLeadingRadius: Layout.panel).stroke(Color.line).padding(.trailing, -2).padding(.bottom, -2).allowsHitTesting(false) }
            }
        }
        .overlay(alignment: .top) { SearchHints() }
        .background(Color.frame).ignoresSafeArea().background { WindowFrame(page: [AnyHashable(model.path), AnyHashable(model.section)].hashValue) }
        .font(.system(size: 14)).buttonStyle(.app)
        .overlay(alignment: .bottom) { ToastView() }
        .sheet(isPresented: $model.choosingTopics) { TopicChooser() }
        .sheet(isPresented: $model.welcoming, onDismiss: { model.library.preferences.welcomed = true }) { WelcomeView() }
        .task {
            #if DEBUG
            if Tour.isOn { return }
            #endif
            await model.start()
        }
        .sheet(item: $model.webTask) { WebSheet(task: $0) }
        .background { KeyCatcher() }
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
        case .settings: SettingsScreen()
        case .about: AboutScreen()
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
    var body: some View {
        let l = model.library
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    row(.explore, L("Keşfet", "Explore"), "layout-grid")
                    head(L("Öğrendiklerim", "My Learning"))
                    row(.progress, L("Devam edenler", "In Progress"), "player-play", l.inProgress.count)
                    row(.reviews, L("Tekrar", "Review"), "refresh", l.dueReviews().count)
                    row(.notes, L("Notlar", "Notes"), "notes")
                    row(.finished, L("Bitenler", "Finished"), "circle-check")
                    head(L("Kitaplık", "Library"))
                    row(.liked, L("Beğeniler", "Liked"), "heart")
                    row(.later, L("Sonra izle", "Watch Later"), "bookmark")
                    row(.lists, L("Listelerim", "My Playlists"), "playlist")
                    row(.channels, L("Kanallar", "Channels"), "users")
                    head(L("Koleksiyonlar", "Collections"))
                    ForEach(l.collections) { CollectionRow(collection: $0) }
                    NavRow(title: L("Yeni koleksiyon", "New Collection"), icon: "plus") { model.newCollection() }.foregroundStyle(.secondary)
                }.padding(.top, 4).padding(.bottom, 8)
            }.scrollIndicators(.never)
            VStack(spacing: 0) {
                if !model.signedIn { NavRow(title: L("YouTube'a giriş yap", "Sign In to YouTube"), icon: "user-circle") { model.webTask = .signIn } }
                row(.settings, L("Ayarlar", "Settings"), "settings")
                row(.about, L("Hakkında", "About"), "info-circle")
            }.padding(.top, 6)
        }.padding(.horizontal, 8).padding(.bottom, 8)
    }
    private func head(_ t: String) -> some View { Text(t).fontWeight(.semibold).padding(.horizontal, 12).padding(.top, 18).padding(.bottom, 7).accessibilityAddTraits(.isHeader) }
    private func row(_ s: Section, _ title: String, _ icon: String, _ badge: Int = 0) -> some View { NavRow(title: title, icon: icon, badge: badge, on: model.section == s) { model.show(s) } }
}
struct NavLabel: View {
    let title: String, icon: String
    var badge = 0
    var body: some View { HStack(spacing: 12) { Sym(icon); Text(title).lineLimit(1); Spacer(minLength: 0); if badge > 0 { Text("\(badge)").font(.callout.monospacedDigit()).foregroundStyle(.secondary) } }.padding(.horizontal, 12).frame(height: 36) }
}
struct NavRow: View {
    let title: String, icon: String
    var badge = 0, on = false
    let action: () -> Void
    var body: some View {
        Button(action: action) { NavLabel(title: title, icon: icon, badge: badge) }.buttonStyle(NavStyle(on: on))
            .overlay(alignment: .leading) { if on { Capsule().fill(Color.brand).frame(width: 3, height: 16) } }.accessibilityAddTraits(on ? .isSelected : [])
    }
}
private struct CollectionRow: View {
    @Environment(AppModel.self) private var model
    let collection: Library.Collection
    @State private var name = ""
    @State private var target = false
    @FocusState private var focused: Bool
    static let icons = ["folder", "graduationcap", "book", "star", "flag", "function", "atom", "chevron.left.forwardslash.chevron.right", "character.bubble", "music.note", "paintbrush", "brain"]
    var body: some View {
        let on = model.section == .collection(collection.id)
        Group {
            if model.renaming == collection.id {
                HStack(spacing: 12) { Image(systemName: collection.icon).frame(width: 20); TextField("", text: $name).textFieldStyle(.plain).focused($focused).onSubmit(commit).onExitCommand { model.renaming = nil } }.padding(.horizontal, 12).frame(height: 36).boxed(Layout.small)
                    .onAppear { name = collection.name; DispatchQueue.main.async { focused = true } }.onChange(of: focused) { if !focused { commit() } }
            } else {
                Button { model.show(.collection(collection.id)) } label: {
                    HStack(spacing: 12) { Image(systemName: collection.icon).font(.system(size: 15)).frame(width: 20); Text(collection.name).lineLimit(1); Spacer(minLength: 0); if !collection.items.isEmpty { Text("\(collection.items.count)").font(.callout.monospacedDigit()).foregroundStyle(.secondary) } }.padding(.horizontal, 12).frame(height: 36)
                }.buttonStyle(NavStyle(on: on)).overlay(alignment: .leading) { if on { Capsule().fill(Color.brand).frame(width: 3, height: 16) } }.accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background(target ? Color.brand.opacity(0.25) : .clear, in: .rect(cornerRadius: Layout.small))
        .dropDestination(for: DraggedItem.self) { d, _ in d.filter { $0.item.kind == .video }.forEach { model.add($0.item, to: collection) }; return true } isTargeted: { target = $0 }
        .contextMenu {
            Button(L("Yeniden adlandır", "Rename")) { model.renaming = collection.id }
            Menu(L("Simge", "Icon")) { ForEach(Self.icons, id: \.self) { i in Button { edit { $0.icon = i } } label: { Image(systemName: i) } } }
            Button(L("Yukarı taşı", "Move Up")) { move(-1) }.disabled(place == 0)
            Button(L("Aşağı taşı", "Move Down")) { move(1) }.disabled(place == model.library.collections.count - 1)
            Divider()
            Button(L("Sil", "Delete"), role: .destructive) { model.delete(collection) }
        }
    }
    private var place: Int { model.library.collections.firstIndex { $0.id == collection.id } ?? 0 }
    private func move(_ d: Int) { let k = place; if model.library.collections.indices.contains(k + d) { model.library.collections.swapAt(k, k + d) } }
    private func edit(_ f: (inout Library.Collection) -> Void) { if let k = model.library.collections.firstIndex(where: { $0.id == collection.id }) { f(&model.library.collections[k]) } }
    private func commit() { guard model.renaming == collection.id else { return }; let n = name.trimmingCharacters(in: .whitespaces); if !n.isEmpty { edit { $0.name = n } }; model.renaming = nil }
}

struct MiniPlayer: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayerController.self) private var player
    var body: some View {
        VStack(spacing: 6) {
            PlayerHost(controller: player).aspectRatio(16 / 9, contentMode: .fit).clipShape(.rect(cornerRadius: Layout.small))
            HStack(spacing: 2) {
                Button { model.showPlayer() } label: { VStack(alignment: .leading, spacing: 0) { Text(player.current?.title ?? "").fontWeight(.semibold).lineLimit(1); Text(player.current?.channel ?? "").font(.callout).foregroundStyle(.secondary).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }.buttonStyle(.plain).help(L("Videoya dön", "Back to video")).padding(.leading, 4)
                IconButton(player.paused ? L("Oynat", "Play") : L("Duraklat", "Pause"), player.paused ? "player-play" : "player-pause") { player.toggle() }
                IconButton(L("Kapat", "Close"), "x") { player.close() }
            }
        }.padding(8).frame(width: 336).boxed().shadow(color: .black.opacity(0.22), radius: 18, y: 8)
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
                .padding(.horizontal, 18).padding(.vertical, 11).boxed().shadow(color: .black.opacity(0.16), radius: 14, y: 5)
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
