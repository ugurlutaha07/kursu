#if DEBUG
import KursuCore
import SwiftUI
import WebKit

/// Yalnızca geliştirme sürümünde: görünmez pencerede ekranları gezer, görüntülerini kaydeder, akışları dener.
/// KURSU_DATA=<boş klasör> KURSU_TOUR=<ekranlar|izleme|konular> .build/debug/Kursu
@MainActor enum Tour {
    static let name = ProcessInfo.processInfo.environment["KURSU_TOUR"], isOn = name != nil && ProcessInfo.processInfo.environment["KURSU_DATA"] != nil
    private static var window: NSWindow? { NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("main") == true } ?? NSApp.windows.first }
    private static let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["KURSU_DATA"] ?? "/")
    private static let m = AppModel.shared

    static func start() {
        for w in NSApp.windows { w.alphaValue = 0; w.ignoresMouseEvents = true }
        Task {
            window?.setContentSize(.init(width: 1240, height: 820)); await wait(1)
            m.library.preferences.language = .tr
            switch name { case "izleme": await watch(); case "konular": await topics(); case "kaydir": await scroll(); default: await screens() }
            exit(0)
        }
    }
    private static func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
    @discardableResult private static func until(_ s: Double, _ f: () -> Bool) async -> Double { let t = Date.now; while !f(), -t.timeIntervalSinceNow < s { await wait(0.1) }; return f() ? -t.timeIntervalSinceNow : -1 }
    private static func say(_ s: Any...) { print(s.map { "\($0)" }.joined(separator: " ")); fflush(stdout) }
    private static func shot(_ n: String) async {
        await wait(0.9); guard let v = window?.contentView?.superview ?? window?.contentView, let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
        v.cacheDisplay(in: v.bounds, to: r); try? r.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(n + ".png"))
    }
    @discardableResult private static func ready(_ f: Feed) async -> Double { await until(25) { f.phase == .ready && f.checking == 0 || { if case .failed = f.phase { true } else { false } }() } }

    private static func screens() async {
        m.library.preferences.theme = "light"; m.applyTheme()
        await wait(5); await shot("01-kesfet")
        m.path = [.topic("code")]; say("dal", await ready(m.feed(.topicPopular("code"))), m.feed(.topicPopular("code")).passed.count); await ready(m.feed(.topicLists("code"))); await wait(1); await shot("02-dal")
        m.path = [.sub("code.python")]; let f = m.feed(.popular("code.python")); say("konu", await ready(f), f.passed.prefix(6).map { "\($0.title.prefix(40)) \($0.views)" }); await shot("03-konu")
        m.path = [.search("kara delik")]; let s = m.feed(.search("kara delik")); say("arama", await ready(s), s.passed.count, s.rows.count); await wait(1); await shot("04-arama")
        await ready(m.feed(.lists("code.python"))); m.feed(.lists("code.python")).load(); await ready(m.feed(.lists("code.python")))
        if let l = m.feed(.lists("code.python")).passed.first(where: { $0.count > 10 }) {
            m.path = [.list(l)]; let p = m.feed(.playlist(l.id)); say("liste", await ready(p), p.passed.count, p.hasMore)
            for (k, i) in p.passed.prefix(3).enumerated() { m.library.record(i, time: k == 2 ? 200 : 600, duration: 600) }
            await shot("05-liste"); m.toggleLater(l); m.toggleLike(l); m.newCollection(with: Array(p.passed.prefix(6)), name: "Python kampı")
            if let c = p.passed.first?.channelRef { m.path = [.channel(c)]; let ch = m.feed(.channel(c)); say("kanal", await ready(ch), ch.passed.count, ch.rows.count); m.toggleFollow(c); await shot("06-kanal") }
        }
        for i in f.passed.prefix(5) { m.toggleLike(i); m.library.addNote("Örnek not", at: 75, to: i); m.library.startReview(i, now: .now - 2 * 86400) }
        for i in s.passed.prefix(4) { m.library.record(i, time: 240, duration: 900) }
        m.library.addWatched(5400); m.library.topics = ["language.english", "home.cooking"]; m.toast = nil
        for (n, x) in [("07-begeni", Section.liked), ("08-koleksiyon", .collection(m.library.collections[0].id)), ("09-tekrar", .reviews), ("10-notlar", .notes), ("11-kanallar", .channels)] { m.section = x; await wait(x == .channels ? 6 : 1.2); await shot(n) }
        m.library.preferences.theme = "dark"; m.applyTheme(); m.section = .explore; await wait(5); await shot("12-kesfet-koyu")
        m.path = [.topic("home")]; await wait(5); await shot("13-dal-koyu"); m.choosingTopics = true; await wait(1)
        if let sh = window?.attachedSheet, let v = sh.contentView, let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) { v.cacheDisplay(in: v.bounds, to: r); try? r.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("14-ilgi.png")) }
        m.saveNow()
    }
    private static func watch() async {
        let p = m.player, l = Item(kind: .list, id: "PLZHQObOWTQDMsr9K-rj53DwVRMYO3t5Yr", title: "Essence of calculus", channel: "3Blue1Brown"), f = m.feed(.playlist(l.id)); f.load(); await ready(f)
        p.webView.configuration.userContentController.addUserScript(WKUserScript(source: "setInterval(()=>document.querySelectorAll('video').forEach(v=>v.muted=true),50)", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        guard let i = f.passed.first else { return say("liste yok") }
        m.play(i, in: .init(title: l.title, items: f.passed)); say("oynatıcı", await until(20) { !p.loading }, "reklam", p.isAd)
        say("ders başladı", await until(75) { p.time > 2 && !p.isAd })
        m.library.addNote("Alan, sonsuz sayıda ince halkanın toplamı", at: 95, to: i)
        p.setRate(1.5); p.seek(200); await wait(3.5); say("hız+konum", p.time, p.rate)
        p.toggle(); await wait(1.6); say("durdu", p.paused); m.showSide = true; await shot("20-izleme")
        if let img = try? await p.webView.takeSnapshot(configuration: nil), let t = img.tiffRepresentation { try? NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("21-oynatici.png")) }
        p.toggle(); let before = p.time; m.back(); await wait(3); say("küçük oynatıcıda sürüyor", before, "→", p.time, "boy", p.webView.frame.size); await shot("22-kucuk")
        m.showPlayer(); await wait(2); say("geri dönünce", p.time, "boy", p.webView.frame.size)
        p.seek(p.duration - 5); say("bitti", await until(15) { p.ended }); await shot("23-bitis"); say("kayıt", m.library.progress[i.id]!.done, "sıradaki", p.next?.title ?? "-", "izlenen", m.library.watched)
        if let n = p.next { m.play(n, in: p.queue); say("sonraki", await until(75) { p.time > 1 && !p.isAd && !p.ended }) }
        let pid = p.webView.value(forKey: "_webProcessIdentifier") as? Int ?? 0; say("PID", ProcessInfo.processInfo.processIdentifier, pid); await wait(14)
    }
    /// Listeyi saniyede 120 adımla kaydırıp ana iş parçacığının en uzun duraklamalarını ölçer.
    private static func scroll() async {
        func views(_ v: NSView) -> [NSScrollView] { (v as? NSScrollView).map { [$0] } ?? v.subviews.flatMap(views) }
        for (n, r, f) in [("keşfet", nil, nil), ("python", Route.sub("code.python"), Feed.Source.popular("code.python")), ("arama", .search("fizik"), .search("fizik"))] as [(String, Route?, Feed.Source?)] {
            m.path = r.map { [$0] } ?? []; if let f { let feed = m.feed(f); await ready(feed); feed.more(); await until(15) { !feed.busy } } else { await wait(6) }
            await wait(1); guard let s = views(window!.contentView!).filter({ $0.hasVerticalScroller }).max(by: { $0.frame.width < $1.frame.width }) else { say("kaydırma yok"); continue }
            for pass in 1...2 {
                var gaps: [Double] = [], last = CACurrentMediaTime(), y = 0.0
                while y < (s.documentView?.frame.height ?? 0) - s.frame.height, gaps.count < 700 {
                    y += 22; s.contentView.scroll(to: .init(x: 0, y: y)); s.reflectScrolledClipView(s.contentView); window?.displayIfNeeded()
                    let work = CACurrentMediaTime() - last; try? await Task.sleep(for: .milliseconds(max(1, 8 - work * 1000))); let now = CACurrentMediaTime(); gaps.append((now - last) * 1000); last = now
                }
                gaps.sort(); if gaps.isEmpty { continue }
                say(n, "geçiş", pass, "kare", gaps.count, "orta", Int(gaps[gaps.count / 2]), "ms %99", Int(gaps[gaps.count * 99 / 100]), "ms en uzun", Int(gaps.last!), "ms")
            }
        }
        say("PID", ProcessInfo.processInfo.processIdentifier); await wait(6)
    }
    private static func topics() async {
        if ProcessInfo.processInfo.environment["KURSU_LANG"] == "en" {
            m.library.preferences.language = .en
            for id in ["home.cooking", "home.repair", "health.yoga", "culture.nature", "hobby.chess", "culture.film", "health.firstaid", "home.wood"] { let f = m.feed(.popular(id)); f.load(); await ready(f); say(id, "\(f.passed.count)/\(f.rows.count)", f.passed.prefix(3).map { String($0.title.prefix(44)) }.joined(separator: " ~ ")) }
            return
        }
        let ids = Topic.tree.filter { ["home", "health", "culture"].contains($0.id) }.flatMap { $0.subs(.tr) }.map(\.id) + ["music.piano", "history.psychology", "ai.deep", "hobby.driving", "hobby.productivity"]
        for id in ids { let f = m.feed(.popular(id)); f.load(); await ready(f); say(id, "\(f.passed.count)/\(f.rows.count)", f.phase == .ready ? "" : "\(f.phase)", f.passed.prefix(3).map { String($0.title.prefix(44)) }.joined(separator: " ~ ")) }
    }
}
#endif
