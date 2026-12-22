import AppKit
import KursuCore
import SwiftUI

/// Bütün platformlarda aynı çizgi simgeler. "t:" ile başlayanlar harf gösterir.
struct Sym: View {
    let name: String
    var size: CGFloat = 20
    init(_ name: String, size: CGFloat = 20) { self.name = name; self.size = size }
    var body: some View {
        if name.hasPrefix("t:") { Text(name.dropFirst(2)).font(.system(size: size * 0.7, weight: .semibold)).frame(width: size, height: size).accessibilityHidden(true) }
        else if let i = Self.image(name) { Image(nsImage: i).resizable().renderingMode(.template).frame(width: size, height: size).accessibilityHidden(true) }
    }
    @MainActor private static var cache: [String: NSImage] = [:]
    @MainActor private static func image(_ n: String) -> NSImage? {
        if let i = cache[n] { return i }
        let full = n.hasSuffix("-filled"), star = n == "star-filled"
        guard let p = IconData.paths[star ? "star" : n] else { return nil }
        let paint = full && !star ? "fill=\"#000\"" : "fill=\"\(star ? "#000" : "none")\" stroke=\"#000\" stroke-width=\"1.75\" stroke-linecap=\"round\" stroke-linejoin=\"round\""
        guard let i = NSImage(data: Data("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" \(paint)>\(p)</svg>".utf8)) else { return nil }
        i.isTemplate = true; cache[n] = i; return i
    }
}
extension Label where Title == Text, Icon == Sym {
    @MainActor init(_ title: String, icon: String, size: CGFloat = 18) { self.init { Text(title) } icon: { Sym(icon, size: size) } }
}
extension Topic { var symbol: String { IconData.topics[id] ?? "book" } }
extension Topic.Sub { var symbol: String { IconData.topics[id] ?? "book" } }

extension Color {
    static let line = Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .white.withAlphaComponent(0.09) : .black.withAlphaComponent(0.09) })
    static let edge = Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .white.withAlphaComponent(0.07) : .black.withAlphaComponent(0.17) })
    static let hover = Color.primary.opacity(0.06)
}
extension View {
    /// Kart ve satır kutusu: düz zemin, ince kenar
    func boxed(_ radius: CGFloat = Layout.panel, fill: Color = .paper) -> some View { background(fill, in: .rect(cornerRadius: radius)).overlay { RoundedRectangle(cornerRadius: radius).strokeBorder(Color.line) } }
    func field() -> some View { textFieldStyle(.plain).padding(.horizontal, 10).frame(height: Layout.control).boxed(Layout.small) }
}

/// Uygulamanın düğmesi: ince kenarlı; ana eylemde dolu.
struct KButton: ButtonStyle {
    var main = false
    func makeBody(configuration c: Configuration) -> some View { Face(c: c, main: main) }
    private struct Face: View {
        let c: ButtonStyleConfiguration, main: Bool
        @Environment(\.isEnabled) private var enabled
        @Environment(\.colorScheme) private var scheme
        @State private var hover = false
        var body: some View {
            c.label.labelStyle(Row()).lineLimit(1).fontWeight(.medium).foregroundStyle(main ? (scheme == .dark ? Color(nsColor: NSColor(rgb: 0x3A0716)) : .white) : c.role == .destructive ? .red : .primary)
                .padding(.horizontal, 13).frame(minHeight: Layout.control)
                .background(main ? Color.brand : .paper, in: .rect(cornerRadius: Layout.small))
                .overlay { RoundedRectangle(cornerRadius: Layout.small).fill(Color.primary.opacity(c.isPressed ? 0.09 : hover && enabled ? 0.045 : 0)) }
                .overlay { if !main { RoundedRectangle(cornerRadius: Layout.small).strokeBorder(LinearGradient(colors: [.line, .edge], startPoint: .init(x: 0, y: 0.9), endPoint: .bottom)) } }
                .opacity(enabled ? 1 : 0.4).contentShape(.rect).onHover { hover = $0 }
        }
    }
    struct Row: LabelStyle { func makeBody(configuration c: Configuration) -> some View { HStack(spacing: 7) { c.icon; c.title } } }
}
extension ButtonStyle where Self == KButton { static var app: KButton { KButton() }; static var main: KButton { KButton(main: true) } }

/// Yalnız simgeli düğme; adı ipucunda ve ekran okuyucuda.
struct IconButton: View {
    let title: String, icon: String
    var on = false, size: CGFloat = 18
    let action: () -> Void
    init(_ title: String, _ icon: String, on: Bool = false, size: CGFloat = 18, action: @escaping () -> Void) { self.title = title; self.icon = icon; self.on = on; self.size = size; self.action = action }
    var body: some View { Button(action: action) { Sym(icon, size: size) }.buttonStyle(GhostStyle(on: on)).help(title).accessibilityLabel(title) }
}
struct GhostStyle: ButtonStyle {
    var on = false
    func makeBody(configuration c: Configuration) -> some View { Face(c: c, on: on) }
    private struct Face: View {
        let c: ButtonStyleConfiguration, on: Bool
        @Environment(\.isEnabled) private var enabled
        @State private var hover = false
        var body: some View {
            c.label.foregroundStyle(on ? Color.brand : .primary).frame(width: Layout.control, height: Layout.control)
                .background(Color.primary.opacity(c.isPressed ? 0.11 : hover && enabled ? 0.06 : 0), in: .rect(cornerRadius: Layout.small)).opacity(enabled ? 1 : 0.35).contentShape(.rect).onHover { hover = $0 }
        }
    }
}

struct Seg<V: Hashable>: View {
    @Binding var value: V
    let options: [(V, String)]
    var wide = false
    init(_ value: Binding<V>, wide: Bool = false, _ options: [(V, String)]) { _value = value; self.wide = wide; self.options = options }
    var body: some View {
        HStack(spacing: 4) { ForEach(options, id: \.0) { v, t in Button { value = v } label: { Text(t).frame(maxWidth: wide ? .infinity : nil) }.buttonStyle(Tab(on: v == value)).accessibilityAddTraits(v == value ? .isSelected : []) } }
    }
    private struct Tab: ButtonStyle {
        let on: Bool
        func makeBody(configuration c: Configuration) -> some View { Face(c: c, on: on) }
        struct Face: View {
            let c: ButtonStyleConfiguration, on: Bool
            @State private var hover = false
            var body: some View {
                c.label.fontWeight(.medium).lineLimit(1).padding(.horizontal, 13).frame(height: Layout.control)
                    .background(on || hover ? Color.hover : .clear, in: .rect(cornerRadius: Layout.small)).background(on ? Color.paper : .clear, in: .rect(cornerRadius: Layout.small))
                    .overlay { if on { RoundedRectangle(cornerRadius: Layout.small).strokeBorder(LinearGradient(colors: [.line, .edge], startPoint: .init(x: 0, y: 0.9), endPoint: .bottom)) } }
                    .contentShape(.rect).onHover { hover = $0 }
            }
        }
    }
}

/// Açılır seçim düğmesi
struct Choice<V: Hashable>: View {
    let title: String
    @Binding var value: V
    let options: [(V, String)]
    init(_ title: String, _ value: Binding<V>, _ options: [(V, String)]) { self.title = title; _value = value; self.options = options }
    var body: some View {
        Menu { Picker(title, selection: $value) { ForEach(options, id: \.0) { Text($1).tag($0) } }.pickerStyle(.inline).labelsHidden() } label: { Text(options.first { $0.0 == value }?.1 ?? title) }
            .menuStyle(.button).fixedSize().accessibilityLabel(title)
    }
}

/// Üst çubuk pencere başlığının yerindedir; kırmızı, sarı, yeşil düğmeler onun ortasına oturur.
struct WindowFrame: NSViewRepresentable {
    /// Sayfa değişince sistem başlığı yeniden yerleştirir; bu değer değiştikçe düğmeler de ortalanır.
    let page: Int
    final class V: NSView {
        private var title: NSKeyValueObservation?
        override func viewDidMoveToWindow() {
            guard let window else { return }
            for n in [NSWindow.didResizeNotification, NSWindow.didExitFullScreenNotification, NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification, NSWindow.didUpdateNotification] { NotificationCenter.default.addObserver(self, selector: #selector(place), name: n, object: window) }
            title = window.observe(\.title) { [weak self] _, _ in DispatchQueue.main.async { self?.follow() } }
            follow(); DispatchQueue.main.async { window.makeFirstResponder(nil) }
        }
        /// Tema değişince sistem düğmeleri yeniden kurar.
        override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); follow(); DispatchQueue.main.async { [weak self] in self?.follow() } }
        /// Pencere başlığı kendi yerleşimini yenileyince düğmeler geri kayar; o anda yeniden ortalanır.
        func follow() {
            NotificationCenter.default.removeObserver(self, name: NSView.frameDidChangeNotification, object: nil)
            if let b = window?.standardWindowButton(.closeButton) { for v in [b, b.superview, b.superview?.superview].compactMap({ $0 }) { v.postsFrameChangedNotifications = true; NotificationCenter.default.addObserver(self, selector: #selector(place), name: NSView.frameDidChangeNotification, object: v) } }
            place()
        }
        override func viewWillMove(toWindow w: NSWindow?) { if w !== window { NotificationCenter.default.removeObserver(self) } }
        @objc private func place() {
            guard let window, !window.styleMask.contains(.fullScreen), let close = window.standardWindowButton(.closeButton), let title = close.superview, let bar = title.superview, let frame = bar.superview else { return }
            let h = Layout.top, r = NSRect(x: 0, y: frame.bounds.height - h, width: frame.bounds.width, height: h)
            if bar.frame != r { bar.frame = r }
            if title.frame != bar.bounds { title.frame = bar.bounds }
            for (k, b) in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].compactMap(window.standardWindowButton).enumerated() {
                let p = NSPoint(x: 18 + CGFloat(k) * 22, y: (h - b.frame.height) / 2); if b.frame.origin != p { b.setFrameOrigin(p) }
            }
        }
    }
    func makeNSView(context: Context) -> V { V() }
    func updateNSView(_ v: V, context: Context) { DispatchQueue.main.async { v.follow() } }
}

/// Boş yerinden tutunca pencere taşınır, çift tıklayınca sistemdeki ayar neyse o olur.
private struct DragArea: NSViewRepresentable {
    final class V: NSView {
        override func mouseDown(with e: NSEvent) {
            guard e.clickCount == 2 else { window?.performDrag(with: e); return }
            if UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") == "Minimize" { window?.performMiniaturize(nil) } else { window?.performZoom(nil) }
        }
    }
    func makeNSView(context: Context) -> V { V() }
    func updateNSView(_ v: V, context: Context) {}
}
/// Üst çubuk: ad, geri ve arama
struct TopBar: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        ZStack {
            DragArea()
            HStack(spacing: 6) {
                IconButton(L("Geri", "Back"), "arrow-left") { model.back() }.disabled(model.path.isEmpty)
                Text("Kürsü").fontWeight(.semibold).allowsHitTesting(false)
                Spacer()
                if model.path.last == .watch { IconButton(L("Yan panel", "Side Panel"), "layout-sidebar-right", on: model.showSide) { model.showSide.toggle() } }
            }.padding(.leading, 88).padding(.trailing, 10)
            SearchField().frame(maxWidth: 440).padding(.horizontal, 190)
        }.frame(height: Layout.top)
    }
}
struct SearchField: View {
    @Environment(AppModel.self) private var model
    @FocusState private var focused: Bool
    var body: some View {
        @Bindable var model = model
        HStack(spacing: 8) {
            Sym("search", size: 17).foregroundStyle(.secondary)
            TextField(L("Ne öğrenmek istersen yaz", "Type what you want to learn"), text: $model.query).textFieldStyle(.plain).focused($focused)
                .onSubmit { focused = false; model.search(model.query) }
                .onExitCommand { focused = false; NSApp.keyWindow?.makeFirstResponder(nil) }
                .onKeyPress(.downArrow) { move(1) }.onKeyPress(.upArrow) { move(-1) }
            if !model.query.isEmpty { Button { model.query = ""; focused = true } label: { Sym("x", size: 15) }.buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel(L("Temizle", "Clear")) }
        }
        .padding(.horizontal, 10).frame(height: Layout.control).background(Color.paper, in: .rect(cornerRadius: Layout.small))
        .overlay { RoundedRectangle(cornerRadius: Layout.small).strokeBorder(Color.line) }
        .overlay(alignment: .bottom) { (focused ? Color.brand : Color.primary.opacity(0.4)).frame(height: focused ? 2 : 1) }
        .clipShape(.rect(cornerRadius: Layout.small))
        // Oynatıcı ekrandan kalkınca sistem odağı buraya taşımasın
        .onChange(of: model.path) { focused = false; DispatchQueue.main.async { focused = false; NSApp.mainWindow?.makeFirstResponder(nil) } }
        .onChange(of: model.searching) { if model.searching { focused = true } }
        .onChange(of: focused) { model.searching = focused; model.pick = nil }
        .onChange(of: model.query) { if model.pick.map({ model.hints.indices.contains($0) && model.hints[$0].text == model.query }) != true { model.pick = nil } }
    }
    private func move(_ d: Int) -> KeyPress.Result {
        let h = model.hints; guard !h.isEmpty else { return .ignored }
        let n = ((model.pick ?? (d > 0 ? -1 : h.count)) + d + h.count) % h.count, t = h[n].text
        model.typed = model.typed ?? model.query; model.pick = n; model.query = t; return .handled
    }
}
/// Arama kutusunun altında son aramalar ve uyan konular
struct SearchHints: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if model.searching, !model.hints.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(model.hints.enumerated()), id: \.offset) { n, h in
                    Button { model.searching = false; model.query = h.text; NSApp.keyWindow?.makeFirstResponder(nil); model.search(h.text) } label: {
                        HStack(spacing: 11) { Sym(h.icon, size: 17).foregroundStyle(.secondary); Text(h.text).lineLimit(1); Spacer(minLength: 0) }.padding(.horizontal, 11).frame(height: 34).contentShape(.rect)
                    }.buttonStyle(NavStyle(on: model.pick == n))
                }
            }.padding(4).boxed(Layout.panel).shadow(color: .black.opacity(0.18), radius: 14, y: 6).frame(maxWidth: 440).padding(.horizontal, 190).padding(.top, Layout.top - 2)
        }
    }
}
struct NavStyle: ButtonStyle {
    let on: Bool
    func makeBody(configuration c: Configuration) -> some View { Face(c: c, on: on) }
    private struct Face: View {
        let c: ButtonStyleConfiguration, on: Bool
        @State private var hover = false
        var body: some View { c.label.background(on || hover ? Color.hover : .clear, in: .rect(cornerRadius: Layout.small)).contentShape(.rect).onHover { hover = $0 } }
    }
}
