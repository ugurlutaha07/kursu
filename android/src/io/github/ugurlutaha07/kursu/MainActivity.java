package io.github.ugurlutaha07.kursu;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Intent;
import android.content.pm.ActivityInfo;
import android.content.res.Configuration;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.util.AtomicFile;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;
import android.webkit.CookieManager;
import android.webkit.JavascriptInterface;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebStorage;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;
import android.widget.TextView;
import android.window.OnBackInvokedDispatcher;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.regex.Pattern;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * Kürsü'nün Android kabuğu. Arayüz assets/app klasöründeki ortak web dosyalarıdır; üstünde YouTube'un kendi izleme
 * sayfasını gösteren ikinci bir WebView durur. İstekler bu telefondan doğrudan YouTube'a gider, arada sunucu yoktur.
 */
public class MainActivity extends Activity {
    static final String LOCAL = "kursu.local", HOME = "https://www.youtube.com";
    private static final int EXPORT = 1, IMPORT = 2;
    /**
     * YouTube masaüstü sayfa düzenini göndersin diye; tarayıcılardaki "masaüstü sitesi" seçeneği gibi. Mobil sayfa boyut
     * değişince videoyu durduruyor. Google'ın giriş sayfası her zaman WebView'ın kendi kimliğiyle açılır.
     */
    private static final String DESKTOP = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36";
    static final Pattern PATH = Pattern.compile("^/(results|playlist|channel|watch|youtubei)\\b.*", Pattern.DOTALL), VIDEO = Pattern.compile("^[\\w-]{11}$");
    static final Pattern ALLOWED = Pattern.compile("^([\\w-]+\\.)*(youtube\\.com|youtube-nocookie\\.com|google\\.com|google\\.[a-z]{2,3}|google\\.com?\\.[a-z]{2})$");

    private final ExecutorService pool = Executors.newFixedThreadPool(6);
    private FrameLayout root;
    private WebView ui, player;
    private View full;
    private WebChromeClient.CustomViewCallback fullDone;
    private AtomicFile file;
    private String pageScript = "", mode = "", video = "", pendingText, exportBody;
    private double rate = 1;
    private int pendingId, sat, sab;
    private boolean uiReady;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        file = new AtomicFile(new File(getFilesDir(), "kitaplik.json"));
        try (InputStream in = getAssets().open("app/player-page.js")) { pageScript = new String(readAll(in, null), StandardCharsets.UTF_8); } catch (IOException ignored) { }
        root = new FrameLayout(this);
        setContentView(root);
        if (Build.VERSION.SDK_INT >= 30) getWindow().setDecorFitsSystemWindows(false);
        else root.setSystemUiVisibility(View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        if (Build.VERSION.SDK_INT < 35) { getWindow().setStatusBarColor(Color.TRANSPARENT); getWindow().setNavigationBarColor(Color.TRANSPARENT); }
        root.setOnApplyWindowInsetsListener((v, i) -> { insets(i); return i; });
        if (Build.VERSION.SDK_INT >= 33) getOnBackInvokedDispatcher().registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT, this::back);
        try { makeUi(); } catch (RuntimeException e) { tooOld(); return; }        // telefonda WebView yoksa ya da devre dışıysa
        bars("system");
        take(getIntent());
    }
    @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); setIntent(i); take(i); }

    // MARK: Arayüz
    @SuppressLint({"SetJavaScriptEnabled", "AddJavascriptInterface"}) private void makeUi() {
        ui = new WebView(this);
        ui.setBackgroundColor(getColor(R.color.bg));
        WebSettings s = ui.getSettings();
        s.setJavaScriptEnabled(true); s.setDomStorageEnabled(true); s.setAllowFileAccess(false); s.setAllowContentAccess(false); s.setTextZoom(100); s.setSupportZoom(false);
        ui.setOverScrollMode(View.OVER_SCROLL_NEVER);
        ui.addJavascriptInterface(new Bridge(), "KursuApp");
        ui.setWebViewClient(new WebViewClient() {
            @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) { return LOCAL.equals(r.getUrl().getHost()) ? asset(r.getUrl().getPath()) : null; }
            @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return !LOCAL.equals(r.getUrl().getHost()); }
            @Override public void onPageFinished(WebView v, String u) { uiReady = true; sendInsets(); if (pendingText != null) { String t = pendingText; pendingText = null; openText(t); } }
            @Override public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) { recreate(); return true; }
        });
        root.addView(ui, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        ui.loadUrl("https://" + LOCAL + "/index.html");
    }
    private WebResourceResponse asset(String path) {
        String name = path == null || path.equals("/") ? "/index.html" : path;
        String type = name.endsWith(".js") ? "text/javascript" : name.endsWith(".css") ? "text/css" : name.endsWith(".png") ? "image/png" : "text/html";
        try { return new WebResourceResponse(type, type.startsWith("image") ? null : "utf-8", getAssets().open("app" + name)); }
        catch (IOException e) { return new WebResourceResponse("text/plain", "utf-8", 404, "Not Found", Map.of(), new ByteArrayInputStream(new byte[0])); }
    }
    private void js(String code) { runOnUiThread(() -> { if (ui != null) ui.evaluateJavascript(code, null); }); }
    private void answer(int id, boolean ok, Object value) { js("kursuAnswer(" + id + "," + ok + "," + (value instanceof JSONObject ? value.toString() : value == null ? "null" : JSONObject.quote(value.toString())) + ")"); }
    private void tooOld() { TextView t = new TextView(this); int p = (int) (32 * density()); t.setPadding(p, p * 3, p, p); t.setTextSize(18); t.setText(R.string.old); setContentView(t); }
    private float density() { return getResources().getDisplayMetrics().density; }

    private void insets(WindowInsets i) {
        int top, bottom, ime = 0;
        if (Build.VERSION.SDK_INT >= 30) { android.graphics.Insets b = i.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout()); top = b.top; bottom = b.bottom; ime = i.getInsets(WindowInsets.Type.ime()).bottom; if (full == null) root.setPadding(b.left, 0, b.right, ime); }
        else { top = i.getSystemWindowInsetTop(); bottom = i.getSystemWindowInsetBottom(); if (full == null) root.setPadding(i.getSystemWindowInsetLeft(), 0, i.getSystemWindowInsetRight(), 0); if (bottom > 160 * density()) { root.setPadding(root.getPaddingLeft(), 0, root.getPaddingRight(), bottom); ime = bottom; } }
        sat = Math.round(top / density()); sab = ime > 0 ? 0 : Math.round(bottom / density()); sendInsets();
    }
    private void sendInsets() { if (uiReady) js("kursuInsets(" + sat + "," + sab + ")"); }
    private void bars(String theme) {
        boolean dark = theme.equals("dark") || !theme.equals("light") && (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
        root.setBackgroundColor(dark ? 0xFF191113 : 0xFFFFF8F8);
        if (ui != null) ui.setBackgroundColor(dark ? 0xFF191113 : 0xFFFFF8F8);
        if (Build.VERSION.SDK_INT >= 30) { int m = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS | WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS; WindowInsetsController c = getWindow().getInsetsController(); if (c != null) c.setSystemBarsAppearance(dark ? 0 : m, m); }
        else { int f = View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR, v = root.getSystemUiVisibility(); root.setSystemUiVisibility(dark ? v & ~f : v | f); }
    }
    private String theme = "system";
    @Override public void onConfigurationChanged(Configuration c) { super.onConfigurationChanged(c); bars(theme); }

    // MARK: Oynatıcı
    @SuppressLint({"SetJavaScriptEnabled", "AddJavascriptInterface"}) private WebView player() {
        if (player != null) return player;
        WebView w = new WebView(this);
        w.setBackgroundColor(Color.BLACK); w.setVisibility(View.GONE);
        WebSettings s = w.getSettings();
        s.setJavaScriptEnabled(true); s.setDomStorageEnabled(true); s.setMediaPlaybackRequiresUserGesture(false); s.setAllowFileAccess(false); s.setAllowContentAccess(false);
        CookieManager.getInstance().setAcceptThirdPartyCookies(w, true);
        w.addJavascriptInterface(new Object() {
            // Sayfadan yalnızca oynatıcının durumu geçer.
            @JavascriptInterface public void tell(String m) { if (m == null || m.length() > 2000 || !mode.equals("watch")) return; try { js("kursuPlayer(" + new JSONObject(m) + ")"); } catch (JSONException ignored) { } }
        }, "KursuPage");
        w.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                Uri u = r.getUrl(); if (!r.isForMainFrame()) return false;
                if ("https".equals(u.getScheme()) && u.getHost() != null && ALLOWED.matcher(u.getHost()).matches()) return false;
                if ("https".equals(u.getScheme()) && r.hasGesture()) view(u);        // reklam ya da açıklama bağlantısı tarayıcıda açılır
                return true;
            }
            @Override public void onPageCommitVisible(WebView v, String u) { inject(v, u); }
            @Override public void onPageFinished(WebView v, String u) { inject(v, u); if (mode.equals("site")) js("kursuSite()"); }
            @Override public void onReceivedError(WebView v, WebResourceRequest r, WebResourceError e) { if (r.isForMainFrame() && mode.equals("watch")) js("kursuPlayer({error:" + JSONObject.quote(String.valueOf(e.getDescription())) + "})"); }
            @Override public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) { root.removeView(v); v.destroy(); player = null; if (mode.equals("watch")) js("kursuPlayer({error:' '})"); return true; }
        });
        w.setWebChromeClient(new WebChromeClient() {
            @Override public void onShowCustomView(View v, CustomViewCallback c) { enterFull(v, c); }
            @Override public void onHideCustomView() { leaveFull(); }
        });
        root.addView(w, new FrameLayout.LayoutParams(0, 0));
        return player = w;
    }
    private void inject(WebView v, String url) {
        Uri u = Uri.parse(url); if (!mode.equals("watch") || u.getHost() == null || !u.getHost().endsWith(".youtube.com") || !"/watch".equals(u.getPath())) return;
        v.evaluateJavascript("if(!window.kursuOn){window.kursuOn=1;" + pageScript + "\n;KURSU_PAGE.report(m=>KursuPage.tell(JSON.stringify(m)),{id:'" + video + "',rate:" + rate + "})}", null);
    }
    private void enterFull(View v, WebChromeClient.CustomViewCallback c) {
        if (full != null) { c.onCustomViewHidden(); return; }
        full = v; fullDone = c; v.setBackgroundColor(Color.BLACK); root.setPadding(0, 0, 0, 0);
        root.addView(v, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE); getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        if (Build.VERSION.SDK_INT >= 30) { WindowInsetsController k = getWindow().getInsetsController(); if (k != null) { k.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE); k.hide(WindowInsets.Type.systemBars()); } }
        else root.setSystemUiVisibility(root.getSystemUiVisibility() | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY);
    }
    private void leaveFull() {
        if (full == null) return;
        root.removeView(full); full = null; if (fullDone != null) fullDone.onCustomViewHidden(); fullDone = null;
        setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED); getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        if (Build.VERSION.SDK_INT >= 30) { WindowInsetsController k = getWindow().getInsetsController(); if (k != null) k.show(WindowInsets.Type.systemBars()); }
        else root.setSystemUiVisibility(root.getSystemUiVisibility() & ~(View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY));
        root.requestApplyInsets();
    }
    private void command(String c, double x) { if (player != null && mode.equals("watch")) player.evaluateJavascript("window.KURSU_PAGE&&KURSU_PAGE.run(" + JSONObject.quote(c) + "," + x + ")", null); }

    // MARK: Yaşam döngüsü
    @Override protected void onPause() { super.onPause(); command("pause", 0); }
    @Override protected void onStop() { super.onStop(); CookieManager.getInstance().flush(); }
    @Override protected void onDestroy() { if (player != null) player.destroy(); if (ui != null) ui.destroy(); pool.shutdownNow(); super.onDestroy(); }
    @Override public void onBackPressed() { back(); }
    void back() {
        if (full != null) { leaveFull(); return; }
        if (mode.equals("site") && player != null && player.canGoBack()) { player.goBack(); return; }
        if (ui == null) { finish(); return; }
        ui.evaluateJavascript("window.kursuBack?kursuBack():false", r -> { if (!"true".equals(r)) moveTaskToBack(true); });
    }
    private void take(Intent i) { if (i == null || !Intent.ACTION_SEND.equals(i.getAction())) return; String t = i.getStringExtra(Intent.EXTRA_TEXT); i.setAction(Intent.ACTION_MAIN); if (t == null) return; if (uiReady) openText(t); else pendingText = t; }
    /** Paylaşılan metindeki bağlantıyı, yoksa metnin kendisini arar. */
    static String shared(String t) { for (String w : t.trim().split("\\s+")) if (w.startsWith("https://")) return w; return t.trim(); }
    private void openText(String t) { js("setTimeout(()=>search(" + JSONObject.quote(shared(t)) + "),300)"); }
    private void view(Uri u) { try { startActivity(new Intent(Intent.ACTION_VIEW, u).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); } catch (ActivityNotFoundException ignored) { } }

    // MARK: Dosya
    @Override protected void onActivityResult(int code, int result, Intent data) {
        super.onActivityResult(code, result, data);
        final int id = pendingId; final Uri u = result == RESULT_OK && data != null ? data.getData() : null; final String body = exportBody; exportBody = null;
        if (u == null) { answer(id, true, null); return; }
        pool.execute(() -> {
            try {
                if (code == EXPORT) { try (OutputStream o = getContentResolver().openOutputStream(u, "wt")) { o.write(body.getBytes(StandardCharsets.UTF_8)); } answer(id, true, "ok"); }
                else try (InputStream in = getContentResolver().openInputStream(u)) { answer(id, true, new String(readAll(in, null), StandardCharsets.UTF_8)); }
            } catch (IOException | RuntimeException e) { answer(id, false, "file"); }
        });
    }
    /** Aranan sözcük verilmişse görülür görülmez okuma kesilir ve yalnızca çevresi döner. */
    static byte[] readAll(InputStream in, String until) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream(); byte[] b = new byte[16384]; int n; String tail = "";
        while ((n = in.read(b)) > 0) {
            if (until == null) { out.write(b, 0, n); if (out.size() > 24 << 20) throw new IOException("size"); continue; }
            tail += new String(b, 0, n, StandardCharsets.ISO_8859_1); int k = tail.indexOf(until);
            if (k >= 0 && tail.indexOf('"', k + until.length()) > 0) return tail.substring(k, Math.min(tail.length(), k + 200)).getBytes(StandardCharsets.UTF_8);
            tail = tail.substring(Math.max(0, tail.length() - 200));
        }
        return out.toByteArray();
    }

    /** Arayüzün çağırabildikleri. Yalnızca kursu.local sayfası bu nesneyi görür. */
    final class Bridge {
        @JavascriptInterface public String start() {
            JSONObject o = new JSONObject();
            try { o.put("lang", Locale.getDefault().getLanguage().equals("tr") ? "tr" : "en"); o.put("version", getPackageManager().getPackageInfo(getPackageName(), 0).versionName); } catch (Exception ignored) { }
            try { String s = new String(file.readFully(), StandardCharsets.UTF_8); new JSONObject(s); o.put("library", s); }
            catch (IOException ignored) { }                                          // ilk açılış
            catch (JSONException e) { file.getBaseFile().renameTo(new File(getFilesDir(), "kitaplik-okunamadi-" + System.currentTimeMillis() + ".json")); }
            return o.toString();
        }
        @JavascriptInterface public synchronized void save(String s) {
            FileOutputStream o = null;
            try { o = file.startWrite(); o.write(s.getBytes(StandardCharsets.UTF_8)); file.finishWrite(o); } catch (IOException e) { if (o != null) file.failWrite(o); }
        }
        @JavascriptInterface public void request(int id, String path, String body, String lang, String until) {
            if (path == null || !PATH.matcher(path).matches()) { answer(id, false, "path"); return; }
            pool.execute(() -> {
                HttpURLConnection c = null;
                try {
                    c = (HttpURLConnection) new URL(HOME + path).openConnection();
                    c.setConnectTimeout(15000); c.setReadTimeout(20000); c.setRequestProperty("User-Agent", DESKTOP);
                    c.setRequestProperty("Accept-Language", "tr".equals(lang) ? "tr-TR,tr;q=0.9,en;q=0.6" : "en-US,en;q=0.9");
                    String k = CookieManager.getInstance().getCookie(HOME); if (k != null) c.setRequestProperty("Cookie", k);
                    if (body != null) { c.setRequestMethod("POST"); c.setDoOutput(true); c.setRequestProperty("Content-Type", "application/json"); c.setRequestProperty("Origin", HOME); try (OutputStream o = c.getOutputStream()) { o.write(body.getBytes(StandardCharsets.UTF_8)); } }
                    int status = c.getResponseCode(); JSONObject r = new JSONObject();
                    try (InputStream in = status < 400 ? c.getInputStream() : c.getErrorStream()) { r.put("text", in == null ? "" : new String(readAll(in, until), StandardCharsets.UTF_8)); }
                    r.put("status", status); r.put("url", c.getURL().toString()); answer(id, true, r);
                } catch (IOException | JSONException | RuntimeException e) { answer(id, false, "network"); }
                finally { if (c != null) c.disconnect(); }
            });
        }
        @JavascriptInterface public void open(String id, double t, double r, String lang) {
            if (!VIDEO.matcher(id).matches()) return;
            runOnUiThread(() -> { mode = "watch"; video = id; rate = r; player().getSettings().setUserAgentString(DESKTOP); player().loadUrl(HOME + "/watch?v=" + id + "&hl=" + ("en".equals(lang) ? "en" : "tr") + (t > 5 ? "&t=" + (int) t + "s" : "")); });
        }
        @JavascriptInterface public void close() { runOnUiThread(() -> { mode = ""; if (player != null) { player.loadUrl("about:blank"); player.clearHistory(); player.setVisibility(View.GONE); } }); }
        @JavascriptInterface public void rect(double x, double y, double w, double h) {
            runOnUiThread(() -> {
                if (w < 1 || h < 1 || mode.isEmpty()) { if (player != null) player.setVisibility(View.GONE); return; }
                float d = density(); FrameLayout.LayoutParams p = new FrameLayout.LayoutParams((int) Math.round(w * d), (int) Math.round(h * d)); p.leftMargin = (int) Math.round(x * d); p.topMargin = (int) Math.round(y * d);
                player().setLayoutParams(p); player().setVisibility(View.VISIBLE);
            });
        }
        @JavascriptInterface public void cmd(String c, double x) { runOnUiThread(() -> { if (c.equals("rate")) rate = x; command(c, x); }); }
        @JavascriptInterface public void site(String kind, String lang) {
            runOnUiThread(() -> { mode = "site"; player().getSettings().setUserAgentString(null); player().clearHistory(); player().loadUrl(kind.equals("login") ? "https://accounts.google.com/ServiceLogin?service=youtube&hl=" + ("en".equals(lang) ? "en" : "tr") + "&continue=" + Uri.encode(HOME + "/signin?action_handle_signin=true&app=m&next=%2F") : "https://m.youtube.com/results?search_query=ders"); });
        }
        /** Yalnızca oturum çerezinin varlığına bakılır; içeriği okunmaz. */
        @JavascriptInterface public boolean account() { String c = CookieManager.getInstance().getCookie(HOME); return c != null && c.contains("SAPISID="); }
        @JavascriptInterface public void signOut() { runOnUiThread(() -> { close(); CookieManager.getInstance().removeAllCookies(null); CookieManager.getInstance().flush(); WebStorage.getInstance().deleteOrigin("https://m.youtube.com"); WebStorage.getInstance().deleteOrigin(HOME); }); }
        @JavascriptInterface public void theme(String t) { runOnUiThread(() -> { theme = t; bars(t); }); }
        @JavascriptInterface public void external(String u) { Uri x = Uri.parse(u); if ("https".equals(x.getScheme()) && x.getHost() != null && (x.getHost().equals("www.youtube.com") || x.getHost().equals("github.com"))) runOnUiThread(() -> view(x)); }
        @JavascriptInterface public void copy(String s) { runOnUiThread(() -> ((ClipboardManager) getSystemService(CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kürsü", s))); }
        @JavascriptInterface public void exportText(int id, String name, String body, String type) { runOnUiThread(() -> { pendingId = id; exportBody = body; pick(new Intent(Intent.ACTION_CREATE_DOCUMENT).setType(type).putExtra(Intent.EXTRA_TITLE, name), EXPORT, id); }); }
        @JavascriptInterface public void importText(int id) { runOnUiThread(() -> { pendingId = id; pick(new Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*"), IMPORT, id); }); }
        @JavascriptInterface public void tooOld() { runOnUiThread(MainActivity.this::tooOld); }
        private void pick(Intent i, int code, int id) { try { startActivityForResult(i.addCategory(Intent.CATEGORY_OPENABLE), code); } catch (ActivityNotFoundException e) { answer(id, false, "file"); } }
    }
}
