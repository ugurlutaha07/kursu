import KursuCore
import SwiftUI
import WebKit

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var signedIn = false
    var body: some View {
        @Bindable var model = model
        Form {
            SwiftUI.Section(L("Süzgeç", "Filter")) {
                Picker(selection: $model.library.preferences.strict) { Text(L("Dengeli", "Balanced")).tag(false); Text(L("Sıkı", "Strict")).tag(true) } label: {
                    Text(L("Düzey", "Level")); Text(model.library.preferences.strict ? L("Yalnızca YouTube'un Eğitim kategorisi, kurslar ve teknoloji dersleri.", "Only YouTube's Education category, courses and technology lessons.") : L("Eğitim ve bilim içerikleri, ayrıca başlığından ders olduğu anlaşılan diğer videolar.", "Education and science, plus other videos whose title is clearly a lesson."))
                }.pickerStyle(.segmented)
                channels(L("Her zaman izinli kanallar", "Always Allowed Channels"), \.trusted); channels(L("Gizli kanallar", "Hidden Channels"), \.blocked)
                if !model.library.hidden.isEmpty { LabeledContent(L("Gizlediğin videolar", "Hidden Videos")) { Text("\(model.library.hidden.count)"); Button(L("Hepsini geri getir", "Restore All")) { model.library.hidden = []; model.dropFeeds() } } }
            }
            SwiftUI.Section(L("Görünüm", "Appearance")) {
                Picker(L("Tema", "Theme"), selection: $model.library.preferences.theme) { Text(L("Sistem", "System")).tag("system"); Text(L("Açık", "Light")).tag("light"); Text(L("Koyu", "Dark")).tag("dark") }.pickerStyle(.segmented)
                Toggle(isOn: $model.library.preferences.covers) { Text(L("Kapak görselleri", "Thumbnails")); Text(L("Kapatırsan videolar yalnızca yazı olarak listelenir.", "Turn off to list videos as text only.")) }
                Picker(L("Dil", "Language"), selection: $model.library.preferences.language) { Text("Türkçe").tag(Language.tr); Text("English").tag(Language.en) }
            }
            SwiftUI.Section(L("YouTube hesabı", "YouTube Account")) {
                LabeledContent {
                    if signedIn { Button(L("Çıkış yap", "Sign Out")) { Task { await signOut() } } } else { Button(L("Giriş yap", "Sign In")) { NSApp.keyWindow?.close(); model.webTask = .signIn } }
                } label: { Text(signedIn ? L("Giriş yapıldı", "Signed In") : L("Giriş yapılmadı", "Not Signed In")); Text(signedIn ? L("Premium üyeliğin varsa videolar reklamsız oynar.", "With Premium, videos play without ads.") : L("Giriş yapmadan da kullanabilirsin. Reklamlar YouTube'daki gibi oynar.", "You can use Kürsü without signing in. Ads play as they do on YouTube.")) }
            }
            SwiftUI.Section { Text(L("Kürsü bağımsız bir projedir; YouTube veya Google ile bağlantılı değildir.", "Kürsü is an independent project, not affiliated with YouTube or Google.")).font(.callout).foregroundStyle(.secondary) }
        }
        .formStyle(.grouped).frame(width: 560, height: 560)
        .task { signedIn = await WKWebsiteDataStore.default().httpCookieStore.allCookies().contains { $0.name == "SAPISID" && $0.domain.hasSuffix("youtube.com") } }
        .onChange(of: model.library.preferences.theme) { model.applyTheme() }
        .onChange(of: model.library.preferences.strict) { model.dropFeeds(); model.path = [] }
        .onChange(of: model.library.preferences.language) { model.dropFeeds(); model.path = [] }
    }
    @ViewBuilder private func channels(_ title: String, _ key: WritableKeyPath<Library, [Library.Channel]>) -> some View {
        if !model.library[keyPath: key].isEmpty {
            LabeledContent(title) { VStack(alignment: .trailing) { ForEach(model.library[keyPath: key]) { c in HStack { Text(c.name); Button(L("Kaldır", "Remove"), systemImage: "xmark") { model.library[keyPath: key].removeAll { $0.id == c.id }; model.dropFeeds() }.labelStyle(.iconOnly).buttonStyle(.borderless) } } } }
        }
    }
    private func signOut() async {
        let s = WKWebsiteDataStore.default(); model.player.close()
        await s.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast); signedIn = false
    }
}

/// YouTube'un ve Google'ın kendi sayfaları: giriş, çerez seçimi, doğrulama
struct WebSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let task: AppModel.WebTask
    @State private var host = ""
    var body: some View {
        VStack(spacing: 0) {
            HStack { Text(host.isEmpty ? L("Yükleniyor", "Loading") : L("Şu an \(host) sayfasındasın", "You are on \(host)")).foregroundStyle(.secondary); Spacer(); Button(L("Bitti", "Done")) { Task { await finish() } }.keyboardShortcut(.defaultAction) }.padding(14)
            Divider()
            Web(url: url, host: $host)
        }.frame(width: 880, height: 640)
    }
    private var url: URL {
        task == .signIn ? URL(string: "https://accounts.google.com/ServiceLogin?service=youtube&hl=\(model.lang.rawValue)&continue=https%3A%2F%2Fwww.youtube.com%2Fsignin%3Faction_handle_signin%3Dtrue%26app%3Ddesktop%26next%3D%252F")! : URL(string: "https://www.youtube.com/results?search_query=ders&hl=\(model.lang.rawValue)")!
    }
    private func finish() async {
        if task == .check {                                    // çerez seçimi ve doğrulama arama isteklerinde de geçerli olsun
            for c in await WKWebsiteDataStore.default().httpCookieStore.allCookies() where c.domain.hasSuffix("youtube.com") { model.client.cookies.setCookie(c) }
            model.reload()
        }
        dismiss()
    }
    private struct Web: NSViewRepresentable {
        let url: URL
        @Binding var host: String
        final class Guide: NSObject, WKNavigationDelegate {
            var update: (String) -> Void = { _ in }
            func webView(_ w: WKWebView, didCommit n: WKNavigation!) { update(w.url?.host() ?? "") }
            func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy { a.targetFrame?.isMainFrame != false && a.request.url.map(PlayerController.isYouTube) == false ? .cancel : .allow }
        }
        func makeCoordinator() -> Guide { Guide() }
        func makeNSView(context: Context) -> WKWebView { let w = WKWebView(); context.coordinator.update = { host = $0 }; w.navigationDelegate = context.coordinator; w.load(URLRequest(url: url)); return w }
        func updateNSView(_ w: WKWebView, context: Context) {}
    }
}
