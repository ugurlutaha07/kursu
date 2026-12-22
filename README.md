<div align="center">

<img src="build/icon.png" alt="Kürsü" width="128">

# Kürsü

**YouTube'da ders izle, dikkatin dağılmasın.**

YouTube'daki eğitim videolarını arayan, gerisini eleyen masaüstü uygulaması. macOS, Windows ve Linux.

[Türkçe](README.md) · [English](README.en.md)

<img src="docs/arama.png" alt="Arama sonuçları" width="860">

</div>

## Neden

Ders izlemek için YouTube'a giriyorsun, yan sütunda bambaşka bir şey çıkıyor ve bir saat gidiyor. YouTube'dan vazgeçmek de çözüm değil, çünkü dersler orada. Kürsü ikisinin arasında durur: aramalar YouTube'a gider, sana yalnızca öğretici olanlar gösterilir.

## Neler var

- **Eğitim süzgeci.** Sonuçlar YouTube'un kendi kategorisine ve başlığına göre süzülür. Kategori dilden bağımsız olduğu için her dilde çalışır.
- **Sade izleme.** Öneri, yorum, Shorts, bitiş kartı ve otomatik oynatma yok. Yalnızca ders var.
- **Kurslar ve listeler.** Dersler sırayla durur, hangisini bitirdiğin görünür.
- **Dakikalı notlar.** `N` tuşuna bas, yaz. Nota tıklayınca video o ana gider. Notlar Markdown olarak dışa aktarılır.
- **Kaldığın yerden devam.** Yarım kalan dersler açılış ekranında bekler.
- **Son söz sende.** Yanlış elenen videoyu geri al, bir kanala her zaman izin ver ya da kanalı gizle.
- **Yalnızca yazı.** Kapak görselleri kapatılabilir. Açık ve koyu tema, Türkçe ve İngilizce arayüz.

<img src="docs/izleme.png" alt="İzleme ekranı" width="860">

## Süzgeç nasıl karar verir

Arama sonuçlarının üstündeki her daire bir sonuçtur: dolan geçti, küçülen elendi.

1. Senin seçimlerin (izinli video, izinli ya da gizli kanal) her şeyden önce gelir.
2. YouTube'un "kurs" olarak işaretlediği listeler geçer.
3. Başlığından ders olduğu açıkça anlaşılanlar geçer.
4. Kalanların kategorisi YouTube'dan okunur. Eğitim geçer; müzik, oyun ve eğlence elenir; aradakiler için başlığa bakılır.

Elenenler nedeniyle birlikte listenin altında durur. Süzgeç kusursuz değildir, kategoriyi videoyu yükleyen kişi seçer. Kurallar [`src/filter.js`](src/filter.js) dosyasındadır, kendi dilin için sözcük eklemen yeterlidir.

## YouTube ile ilişkisi

- Videolar YouTube'un kendi izleme sayfasında ve kendi oynatıcısında oynar. Hiçbir video indirilmez, kopyalanmaz ya da yeniden yayınlanmaz.
- **Video reklamları engellenmez, atlatılmaz.** YouTube'da nasıl oynuyorsa öyle oynar. Premium üyeysen giriş yapabilirsin.
- Arama sonuçlarındaki sponsorlu kartlar ve izleme sayfasının yan sütunu gösterilmez.
- Arada sunucu yoktur. İstekler bilgisayarından doğrudan YouTube'a gider. Geçmişin, notların ve ayarların yalnızca kendi bilgisayarında durur.
- Google, uygulama içi tarayıcılarda girişi reddedebilir. Uygulama giriş yapmadan da çalışır.

Kürsü bağımsız bir projedir; YouTube ya da Google ile bağlantılı değildir, onlar tarafından onaylanmamıştır. YouTube, Google LLC'nin ticari markasıdır. Kullanırken [YouTube Hizmet Şartları](https://www.youtube.com/t/terms) geçerlidir. Uygulama YouTube'un sayfa düzenini okuduğu için, YouTube düzeni değiştirdiğinde güncelleme gerekebilir.

## Kurulum

Hazır paketler [Sürümler](https://github.com/ugurlutaha07/kursu/releases/latest) sayfasındadır. Paketler imzalı değildir. macOS ilk açılışta uyarırsa Sistem Ayarları › Gizlilik ve Güvenlik bölümünden "Yine de Aç"ı seç.

Kaynaktan çalıştırmak için Node.js 22 veya üstü gerekir:

```bash
git clone https://github.com/ugurlutaha07/kursu.git
cd kursu
npm install
npm start
```

`npm test` testleri çalıştırır, `npm run package` bulunduğun sistem için paket üretir.

## Kısayollar

| Tuş | İş |
| --- | --- |
| `⌘K` / `Ctrl+K` | Ara |
| `N` | Bulunduğun ana not yaz |
| `Boşluk` | Oynat, duraklat |
| `←` `→` | 10 saniye geri, ileri |
| `Esc` | Geri dön |

## Yapı

| Dosya | Görev |
| --- | --- |
| `src/filter.js` | Eğitim süzgeci |
| `src/youtube.js` | Arama, liste ve kategori okuma |
| `src/player.js` | İzleme sayfasını sadeleştirme |
| `main.js` | Pencere, oynatıcı ve kayıt |
| `app/` | Arayüz |

## Lisans

[MIT](LICENSE) © 2026 Taha Uğurlu. Archivo yazı tipi [SIL Open Font License](app/fonts/OFL.txt) ile dağıtılır.
