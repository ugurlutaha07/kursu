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
            switch name { case "izleme": await watch(); case "ayar": for t in ["light", "dark"] { m.library.preferences.theme = t; m.applyTheme(); m.show(.settings); await shot("ayar-" + t); m.show(.about); await shot("hakkinda-" + t); m.show(.explore); await shot("kesfet-" + t) }; case "tema": for t in ["light", "dark", "light", "system"] { m.library.preferences.theme = t; m.applyTheme(); await wait(0.8); let b = window?.standardWindowButton(.closeButton); say(t, b?.frame ?? .zero, b?.superview?.frame ?? .zero); m.path = t == "dark" ? [] : [.topic("code"), .sub("code.python")]; await wait(0.8); let c = window?.standardWindowButton(.closeButton); say("sayfa", c?.frame ?? .zero, c === b, c?.superview?.frame ?? .zero); m.section = t == "dark" ? .notes : .explore; await wait(0.8); let d = window?.standardWindowButton(.closeButton); say("bölüm", d?.frame ?? .zero) }; await shot("tema"); case "konular": await topics(); case "kaydir": await scroll(); case "akici": await smooth(); case "yuk": await load(); case "tek": await single(); case "gercek": await real(); case "tara": await scan(); case "giris": await signIn(); default: await screens() }
            exit(0)
        }
    }
    private static let silence = "{const p=HTMLMediaElement.prototype,o=p.play;p.play=function(){this.muted=true;return o.call(this)};addEventListener('volumechange',e=>{if(!e.target.muted)e.target.muted=true},true);setInterval(()=>document.querySelectorAll('video').forEach(v=>v.muted=true),50)}"
    private static func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
    @discardableResult private static func until(_ s: Double, _ f: () -> Bool) async -> Double { let t = Date.now; while !f(), -t.timeIntervalSinceNow < s { await wait(0.1) }; return f() ? -t.timeIntervalSinceNow : -1 }
    private static func say(_ s: Any...) { print(s.map { "\($0)" }.joined(separator: " ")); fflush(stdout) }
    private static func shot(_ n: String) async {
        await wait(0.9); guard let v = window?.contentView?.superview ?? window?.contentView, let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(v.bounds.width) * 2, pixelsHigh: Int(v.bounds.height) * 2, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        r.size = v.bounds.size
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
        p.webView.configuration.userContentController.addUserScript(WKUserScript(source: silence, injectionTime: .atDocumentStart, forMainFrameOnly: true))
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
    /// Oynatıcının düşürdüğü kareleri ve seçtiği biçimi ölçer. KURSU_DENEY ile seçenekler karşılaştırılır.
    private static func smooth() async {
        let p = m.player, w = p.webView, v = ProcessInfo.processInfo.environment["KURSU_DENEY"] ?? ""
        for x in NSApp.windows { x.alphaValue = 1; x.orderBack(nil) }
        w.setValue(false, forKey: "windowOcclusionDetectionEnabled")
        w.configuration.userContentController.addUserScript(WKUserScript(source: silence, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        if v == "eski" { w.setValue(false, forKey: "drawsBackground") }
        m.play(Item(kind: .video, id: "aircAruvnKk", title: "x", seconds: 1120, coverID: "aircAruvnKk"))
        await until(60) { p.time > 3 && !p.isAd }
        if v == "eski", let l = w.superview?.layer { l.cornerRadius = 12; l.cornerCurve = .continuous; l.masksToBounds = true }
        if v == "eski" || v == "olc" { await wait(4); say("OLC", ProcessInfo.processInfo.processIdentifier, w.value(forKey: "_webProcessIdentifier") as? Int ?? 0, w.value(forKey: "_gpuProcessIdentifier") as? Int ?? 0); await wait(24); return }
        for k in 0..<2 {
            let r = try? await w.callAsyncJavaScript("""
            const p=document.getElementById('movie_player'),v=p.querySelector('video.html5-main-video'),q=()=>v.getVideoPlaybackQuality(),a=q(),t=v.currentTime,n=performance.now();let raf=0,long=0,last=n,f=0,late=0,lf=0;
            const loop=x=>{raf++;const g=x-last;if(g>50)long++;last=x;requestAnimationFrame(loop)};requestAnimationFrame(loop);
            const vf=(x)=>{f++;if(lf&&x-lf>70)late++;lf=x;v.requestVideoFrameCallback(vf)};if(v.requestVideoFrameCallback)v.requestVideoFrameCallback(vf);
            await new Promise(r=>setTimeout(r,8000));const b=q(),s=p.getStatsForNerds?p.getStatsForNerds():{};
            return JSON.stringify({kare:b.totalVideoFrames-a.totalVideoFrames,dusen:b.droppedVideoFrames-a.droppedVideoFrames,ilerleme:(v.currentTime-t).toFixed(2),sure:((performance.now()-n)/1000).toFixed(2),raf,uzun:long,vf:f,gec:late,boy:v.videoWidth+'x'+v.videoHeight,codec:s.codecs,res:s.resolution,gorunur:document.visibilityState,dugum:document.querySelectorAll('*').length,dpr:devicePixelRatio})
            """, contentWorld: .page) ; say("AKICI", v, k, r ?? "-")
        }
        for (n, id) in ["IHZwWFHWa-w", "Ilg3gGewQ5U", "tIeHLnjs5U8", "aircAruvnKk"].enumerated() {
            let t = Date.now; let start = n == 2 ? 120.0 : 0
            p.play(Item(kind: .video, id: id, title: id, seconds: 900, coverID: id), at: start, queue: nil, lang: .tr)
            await until(40) { !p.loading }; let a = -t.timeIntervalSinceNow; await until(60) { !p.isAd && p.time > start + 0.5 && !p.paused }
            say("geçiş", id, String(format: "ilk yanıt %.1f oynuyor %.1f sn", a, -t.timeIntervalSinceNow), "konum", p.time, "adres", w.url?.query() ?? "")
        }
        say("PID", ProcessInfo.processInfo.processIdentifier, w.value(forKey: "_webProcessIdentifier") as? Int ?? 0); await wait(7)
    }
    /// Pencerenin gerçek görüntüsü (cam, gölge, video dahil)
    private static func grab(_ n: String) async {
        await wait(1.2); let w = window?.attachedSheet ?? window
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); p.arguments = ["-x", "-o", "-l\(w?.windowNumber ?? 0)", folder.appendingPathComponent(n + ".png").path]; try? p.run(); await until(5) { !p.isRunning }
    }
    private static func real() async {
        for x in NSApp.windows { x.alphaValue = 1; x.orderBack(nil) }
        let dark = ProcessInfo.processInfo.environment["KURSU_TEMA"] == "dark"; m.library.preferences.theme = dark ? "dark" : "light"; m.applyTheme()
        await wait(5); await grab("01"); m.path = [.topic("home")]; await wait(6); await grab("02"); m.path = [.sub("trade.welding")]; await wait(6); await grab("03")
        m.path = []; m.choosingTopics = true; await grab("04"); m.choosingTopics = false; await wait(0.8); m.show(.about); await grab("05"); m.show(.explore); await wait(0.8); m.welcoming = true; await grab("06"); m.welcoming = false; await wait(0.8)
        m.webTask = .signIn; await wait(6); await grab("07"); m.webTask = nil; await wait(0.8)
        m.player.webView.configuration.userContentController.addUserScript(WKUserScript(source: silence, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let l = Item(kind: .list, id: "PLZHQObOWTQDMsr9K-rj53DwVRMYO3t5Yr", title: "Essence of calculus", channel: "3Blue1Brown"), f = m.feed(.playlist(l.id)); m.path = [.list(l)]; await ready(f); await grab("08")
        if let i = f.passed.first { m.play(i, in: .init(title: l.title, items: f.passed)); await until(40) { m.player.time > 6 && !m.player.isAd }; await grab("09"); m.back(); await grab("10") }
    }
    /// Konu sorgularının her birini tek istekle yoklar: süzgeçte kesin elenmeyen kaç sonuç var?
    private static func scan() async {
        let en = ProcessInfo.processInfo.environment["KURSU_LANG"] == "en"; let lang: Language = en ? .en : .tr
        let subs = Topic.tree.flatMap { $0.subs(lang) }.dropFirst(0)
        let new = subs.filter { s in ["computer", "family", "trade"].contains(String(s.id.split(separator: ".")[0])) || ProcessInfo.processInfo.environment["KURSU_YENI"]?.contains("," + s.id + ",") == true }
        for s in new {
            guard let r = try? await m.client.search(s.query(lang), scope: .videos, lang: lang) else { say("HATA", s.id); continue }
            let ok = r.items.filter { m.filter.judge($0, category: .unasked)?.passes != false }, sure = r.items.filter { m.filter.judge($0, category: .unasked)?.passes == true }
            say(s.id, "\(sure.count)+\(ok.count - sure.count)/\(r.items.count)", ok.prefix(2).map { String($0.title.prefix(46)) }.joined(separator: " ~ "))
        }
    }
    /// Büyük pencerede yüksek kaliteli video oynarken arkada arama süzülür: indirilen veri, beklemeler, düşen kareler.
    private static func load() async {
        for x in NSApp.windows { x.alphaValue = 1; x.orderBack(nil) }
        window?.setContentSize(.init(width: 1900, height: 1100)); m.showSide = false
        let p = m.player, w = p.webView; w.setValue(false, forKey: "windowOcclusionDetectionEnabled")
        w.configuration.userContentController.addUserScript(WKUserScript(source: silence, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let quiet = ProcessInfo.processInfo.environment["KURSU_DENEY"] == "sakin"
        let env = ProcessInfo.processInfo.environment["KURSU_DENEY"] ?? ""; _ = quiet
        if env == "seffaf" { w.setValue(false, forKey: "drawsBackground") }
        m.play(Item(kind: .video, id: ProcessInfo.processInfo.environment["KURSU_VIDEO"] ?? "LXb3EKWsInQ", title: "x", seconds: 314, coverID: "LXb3EKWsInQ"))
        for k in 0..<12 {
            await wait(1); let r = try? await w.evaluateJavaScript("(()=>{const p=document.getElementById('movie_player'),v=p&&p.querySelector('video.html5-main-video');if(!v)return document.readyState+' video yok '+document.title.slice(0,40);return [document.readyState,'durum',p.getPlayerState&&p.getPlayerState(),'hazir',v.readyState,'ag',v.networkState,'t',v.currentTime.toFixed(1),'tampon',v.buffered.length?v.buffered.end(v.buffered.length-1).toFixed(0):0,'duraklat',v.paused,'reklam',p.classList.contains('ad-showing'),v.videoHeight].join(' ')})()")
            say(env, k + 1, r ?? "yanıt yok", "| uygulama t", p.time, "reklam", p.isAd, p.error ?? ""); if env == "iz" ? false : p.time > 0.3 && !p.isAd { break }
        }
        if env == "iz" {
            let r = try? await w.evaluateJavaScript("(()=>{const p=document.getElementById('movie_player'),r=p.getPlayerResponse&&p.getPlayerResponse(),s=r&&r.playabilityStatus||{},f=window.ytInitialPlayerResponse||{};return JSON.stringify({durum:s.status,neden:s.reason,ilk:(f.playabilityStatus||{}).status,ilkNeden:(f.playabilityStatus||{}).reason,akis:!!(r&&r.streamingData),reklamYuvasi:(r&&r.adSlots||[]).length,hata:(p.querySelector('.ytp-error')||{}).innerText,sinif:p.className,overlay:[...document.querySelectorAll('ytd-enforcement-message-view-model,yt-playability-error-supported-renderers,tp-yt-paper-dialog,ytd-consent-bump-v2-lightbox')].map(e=>e.tagName+':'+e.innerText.slice(0,120))})})()")
            say("YANIT", r ?? "-"); if let i = try? await w.takeSnapshot(configuration: nil), let t = i.tiffRepresentation { try? NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("o.png")) }
            return
        }
        if env == "cizgisiz" { _ = try? await w.evaluateJavaScript("document.querySelectorAll('style').forEach(s=>{if(s.textContent.includes('page-manager{margin:0'))s.remove()})") }
        if env == "kucuk" { window?.setContentSize(.init(width: 1000, height: 640)) }
        let r = try? await w.callAsyncJavaScript("""
        const p=document.getElementById('movie_player'),v=p.querySelector('video.html5-main-video');if(q)p.setPlaybackQualityRange(q,q);await new Promise(r=>setTimeout(r,4000));
        const T=[];let on=true;const cb=(n,m)=>{T.push([n,m.mediaTime,m.presentedFrames]);if(on)v.requestVideoFrameCallback(cb)};v.requestVideoFrameCallback(cb);let raf=0;const rl=()=>{raf++;if(on)requestAnimationFrame(rl)};requestAnimationFrame(rl);
        const a=v.getVideoPlaybackQuality();await new Promise(r=>setTimeout(r,8000));on=false;const b=v.getVideoPlaybackQuality(),g=T.slice(1).map((x,i)=>x[0]-T[i][0]).sort((x,y)=>x-y),mt=T.slice(1).map((x,i)=>Math.round((x[1]-T[i][1])*1000));
        return ['fps',((b.totalVideoFrames-a.totalVideoFrames)/8).toFixed(1),'vfc',T.length/8,'raf',raf/8,'orta',g[g.length>>1].toFixed(1),'%95',g[Math.floor(g.length*.95)].toFixed(1),'max',g[g.length-1].toFixed(1),'atlanan',mt.filter(x=>x>25).length,p.getStatsForNerds().resolution,'boy',v.clientWidth+'x'+v.clientHeight].join(' ')
        """, arguments: ["q": env == "dusuk" ? "hd720" : "hd1080"], contentWorld: .page)
        say("KARE", env, r ?? "-")
    }
    /// En az istekle uçtan uca deneme: bir video, oynuyorsa bir arama.
    private static func single() async {
        for x in NSApp.windows { x.alphaValue = 1; x.orderBack(nil) }
        let p = m.player, w = p.webView; w.setValue(false, forKey: "windowOcclusionDetectionEnabled")
        w.configuration.userContentController.addUserScript(WKUserScript(source: silence, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        m.play(Item(kind: .video, id: "aircAruvnKk", title: "But what is a neural network?", channel: "3Blue1Brown", seconds: 1120, coverID: "aircAruvnKk"))
        let t = await until(30) { p.refused || p.time > 2 && !p.isAd }; await grab("30")
        say("oynuyor", !p.refused && t > 0, "red", p.refused, p.error ?? "", "reklam", p.isAd, "süre", t)
        guard !p.refused, ProcessInfo.processInfo.environment["KURSU_DENEY"] == "arama" else { return }
        for q in ["kara delik", "ekmek yapımı"] { let f = m.feed(.search(q)); f.load(); let s = await ready(f); let n = (try? JSONDecoder().decode([Date].self, from: Data(contentsOf: m.cacheFolder.appendingPathComponent("istekler.json"))).count) ?? 0; say(q, f.passed.count, "/", f.rows.count, "süre", s, "toplam sayfa isteği", n) }
        let f = m.feed(.popular("trade.welding")); f.load(); await ready(f); say("kaynak", f.passed.count, "/", f.rows.count, f.passed.prefix(3).map(\.title))
        let b = p.time; await wait(3); say("oynamaya devam", b, p.time)
        m.play(Item(kind: .video, id: "zzzzzzzzzzz", title: "Olmayan video", channel: "Deneme", seconds: 100, coverID: "zzzzzzzzzzz")); say("uyarı", await until(15) { p.refused }); await grab("31")
        p.close(); m.path = []; m.library.preferences.theme = "light"; m.applyTheme(); await wait(4); await grab("32")
        m.path = [.sub("trade.welding")]; await wait(3); await grab("33"); m.path = []; m.show(.about); await grab("34")
    }
    private static func signIn() async {
        for x in NSApp.windows { x.alphaValue = 1; x.orderBack(nil) }
        m.webTask = .signIn; await wait(3)
        func webs(_ v: NSView) -> [WKWebView] { (v as? WKWebView).map { [$0] } ?? v.subviews.flatMap(webs) }
        guard let v = window?.attachedSheet?.contentView, let w = webs(v).first else { return say("web görünümü yok") }
        w.setValue(false, forKey: "windowOcclusionDetectionEnabled"); await wait(4)
        say("adres", w.url?.host() ?? "-", w.url?.path() ?? "-", "yükleniyor", w.isLoading, "boy", w.frame.size)
        say(((try? await w.evaluateJavaScript("document.body.innerText.slice(0,160)")) as? String ?? "-").replacingOccurrences(of: "\n", with: " | ")); await grab("07")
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
