import SwiftUI

/// Kenar çubuğunun altındaki hesap satırı
struct AccountBar: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        HStack(spacing: 6) {
            if model.signedIn {
                SettingsLink { Label(L("Hesap bağlı", "Signed In"), systemImage: "person.crop.circle.badge.checkmark").frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }
            } else {
                Button { model.webTask = .signIn } label: { Label(L("YouTube'a giriş yap", "Sign In to YouTube"), systemImage: "person.crop.circle").frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }
            }
            Button(L("Hakkında", "About"), systemImage: "info.circle") { model.showingAbout = true }.labelStyle(.iconOnly).foregroundStyle(.secondary).help(L("Kürsü hakkında", "About Kürsü"))
        }.buttonStyle(.plain).padding(.horizontal, 16).padding(.vertical, 11)
    }
}

/// İlk açılışta bir kez görünür.
struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 16) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 68, height: 68).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) { Text(L("Kürsü'ye hoş geldin", "Welcome to Kürsü")).font(.title(30)); Text(L("YouTube'un öğreten yanı, dikkat dağıtan her şey olmadan.", "The side of YouTube that teaches, without the distractions.")).foregroundStyle(.secondary) }
            }
            VStack(spacing: 0) {
                step("person.crop.circle", L("YouTube hesabın", "Your YouTube account"), L("Premium'un varsa giriş yap, videolar reklamsız oynasın.", "If you have Premium, sign in and watch without ads."), model.signedIn ? L("Bağlı", "Signed In") : L("Giriş yap", "Sign In"), model.signedIn) { next { model.webTask = .signIn } }
                Divider().padding(.leading, 56)
                step("star", L("İlgi alanların", "Your interests"), L("Birkaç konu seç, Keşfet onlara göre dolsun.", "Pick a few topics to fill Explore."), L("Seç", "Choose"), false) { next { model.choosingTopics = true } }
            }.background(Color.paper, in: .rect(cornerRadius: Layout.panel, style: .continuous))
            HStack { Text(L("İkisini de sonra yapabilirsin.", "You can do both later.")).foregroundStyle(.secondary); Spacer(); Button(L("Başla", "Get Started")) { model.welcoming = false }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction) }.controlSize(.large)
        }.padding(28).frame(width: 540).background(Color.desk)
    }
    /// Bir pencere kapanmadan öteki açılamaz.
    private func next(_ open: @escaping @MainActor () -> Void) { model.welcoming = false; Task { try? await Task.sleep(for: .milliseconds(450)); open() } }
    private func step(_ icon: String, _ title: String, _ text: String, _ button: String, _ done: Bool, _ action: @escaping () -> Void) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 20, weight: .medium)).foregroundStyle(Color.brand).frame(width: 28)
            VStack(alignment: .leading, spacing: 1) { Text(title).fontWeight(.semibold); Text(text).font(.callout).foregroundStyle(.secondary) }
            Spacer(minLength: 8)
            Button(button, action: action).disabled(done)
        }.padding(14)
    }
}

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showLicense = false
    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 16) {
                        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 76, height: 76).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) { Text("Kürsü").font(.title(34)); Text(L("Sürüm \(version)", "Version \(version)")).foregroundStyle(.secondary); Text(L("Taha Uğurlu tarafından yapıldı", "Made by Taha Uğurlu")).foregroundStyle(.secondary) }
                    }
                    part(L("Neden ücretsiz?", "Why is it free?"), L("Videolar onları hazırlayanlara ait, yayınlayan da YouTube. Kürsü yalnızca aralarından öğretici olanları bulup sade bir ekranda gösterir. Satılacak bir şey yok: ücret, abonelik ya da uygulamanın kendi reklamı yok.", "The videos belong to the people who made them, and YouTube publishes them. Kürsü only finds the ones that teach and shows them on a calm screen. There is nothing to sell: no price, no subscription, no ads of its own."))
                    part(L("Açık kaynak", "Open source"), L("Kodun tamamı açık. MIT lisansı sayesinde herkes inceleyebilir, değiştirebilir ve paylaşabilir. Tek koşul, telif satırının ve lisans metninin korunması.", "All of the code is open. Under the MIT License anyone may read, change and share it, as long as the copyright line and license text are kept."))
                    part(L("Verilerin", "Your data"), L("Arada sunucu yok. Kitaplığın, notların ve ayarların bu Mac'te durur. İstekler doğrudan YouTube'a gider.", "There is no server in between. Your library, notes and settings stay on this Mac. Requests go straight to YouTube."))
                    part(L("Reklamlar", "Ads"), L("YouTube'un video reklamlarına dokunulmaz, çünkü videoları hazırlayanlar bu gelirle üretiyor. Reklamsız izlemenin yolu Premium hesabınla giriş yapmak.", "YouTube's video ads are left alone, because they pay the people who make the videos. To watch without them, sign in with your Premium account."))
                    DisclosureGroup(L("MIT lisansının metni", "Text of the MIT License"), isExpanded: $showLicense) { Text(license).font(.callout).foregroundStyle(.secondary).textSelection(.enabled).padding(.top, 8).frame(maxWidth: .infinity, alignment: .leading) }
                    Text(L("Kürsü bağımsız bir projedir; YouTube veya Google ile bağlantılı değildir. YouTube, Google LLC'nin ticari markasıdır.", "Kürsü is an independent project, not affiliated with YouTube or Google. YouTube is a trademark of Google LLC.")).font(.callout).foregroundStyle(.secondary)
                }.padding(28)
            }
            Divider()
            HStack { Link(L("Kaynak kod", "Source Code"), destination: URL(string: "https://github.com/ugurlutaha07/kursu")!); Link(L("YouTube şartları", "YouTube Terms"), destination: URL(string: "https://www.youtube.com/t/terms")!).padding(.leading, 10); Spacer(); Button(L("Kapat", "Close")) { dismiss() }.keyboardShortcut(.defaultAction).foregroundStyle(.primary) }.tint(.brand).foregroundStyle(Color.brand).padding(.horizontal, 28).padding(.vertical, 16)
        }.frame(width: 540, height: 620).background(Color.desk)
    }
    private func part(_ title: String, _ text: String) -> some View { VStack(alignment: .leading, spacing: 4) { Text(title).font(.headline); Text(text).fixedSize(horizontal: false, vertical: true) } }
    private var license: String { """
MIT License

Copyright (c) 2026 Taha Uğurlu

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
""" }
}
