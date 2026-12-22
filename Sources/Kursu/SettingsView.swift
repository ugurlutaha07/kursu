import KursuCore
import SwiftUI
import WebKit

/// Ayarlar ve Hakkında'nın kartı: düz zemin, tek ve eşit kalınlıkta kenar
struct Card<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).fontWeight(.semibold).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content }.boxed()
        }
    }
}
private struct Line<Control: View>: View {
    let title: String
    var note = "", first = false
    @ViewBuilder var control: Control
    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 1) { Text(title); if !note.isEmpty { Text(note).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) } }
            Spacer(minLength: 12); control
        }.padding(.horizontal, 16).padding(.vertical, 9).frame(minHeight: 50).overlay(alignment: .top) { if !first { Color.line.frame(height: 1).padding(.horizontal, 16) } }
    }
}

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        let l = model.library
        Screen(title: L("Ayarlar", "Settings"), width: 756) {} content: {
            Card(title: L("Hesap", "Account")) {
                Line(title: model.signedIn ? L("Hesap bağlı", "Signed In") : L("YouTube hesabın", "Your YouTube account"), note: L("Giriş Google'ın kendi sayfasında yapılır. Premium'un varsa videolar reklamsız oynar.", "You sign in on Google's own page. With Premium, videos play without ads."), first: true) {
                    if model.signedIn { Button(L("Çıkış yap", "Sign Out")) { Task { await model.signOut() } } } else { Button(L("Giriş yap", "Sign In")) { model.webTask = .signIn }.buttonStyle(.main) }
                }
                Line(title: L("Videoları tarayıcımda aç", "Open Videos in My Browser"), note: L("Zaten giriş yaptığın tarayıcı kullanılır. Notlar ve kaldığın yer kaydedilmez.", "Uses the browser you are already signed in to. Notes and progress are not saved.")) { Flip(L("Videoları tarayıcımda aç", "Open Videos in My Browser"), Binding { l.preferences.inBrowser == true } set: { model.library.preferences.inBrowser = $0 }) }
            }
            Card(title: L("Görünüm", "Appearance")) {
                Line(title: L("Dil", "Language"), first: true) { Seg($model.library.preferences.language, [(.tr, "Türkçe"), (.en, "English")]) }
                Line(title: L("Tema", "Theme")) { Seg($model.library.preferences.theme, [("system", L("Sistem", "System")), ("light", L("Açık", "Light")), ("dark", L("Koyu", "Dark"))]) }
                Line(title: L("Kapak görselleri", "Thumbnails"), note: L("Kapatırsan videolar yalnızca yazı olarak listelenir.", "Turn off to list videos as text only.")) { Flip(L("Kapak görselleri", "Thumbnails"), $model.library.preferences.covers) }
            }
            Card(title: L("Süzgeç", "Filter")) {
                Line(title: L("Düzey", "Level"), note: l.preferences.strict ? L("Yalnızca YouTube'un Eğitim kategorisi, kurslar ve teknoloji dersleri.", "Only YouTube's Education category, courses and technology lessons.") : L("Eğitim ve bilim içerikleri, ayrıca başlığından ders olduğu anlaşılan diğer videolar.", "Education and science, plus other videos whose title is clearly a lesson."), first: true) { Seg($model.library.preferences.strict, [(false, L("Dengeli", "Balanced")), (true, L("Sıkı", "Strict"))]) }
                if !l.hidden.isEmpty { Line(title: L("Gizlediğin videolar: \(l.hidden.count)", "Hidden videos: \(l.hidden.count)")) { Button(L("Hepsini geri getir", "Restore All")) { model.library.hidden = []; model.dropFeeds() } } }
            }
            channels(L("Her zaman izinli kanallar", "Always Allowed Channels"), \.trusted); channels(L("Gizli kanallar", "Hidden Channels"), \.blocked)
            Card(title: L("Kitaplığın", "Your Library")) {
                Line(title: L("Yedek", "Backup"), note: L("Beğenilerin, notların ve koleksiyonların tek dosyada. Diğer cihazlardaki Kürsü de açabilir.", "Your likes, notes and collections in one file. Kürsü on your other devices can open it too."), first: true) { HStack { Button(L("Yedekle", "Back Up")) { model.exportLibrary() }; Button(L("Geri yükle", "Restore")) { model.importLibrary() } } }
                if l.searches?.isEmpty == false { Line(title: L("Son aramalar", "Recent Searches")) { Button(L("Temizle", "Clear")) { model.library.searches = nil } } }
            }
        }
        .onChange(of: model.library.preferences.theme) { model.applyTheme() }
        .onChange(of: model.library.preferences.strict) { model.dropFeeds() }
        .onChange(of: model.library.preferences.language) { model.dropFeeds() }
    }
    @ViewBuilder private func channels(_ title: String, _ key: WritableKeyPath<Library, [Library.Channel]>) -> some View {
        let l = model.library[keyPath: key]
        if !l.isEmpty { Card(title: title) { ForEach(l) { c in Line(title: c.name, first: c.id == l.first?.id) { IconButton(L("Kaldır", "Remove"), "x") { model.library[keyPath: key].removeAll { $0.id == c.id }; model.dropFeeds() } } } } }
    }
}
private struct Flip: View {
    let title: String
    @Binding var on: Bool
    init(_ title: String, _ on: Binding<Bool>) { self.title = title; _on = on }
    var body: some View { Toggle(title, isOn: $on).toggleStyle(.switch).labelsHidden().tint(.brand) }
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
