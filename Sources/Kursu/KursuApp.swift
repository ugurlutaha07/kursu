import KursuCore
import SwiftUI

@main struct KursuApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var model = AppModel.shared

    var body: some Scene {
        Window("Kürsü", id: "main") {
            RootView().environment(model).environment(model.player)
                .frame(minWidth: 900, minHeight: 600)
                .tint(.brand)
        }
        .defaultSize(width: 1240, height: 820).windowStyle(.hiddenTitleBar)
        .commands { AppCommands(model: model) }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ n: Notification) {
        #if DEBUG
        if Tour.isOn { NSApp.setActivationPolicy(.accessory) }
        #endif
    }
    func applicationDidFinishLaunching(_ n: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        AppModel.shared.applyTheme()
        #if DEBUG
        if Tour.isOn { Tour.start() }
        #endif
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ n: Notification) { AppModel.shared.saveNow() }
}

struct AppCommands: Commands {
    let model: AppModel
    var body: some Commands {
        CommandGroup(replacing: .appInfo) { Button(L("Kürsü Hakkında", "About Kürsü")) { model.show(.about) } }
        CommandGroup(replacing: .appSettings) { Button(L("Ayarlar", "Settings")) { model.show(.settings) }.keyboardShortcut(",") }
        CommandGroup(replacing: .newItem) {
            Button(L("Yeni koleksiyon", "New Collection")) { model.newCollection() }.keyboardShortcut("n")
        }
        CommandGroup(after: .textEditing) {
            Button(L("Ara", "Search")) { model.searching = true }.keyboardShortcut("f")
            Button(L("Konu ara", "Search a Topic")) { model.searching = true }.keyboardShortcut("k")
        }
        CommandGroup(before: .sidebar) {
            Button(L("Geri", "Back")) { model.back() }.keyboardShortcut("[").disabled(model.path.isEmpty)
            Button(L("Yenile", "Reload")) { model.reload() }.keyboardShortcut("r")
            Divider()
        }
        CommandMenu(L("Oynatıcı", "Player")) {
            let p = model.player, off = p.current == nil
            Button(p.paused ? L("Oynat", "Play") : L("Duraklat", "Pause")) { p.toggle() }.disabled(off)
            Button(L("10 saniye geri", "Back 10 Seconds")) { p.skip(-10) }.keyboardShortcut(.leftArrow, modifiers: [.command, .option]).disabled(off)
            Button(L("10 saniye ileri", "Forward 10 Seconds")) { p.skip(10) }.keyboardShortcut(.rightArrow, modifiers: [.command, .option]).disabled(off)
            Button(L("Sonraki video", "Next Video")) { if let n = p.next { model.play(n, in: p.queue) } }.keyboardShortcut(.rightArrow, modifiers: [.command, .shift]).disabled(p.next == nil)
            Button(L("Küçük pencerede izle", "Picture in Picture")) { p.pictureInPicture() }.keyboardShortcut("p", modifiers: [.command, .shift]).disabled(off)
            Divider()
            Button(L("Beğen", "Like")) { if let i = p.current { model.toggleLike(i) } }.keyboardShortcut("l").disabled(off)
            Button(L("Not yaz", "Write a Note")) { model.writeNote() }.keyboardShortcut("n", modifiers: [.command, .shift]).disabled(off)
        }
    }
}
