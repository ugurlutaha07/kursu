import KursuCore
import SwiftUI
import WebKit

/// YouTube'un kendi izleme sayfası. Yalnızca oynatıcının çevresi gizlenir; video reklamlarına ve oynatıcı denetimlerine dokunulmaz.
@MainActor @Observable final class PlayerController: NSObject {
    struct Queue: Hashable { let title: String, items: [Item] }
    static let userAgent = WKWebView().value(forKey: "userAgent") as? String ?? "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko)"

    private(set) var current: Item?
    private(set) var queue: Queue?
    private(set) var time = 0.0
    private(set) var duration = 0.0
    private(set) var paused = true
    private(set) var isAd = false
    private(set) var ended = false
    private(set) var loading = false
    private(set) var error: String?
    /// YouTube oynatmayı reddetti (oturum sınırı, giriş isteği, kaldırılmış video)
    private(set) var refused = false
    @ObservationIgnored var onRefused: () -> Void = {}
    @ObservationIgnored private var moves = 0
    var rate = 1.0
    @ObservationIgnored var onProgress: (Item, Double, Double, Bool) -> Void = { _, _, _, _ in }
    @ObservationIgnored var onWatched: (Double) -> Void = { _ in }
    @ObservationIgnored private var started = false
    @ObservationIgnored private var ready = false
    @ObservationIgnored private var attempt = 0
    @ObservationIgnored private var pendingSeek: Double?
    @ObservationIgnored private var lastSave = Date.distantPast
    @ObservationIgnored private var watched = 0.0

    @ObservationIgnored private(set) lazy var webView: WKWebView = {
        let c = WKWebViewConfiguration()
        c.mediaTypesRequiringUserActionForPlayback = []
        c.preferences.isElementFullscreenEnabled = true
        c.preferences.inactiveSchedulingPolicy = .none         // not alırken pencere arkada kalınca ders durmasın
        c.userContentController.addUserScript(WKUserScript(source: Self.style, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        c.userContentController.addUserScript(WKUserScript(source: Self.reporter, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        c.userContentController.add(Relay(self), name: "kursu")
        let w = WKWebView(frame: .zero, configuration: c)
        w.navigationDelegate = self; w.uiDelegate = self; w.underPageBackgroundColor = .black
        return w
    }()

    var next: Item? { guard let current, let q = queue?.items, let k = q.firstIndex(where: { $0.id == current.id }), k + 1 < q.count else { return nil }; return q[k + 1] }

    func play(_ item: Item, at start: Double, queue: Queue?, lang: Language) {
        save()
        if let queue { self.queue = queue } else if self.queue?.items.contains(where: { $0.id == item.id }) != true { self.queue = nil }
        if current?.id == item.id, started, !ended { seek(start); if paused { toggle() }; return }
        current = item; time = start; duration = Double(item.seconds); paused = false; isAd = false; ended = false; error = nil; refused = false; loading = true; started = false; pendingSeek = nil
        attempt += 1
        if ready, moves < 12, webView.url?.path() == "/watch" { moves += 1; move(to: item, at: start, lang: lang) } else { load(item, at: start, lang: lang) }
    }
    private func load(_ item: Item, at start: Double, lang: Language) {
        ready = false; moves = 0                                // arada bir tam yükleme, sayfanın belleğini boşaltır
        var u = URLComponents(string: "https://www.youtube.com/watch")!
        u.queryItems = [.init(name: "v", value: item.id), .init(name: "hl", value: lang.rawValue)] + (start > 5 ? [.init(name: "t", value: "\(Int(start))s")] : [])
        webView.load(URLRequest(url: u.url!))
    }
    /// Açık sayfada YouTube'un kendi gezinmesiyle geçilir; sayfa baştan yüklenmez. Yanıt gelmezse olağan yükleme yapılır.
    private func move(to item: Item, at start: Double, lang: Language) {
        let mine = attempt
        Task {
            let js = """
            const a=document.querySelector('ytd-app');if(!a)return false;const v=document.querySelector('#movie_player video.html5-main-video');if(v)v.pause();
            a.dispatchEvent(new CustomEvent('yt-navigate',{bubbles:true,composed:true,detail:{endpoint:{commandMetadata:{webCommandMetadata:{url:'/watch?v='+id,webPageType:'WEB_PAGE_TYPE_WATCH',rootVe:3832}},watchEndpoint:start>5?{videoId:id,startTimeSeconds:start}:{videoId:id}}}}));return true
            """
            let sent = try? await webView.callAsyncJavaScript(js, arguments: ["id": item.id, "start": Int(start)], contentWorld: .page) as? Bool
            if sent == true { for _ in 0..<40 { try? await Task.sleep(for: .milliseconds(100)); if attempt != mine || !loading { return } } }
            if attempt == mine { load(item, at: start, lang: lang) }
        }
    }
    /// Hesap değişince sayfa yeni oturumla baştan açılır.
    func accountChanged(lang: Language) { ready = false; guard let i = current, !ended else { return }; let t = time, q = queue; current = nil; play(i, at: t, queue: q, lang: lang) }
    func pictureInPicture() { run("v.webkitSetPresentationMode&&v.webkitSetPresentationMode(v.webkitPresentationMode==='picture-in-picture'?'inline':'picture-in-picture')") }
    func close() { save(); attempt += 1; ready = false; current = nil; queue = nil; started = false; loading = false; webView.load(URLRequest(url: URL(string: "about:blank")!)) }
    func toggle() { run("v.paused?v.play():v.pause()") }
    func skip(_ s: Double) { run("p.seekTo(Math.max(0,v.currentTime+(\(s))),true)") }
    func seek(_ t: Double) { if started { run("p.seekTo(\(t),true)"); time = t } else { pendingSeek = t } }
    func setRate(_ r: Double) { rate = r; if started { run("p.setPlaybackRate(\(r))") } }
    /// Reklam oynarken hiçbir komut gönderilmez.
    private func run(_ js: String) {
        webView.evaluateJavaScript("(()=>{const p=document.getElementById('movie_player'),v=p&&p.querySelector('video.html5-main-video');if(p&&v&&!p.classList.contains('ad-showing')){\(js)}})()")
    }
    func save() {
        if watched > 0 { onWatched(watched); watched = 0 }
        if let current, started, duration > 0, time > 0 { lastSave = .now; onProgress(current, time, duration, ended) }
    }

    fileprivate func receive(_ m: [String: Any]) {
        guard let current else { return }
        let id = m["id"] as? String ?? "", num = { (k: String) in (m[k] as? NSNumber)?.doubleValue ?? 0 }, flag = { (k: String) in (m[k] as? NSNumber)?.boolValue ?? false }
        if let status = m["blocked"] as? String {
            guard loading || started else { return }
            error = m["reason"] as? String ?? ""; loading = false; paused = true; ready = false; started = false; isAd = false
            if !refused { refused = true; if status == "UNPLAYABLE" || status == "LOGIN_REQUIRED" { onRefused() } }
            return
        }
        let ad = flag("ad")
        if !id.isEmpty, id != current.id, !ad {                // sayfa kendiliğinden başka videoya geçerse izin verilmez
            if started, !ended { finish(); ready = false; webView.load(URLRequest(url: URL(string: "about:blank")!)) }
            return
        }
        set(\.isAd, ad); set(\.loading, false); ready = true
        let e = m["error"] as? String ?? ""; set(\.error, e.isEmpty ? nil : e)
        if ad { return }
        let d = num("d"), t = num("t"); guard d > 0 else { return }
        if !started {                                          // reklam bitti, ders başladı: bekleyen hız ve konum uygulanır
            started = true
            webView.evaluateJavaScript("window.dispatchEvent(new Event('resize'))")   // altyazı yeni boya göre yerleşsin
            if rate != num("rate") { run("p.setPlaybackRate(\(rate))") }
            if let s = pendingSeek { pendingSeek = nil; seek(s); return }
        } else { let r = num("rate"); if r > 0 { set(\.rate, r) } }
        set(\.duration, d); set(\.paused, flag("paused"))
        if ended { if t < d - 5 && !paused { ended = false } else { return } }
        set(\.time, t)
        if !paused, flag("tick") { watched += 1 }
        if flag("ended") { finish() } else if lastSave.timeIntervalSinceNow < -15, !paused { save() }
    }
    private func finish() { ended = true; paused = true; time = duration; save() }
    private func set<V: Equatable>(_ k: ReferenceWritableKeyPath<PlayerController, V>, _ v: V) { if self[keyPath: k] != v { self[keyPath: k] = v } }

    private static let css = """
    html,body{overflow:hidden!important;background:#000!important}
    #masthead-container,#guide,tp-yt-app-drawer,ytd-mini-guide-renderer,#secondary,#below,#comments,#chat-container,#cinematics,#cinematics-container,#movie_player .iv-branding,#movie_player .branding-img-container{display:none!important}
    #page-manager{margin:0!important}
    #movie_player{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;z-index:2147483000!important;background:#000!important;border-radius:0!important}
    #movie_player .html5-video-container{width:100%!important;height:100%!important}
    #movie_player video.html5-main-video{width:100%!important;height:100%!important;left:0!important;top:0!important;object-fit:contain!important}
    #movie_player .ytp-ce-element,#movie_player .ytp-endscreen-content,#movie_player .ytp-pause-overlay,#movie_player .ytp-fullscreen-grid,#movie_player [class*="videowall"],#movie_player .ytp-suggested-action{display:none!important}
    #movie_player:not(.ad-showing) .ytp-chrome-top{display:none!important}
    #movie_player .ytp-chrome-bottom{width:calc(100% - 24px)!important;left:12px!important}
    """
    private static let style = "if(location.hostname==='www.youtube.com'&&location.pathname==='/watch'){const s=document.createElement('style');s.textContent=`\(css)`;document.documentElement.appendChild(s)}"
    /// Otomatik oynatma kapalı tutulur: sıradaki derse kullanıcı karar verir.
    private static let reporter = """
    if(location.hostname==='www.youtube.com'&&location.pathname==='/watch'){const send=tick=>{const p=document.getElementById('movie_player'),v=p&&p.querySelector('video.html5-main-video');if(!p)return;
    const r=p.getPlayerResponse&&p.getPlayerResponse(),s=r&&r.playabilityStatus;
    if(s&&s.status&&s.status!=='OK'){const e=document.querySelector('yt-playability-error-supported-renderers'),x=e&&e.innerText.trim();webkit.messageHandlers.kursu.postMessage({blocked:s.status,reason:(x||s.reason||'').slice(0,240)});return}
    if(!v)return;
    if(!v.kursu){v.kursu=1;for(const e of ['play','pause','seeked','ended','ratechange'])v.addEventListener(e,()=>send(false))}
    const a=p.querySelector('.ytp-autonav-toggle-button[aria-checked="true"]');if(a)a.click();const er=p.querySelector('.ytp-error');
    webkit.messageHandlers.kursu.postMessage({tick,id:(p.getVideoData&&p.getVideoData().video_id)||'',ad:p.classList.contains('ad-showing'),t:v.currentTime||0,d:v.duration||0,paused:v.paused,ended:v.ended||(p.getPlayerState&&p.getPlayerState()===0),rate:v.playbackRate,error:er&&er.offsetParent?er.innerText.slice(0,160):''})};setInterval(()=>send(true),1000)}
    """
}

private final class Relay: NSObject, WKScriptMessageHandler {
    weak var owner: PlayerController?
    init(_ o: PlayerController) { owner = o }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        guard m.frameInfo.securityOrigin.host == "www.youtube.com", let b = m.body as? [String: Any] else { return }
        owner?.receive(b)
    }
}

extension PlayerController: WKNavigationDelegate, WKUIDelegate {
    static func isYouTube(_ u: URL) -> Bool {
        guard u.scheme == "https", let h = u.host() else { return u.absoluteString == "about:blank" }
        return ["youtube.com", "youtube-nocookie.com", "google.com"].contains { h == $0 || h.hasSuffix("." + $0) } || h.range(of: #"(^|\.)google\.(com?\.)?[a-z]{2}$"#, options: .regularExpression) != nil
    }
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let u = a.request.url, a.targetFrame?.isMainFrame != false, !Self.isYouTube(u) else { return .allow }
        if u.scheme == "https", a.navigationType == .linkActivated { NSWorkspace.shared.open(u) }
        return .cancel
    }
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let u = a.request.url, u.scheme == "https" { NSWorkspace.shared.open(u) }
        return nil
    }
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: any Error) {
        if (e as NSError).code != NSURLErrorCancelled, (e as NSError).domain == NSURLErrorDomain { loading = false; error = L("Video yüklenemedi. İnternet bağlantını kontrol et.", "The video could not be loaded. Check your internet connection.") }
    }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { ready = false; if let current { started = false; let t = time, q = queue; self.current = nil; play(current, at: t, queue: q, lang: AppModel.shared.lang) } }
}

/// Köşe maskesi yoktur: maske, videonun her karesini fazladan işletir.
/// Tek web görünümünü izleme ekranı ile küçük oynatıcı arasında taşır; video kesilmez.
struct PlayerHost: NSViewRepresentable {
    let controller: PlayerController
    final class Box: NSView {
        weak var web: WKWebView?
        override func viewDidMoveToWindow() { if window != nil { claim() } }
        func claim() { guard let web, web.superview !== self else { return }; web.removeFromSuperview(); web.frame = bounds; web.autoresizingMask = [.width, .height]; addSubview(web) }
    }
    func makeNSView(context: Context) -> Box {
        let b = Box(); b.web = controller.webView; b.wantsLayer = true; b.layer?.backgroundColor = .black;
        return b
    }
    func updateNSView(_ b: Box, context: Context) {}
}
