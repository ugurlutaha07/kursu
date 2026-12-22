import KursuCore
import SwiftUI
import WebKit

struct SettingsView: View {
    @Environment(AppModel.self) private var model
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
                    if model.signedIn { Button(L("Çıkış yap", "Sign Out")) { Task { await model.signOut() } } } else { Button(L("Giriş yap", "Sign In")) { NSApp.keyWindow?.close(); model.webTask = .signIn } }
                } label: { Text(model.signedIn ? L("Giriş yapıldı", "Signed In") : L("Giriş yapılmadı", "Not Signed In")); Text(L("Premium üyeliğin varsa videolar reklamsız oynar.", "With Premium, videos play without ads.")) }
                Toggle(isOn: Binding { model.library.preferences.inBrowser == true } set: { model.library.preferences.inBrowser = $0 }) { Text(L("Videoları tarayıcımda aç", "Open Videos in My Browser")); Text(L("Zaten giriş yaptığın tarayıcı kullanılır. Notlar ve kaldığın yer kaydedilmez.", "Uses the browser you are already signed in to. Notes and progress are not saved.")) }
            }
            SwiftUI.Section(L("Kitaplığın", "Your Library")) {
                LabeledContent { Button(L("Yedekle", "Back Up")) { model.exportLibrary() }; Button(L("Geri yükle", "Restore")) { model.importLibrary() } } label: { Text(L("Yedek", "Backup")); Text(L("Beğenilerin, notların ve koleksiyonların tek dosyada.", "Your likes, notes and collections in one file.")) }
                if model.library.searches?.isEmpty == false { LabeledContent(L("Son aramalar", "Recent Searches")) { Button(L("Temizle", "Clear")) { model.library.searches = nil } } }
            }
        }
        .formStyle(.grouped).frame(width: 560, height: 560)
        .onChange(of: model.library.preferences.theme) { model.applyTheme() }
        .onChange(of: model.library.preferences.strict) { model.dropFeeds(); model.path = [] }
        .onChange(of: model.library.preferences.language) { model.dropFeeds(); model.path = [] }
    }
    @ViewBuilder private func channels(_ title: String, _ key: WritableKeyPath<Library, [Library.Channel]>) -> some View {
        if !model.library[keyPath: key].isEmpty {
            LabeledContent(title) { VStack(alignment: .trailing) { ForEach(model.library[keyPath: key]) { c in HStack { Text(c.name); Button(L("Kaldır", "Remove"), systemImage: "xmark") { model.library[keyPath: key].removeAll { $0.id == c.id }; model.dropFeeds() }.labelStyle(.iconOnly).buttonStyle(.borderless) } } } }
        }
    }
}

/// YouTube'un ve Google'ın kendi sayfaları: giriş, çerez seçimi, doğrulama
struct WebSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let task: AppModel.WebTask
    @State private var host = ""
    @State private var refused = false
    private func visited(_ u: URL) {
        host = u.host() ?? ""
        guard task == .signIn else { return }
        if u.path().contains("/rejected") { refused = true; return }
        if host == "www.youtube.com" { Task { await model.checkAccount(); if model.signedIn { dismiss(); model.say(L("Hesabın bağlandı", "Your account is connected")) } } }
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack { Text(host.isEmpty ? L("Yükleniyor", "Loading") : L("Şu an \(host) sayfasındasın", "You are on \(host)")).foregroundStyle(.secondary); Spacer(); Button(L("Bitti", "Done")) { Task { await finish() } }.keyboardShortcut(.defaultAction) }.padding(14)
            Divider()
            if refused {
                ContentUnavailableView { Label(L("Google bu pencerede girişi kabul etmedi", "Google refused sign-in in this window"), systemImage: "person.crop.circle.badge.xmark") } description: { Text(L("Google bazı hesaplarda uygulama içi girişe izin vermiyor. Premium'unu kullanmak için videoları zaten giriş yaptığın tarayıcıda açabilirsin.", "For some accounts Google does not allow sign-in inside apps. To use your Premium, you can open videos in the browser you are already signed in to.")) } actions: {
                    Button(L("Videoları tarayıcımda aç", "Open Videos in My Browser")) { model.library.preferences.inBrowser = true; dismiss(); model.say(L("Videolar tarayıcında açılacak", "Videos will open in your browser")) }.buttonStyle(.borderedProminent)
                    Button(L("Yeniden dene", "Try Again")) { refused = false }
                }
            } else {
                Web(url: url, visited: visited)
                if task == .signIn { Divider(); Text(L("Şifreni yalnızca Google'ın kendi sayfası görür, Kürsü görmez. Geçiş anahtarı sorulursa \"Başka bir yöntem dene\" deyip şifrenle gir.", "Only Google's own page sees your password, Kürsü does not. If it asks for a passkey, choose \"Try another way\" and use your password.")).font(.callout).foregroundStyle(.secondary).padding(12) }
            }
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
        await model.checkAccount(); dismiss()
    }
    private struct Web: NSViewRepresentable {
        let url: URL
        let visited: (URL) -> Void
        final class Guide: NSObject, WKNavigationDelegate {
            var update: (URL) -> Void = { _ in }
            var watch: NSKeyValueObservation?
            func webView(_ w: WKWebView, didFinish n: WKNavigation!) { if let u = w.url { update(u) } }
            func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy { a.targetFrame?.isMainFrame != false && a.request.url.map(PlayerController.isYouTube) == false ? .cancel : .allow }
        }
        func makeCoordinator() -> Guide { Guide() }
        func makeNSView(context: Context) -> WKWebView { let w = WKWebView()
            #if DEBUG
            if Tour.isOn { w.setValue(false, forKey: "windowOcclusionDetectionEnabled") }
            #endif
            context.coordinator.update = visited; context.coordinator.watch = w.observe(\.url) { [weak c = context.coordinator] w, _ in MainActor.assumeIsolated { if let u = w.url { c?.update(u) } } }; w.navigationDelegate = context.coordinator; w.load(URLRequest(url: url)); return w }
        func updateNSView(_ w: WKWebView, context: Context) {}
    }
}
