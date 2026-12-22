import KursuCore
import SwiftUI

struct WatchView: View {
    enum Side { case lessons, notes }
    @Environment(AppModel.self) private var model
    @Environment(PlayerController.self) private var player
    @State private var side = Side.notes
    var body: some View {
        @Bindable var model = model
        HStack(spacing: 0) {
            GeometryReader { g in
                let width = max(320, min(g.size.width, (g.size.height - 116) * 16 / 9))
                VStack(alignment: .leading, spacing: 14) {
                    ZStack {
                        PlayerHost(controller: player)
                        if player.ended { EndCard() } else if let e = player.error { TroubleCard(text: e) }
                    }
                    .frame(width: width, height: width * 9 / 16).frame(maxWidth: .infinity).background(.black)
                    if let i = player.current { details(i).padding(.horizontal, 20) }
                }.frame(maxHeight: .infinity, alignment: .top)
            }
            if model.showSide { Divider(); panel.frame(width: 310) }
        }
        .navigationTitle(player.current?.title ?? "")
        .toolbar { ToolbarItem { Button { model.showSide.toggle() } label: { Label(L("Yan panel", "Side Panel"), systemImage: "sidebar.right") } } }
        .onAppear { side = player.queue == nil ? .notes : .lessons }
        .onChange(of: player.queue) { if player.queue == nil { side = .notes } }
        .onChange(of: model.noteFocus) { side = .notes }
    }
    private func details(_ i: Item) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(i.title).font(.title3.weight(.semibold)).lineLimit(1).textSelection(.enabled)
                Spacer()
                if !model.signedIn { Button(player.isAd ? L("Premium'un varsa giriş yap", "Have Premium? Sign In") : L("Giriş yap", "Sign In")) { model.webTask = .signIn }.buttonStyle(.plain).fontWeight(.medium).foregroundStyle(Color.brand) }
            }
            HStack(spacing: 8) {
                if let c = i.channelRef { Button(c.name) { model.path.append(.channel(c)) }.buttonStyle(.plain).foregroundStyle(.secondary) } else { Text(i.channel).foregroundStyle(.secondary) }
                Spacer(minLength: 12)
                Menu {
                    ForEach([0.5, 0.75, 1, 1.25, 1.5, 1.75, 2], id: \.self) { r in Toggle(rateName(r), isOn: Binding { player.rate == r } set: { _ in player.setRate(r); model.library.preferences.rate = r }) }
                } label: { Text(rateName(player.rate)).monospacedDigit() }.fixedSize().help(L("Oynatma hızı", "Playback speed"))
                Button { player.pictureInPicture() } label: { Label(L("Küçük pencerede izle", "Picture in Picture"), systemImage: "pip.enter") }.labelStyle(.iconOnly).help(L("Küçük pencerede izle", "Picture in Picture"))
                Button { model.toggleLike(i) } label: { Label(L("Beğen", "Like"), systemImage: model.isLiked(i) ? "heart.fill" : "heart").foregroundStyle(model.isLiked(i) ? Color.brand : .primary) }
                Button { model.toggleLater(i) } label: { Label(L("Sonra izle", "Watch Later"), systemImage: model.isLater(i) ? "bookmark.fill" : "bookmark") }.labelStyle(.iconOnly).help(L("Sonra izle", "Watch Later"))
                Menu { CollectionPicker(item: i) } label: { Label(L("Koleksiyona ekle", "Add to Collection"), systemImage: "folder.badge.plus") }.labelStyle(.iconOnly).fixedSize().help(L("Koleksiyona ekle", "Add to collection"))
                Menu { ItemMenu(item: i) } label: { Label(L("Diğer", "More"), systemImage: "ellipsis") }.labelStyle(.iconOnly).menuIndicator(.hidden).fixedSize()
            }.controlSize(.large)
        }
    }
    private func rateName(_ r: Double) -> String { r.formatted(.number.locale(Locale(identifier: model.lang.rawValue))) + "×" }
    private var panel: some View {
        VStack(spacing: 0) {
            if player.queue != nil {
                Picker("", selection: $side) { Text(L("Videolar", "Videos")).tag(Side.lessons); Text(L("Notlar", "Notes")).tag(Side.notes) }.pickerStyle(.segmented).labelsHidden().padding(12)
            }
            if side == .lessons, let q = player.queue { lessons(q) } else { NotesPanel() }
        }
    }
    private func lessons(_ q: PlayerController.Queue) -> some View {
        ScrollViewReader { r in
            ScrollView { LazyVStack(spacing: 0) { ForEach(Array(q.items.enumerated()), id: \.element.id) { n, i in LessonRow(item: i, number: n + 1, current: i.id == player.current?.id, compact: true) { model.play(i, in: q) }.id(i.id) } }.padding(.horizontal, 8).padding(.bottom, 12) }
                .onAppear { if let c = player.current { r.scrollTo(c.id, anchor: .center) } }
        }
    }
}

private struct TroubleCard: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayerController.self) private var player
    let text: String
    var body: some View {
        VStack(spacing: 12) {
            Text(player.refused ? L("YouTube bu videoyu açmadı", "YouTube did not open this video") : L("Video oynatılamadı", "The video could not be played")).font(.title(26))
            if !text.isEmpty { Text(text).opacity(0.75).multilineTextAlignment(.center).lineLimit(4) }
            if player.refused, !model.signedIn { Text(L("YouTube, giriş yapmadan izlemeyi bir süreliğine sınırlayabiliyor. Hesabınla giriş yap ya da biraz sonra yeniden dene.", "YouTube sometimes limits watching without an account for a while. Sign in, or try again later.")).multilineTextAlignment(.center) }
            HStack {
                if player.refused, !model.signedIn { Button(L("Giriş yap", "Sign In")) { model.webTask = .signIn }.buttonStyle(.borderedProminent) }
                if let i = player.current {
                    Button(L("Yeniden dene", "Try Again")) { model.play(i, in: player.queue, at: player.time) }
                    Button(L("Tarayıcıda aç", "Open in Browser")) { NSWorkspace.shared.open(i.url) }
                }
            }.padding(.top, 4)
        }.controlSize(.large).foregroundStyle(.white).padding(28).frame(maxWidth: .infinity, maxHeight: .infinity).background(.black).environment(\.colorScheme, .dark)
    }
}

private struct EndCard: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayerController.self) private var player
    var body: some View {
        VStack(spacing: 14) {
            Text(L("Video bitti", "Finished")).font(.title(30))
            if let n = player.next {
                Text(n.title).opacity(0.8).lineLimit(2).multilineTextAlignment(.center)
                Button { model.play(n, in: player.queue) } label: { Label(L("Sonraki video", "Next Video"), systemImage: "play.fill") }.buttonStyle(.borderedProminent)
            }
            if let i = player.current {
                HStack {
                    Button(L("Baştan izle", "Watch Again")) { model.play(i, at: 0) }
                    if model.library.reviews[i.id] == nil { Button(L("Tekrara ekle", "Add to Review")) { model.library.startReview(i); model.say(L("1, 7 ve 30 gün sonra hatırlatılacak", "It will come back after 1, 7 and 30 days")) }.help(L("1, 7 ve 30 gün sonra Tekrar listende görünür", "Appears in Review after 1, 7 and 30 days")) }
                }
            }
        }
        .controlSize(.large).foregroundStyle(.white).padding(28).frame(maxWidth: .infinity, maxHeight: .infinity).background(.black.opacity(0.92)).environment(\.colorScheme, .dark)
    }
}

private struct NotesPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayerController.self) private var player
    @State private var text = ""
    @State private var moment: Int?
    @FocusState private var focused: Bool
    var body: some View {
        let notes = player.current.flatMap { model.library.notebooks[$0.id]?.notes } ?? []
        VStack(spacing: 0) {
            if notes.isEmpty {
                VStack(alignment: .leading, spacing: 6) { Text(L("Bu videoda not yok", "No Notes for This Video")).font(.headline); Text(L("Notun, yazmaya başladığın dakikayla kaydedilir. Dakikaya tıklayınca video oraya gider.", "A note is saved with the minute you started writing it. Click the time to jump back.")).foregroundStyle(.secondary) }.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                ScrollView { LazyVStack(alignment: .leading, spacing: 0) { ForEach(notes) { n in NoteRow(note: n) { player.seek(Double(n.time)) } delete: { if let i = player.current { model.library.removeNote(n.id, from: i.id) } } } }.padding(.horizontal, 14).padding(.vertical, 6) }
            }
            VStack(alignment: .trailing, spacing: 8) {
                TextField(L("\(clock(moment ?? Int(player.time))) anına not yaz", "Write a note at \(clock(moment ?? Int(player.time)))"), text: $text, axis: .vertical).lineLimit(3...8).textFieldStyle(.plain).focused($focused).padding(10).background(Color.paper, in: .rect(cornerRadius: Layout.item, style: .continuous)).overlay { RoundedRectangle(cornerRadius: Layout.item, style: .continuous).strokeBorder(focused ? AnyShapeStyle(Color.brand) : AnyShapeStyle(.separator)) }
                    .onSubmit(add).onChange(of: text) { if text.isEmpty { moment = nil } else if moment == nil { moment = Int(player.time) } }
                Button(L("Not ekle", "Add Note"), action: add).buttonStyle(.borderedProminent).disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }.padding(14)
        }
        .onAppear { if model.noteFocus > 0 { focused = true } }.onChange(of: model.noteFocus) { focused = true }
    }
    private func add() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines); guard !t.isEmpty, let i = player.current else { return }
        model.library.addNote(t, at: moment ?? Int(player.time), to: i); text = ""; moment = nil; focused = true
    }
}
struct NoteRow: View {
    let note: Library.Note, open: () -> Void
    var delete: (() -> Void)?
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Button(clock(note.time), action: open).buttonStyle(.plain).font(.callout.weight(.semibold).monospacedDigit()).foregroundStyle(Color.brand).frame(minWidth: 42, alignment: .leading)
            Text(note.text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.vertical, 8).contextMenu { if let delete { Button(L("Sil", "Delete"), role: .destructive, action: delete) } }
    }
}
