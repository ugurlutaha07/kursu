<div align="center">

<img src="build/icon.png" alt="Kürsü" width="128">

# Kürsü

**YouTube'un öğreten yanı.**

YouTube'daki öğretici videoları konu konu gezdiren, gerisini eleyen Mac uygulaması.

[Türkçe](README.md) · [English](README.en.md)

<img src="docs/kesfet.png" alt="Keşfet ekranı" width="860">

</div>

## Neden

Ekmek yapmayı, gitar çalmayı ya da Python'u öğrenmek için YouTube'a giriyorsun, yan sütunda bambaşka bir şey çıkıyor ve bir saat gidiyor. Kürsü aramanı YouTube'a gönderir, sana yalnızca öğretici olanları gösterir.

## Neler var

- **Konular.** Dillerden ev tamiratına, yazılımdan belgesele 15 dal ve 115 alt konu. Her birinde en çok izlenenler, başkalarının hazırladığı oynatma listeleri ve bu yılın videoları.
- **Eğitim süzgeci.** Sonuçlar YouTube'un kendi kategorisine ve başlığına göre süzülür. Kategori dilden bağımsız olduğu için her dilde çalışır.
- **Sade izleme.** Öneri, yorum, Shorts ve otomatik oynatma yok. Başka sayfaya geçince video kenar çubuğunda küçük oynatıcıda sürer.
- **Kitaplık.** Beğeniler, sonra izle, oynatma listeleri, takip ettiğin kanallar ve kendi koleksiyonların. Videoları sürükleyip bırak, sıralarını değiştir.
- **Dakikalı notlar.** `N` tuşuna bas, yaz. Dakikaya tıklayınca video o ana gider. Notlar Markdown olarak dışa aktarılır.
- **Tekrar.** Unutmak istemediğin video 1, 7 ve 30 gün sonra yeniden karşına çıkar.
- **Kaldığın yerden devam.** Yarım kalan videolar açılış ekranında bekler, listelerde neyi bitirdiğin görünür.
- **Son söz sende.** Yanlış elenen videoyu geri al, bir kanala her zaman izin ver ya da kanalı gizle.

<img src="docs/dal.png" alt="Yazılım dalı" width="860">

<img src="docs/liste.png" alt="Oynatma listesi" width="860">

## Süzgeç nasıl karar verir

Arama sonuçlarının üstündeki her daire bir sonuçtur: dolan geçti, küçülen elendi.

1. Senin seçimlerin (izinli video, izinli ya da gizli kanal) her şeyden önce gelir.
2. YouTube'un "kurs" olarak işaretlediği listeler geçer.
3. Başlığından öğretici olduğu açıkça anlaşılanlar geçer.
4. Kalanların kategorisi YouTube'dan okunur. Eğitim geçer; müzik, oyun ve eğlence elenir; aradakiler için başlığa bakılır.

Elenenler nedeniyle birlikte listenin altında durur. Süzgeç kusursuz değildir, kategoriyi videoyu yükleyen kişi seçer.

## YouTube ile ilişkisi

- Videolar YouTube'un kendi izleme sayfasında ve kendi oynatıcısında oynar. Hiçbir video indirilmez, kopyalanmaz ya da yeniden yayınlanmaz.
- **Video reklamları engellenmez, atlatılmaz.** YouTube'da nasıl oynuyorsa öyle oynar. Premium üyeysen giriş yapabilirsin.
- Arama sonuçlarındaki sponsorlu kartlar ve izleme sayfasının yan sütunu gösterilmez.
- Arada sunucu yoktur. İstekler bilgisayarından doğrudan YouTube'a gider. Kitaplığın, notların ve ayarların yalnızca kendi bilgisayarında durur; beğenilerin YouTube hesabına işlenmez.
- Google, uygulama içi tarayıcılarda girişi reddedebilir. Uygulama giriş yapmadan da çalışır.

Kürsü bağımsız bir projedir; YouTube ya da Google ile bağlantılı değildir, onlar tarafından onaylanmamıştır. YouTube, Google LLC'nin ticari markasıdır. Kullanırken [YouTube Hizmet Şartları](https://www.youtube.com/t/terms) geçerlidir. Uygulama YouTube'un sayfa düzenini okuduğu için, YouTube düzeni değiştirdiğinde güncelleme gerekebilir.

## Kurulum

macOS 14 veya üstü gerekir. Hazır paket [Sürümler](https://github.com/ugurlutaha07/kursu/releases/latest) sayfasındadır. Paket Apple tarafından onaylı değildir; ilk açılışta uyarı çıkarsa Sistem Ayarları › Gizlilik ve Güvenlik bölümünden "Yine de Aç"ı seç.

Kaynaktan derlemek için Xcode 26 veya üstü gerekir:

```bash
git clone https://github.com/ugurlutaha07/kursu.git
cd kursu
./scripts/paketle.sh
open "dist/Kürsü.app"
```

`swift test` testleri çalıştırır. Windows ve Linux'ta çalışan ilk Electron sürümü `electron-1.0` etiketindedir, artık geliştirilmiyor.

## Kısayollar

| Tuş | İş |
| --- | --- |
| `⌘K` | Ara |
| `Boşluk` | Oynat, duraklat |
| `←` `→` | 10 saniye geri, ileri |
| `N` | Bulunduğun ana not yaz |
| `⌘L` | Beğen |
| `⌘N` | Yeni koleksiyon |
| `⇧⌘→` | Sonraki video |
| `⌘[` | Geri dön |

## Yapı

| Klasör | Görev |
| --- | --- |
| `Sources/KursuCore` | Süzgeç, YouTube okuma, konu ağacı ve kitaplık |
| `Sources/Kursu` | SwiftUI arayüzü ve oynatıcı |
| `Tests/KursuCoreTests` | Çekirdek testleri |

Yeni bir konu eklemek için [`Topics.swift`](Sources/KursuCore/Topics.swift) dosyasına bir satır, süzgece kendi dilinden sözcük eklemek için [`EducationFilter.swift`](Sources/KursuCore/EducationFilter.swift) dosyasına bakman yeterli.

## Lisans

[MIT](LICENSE) © 2026 Taha Uğurlu
