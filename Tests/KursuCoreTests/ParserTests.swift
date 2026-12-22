import Foundation
import Testing
@testable import KursuCore

private let sample = """
{"a":[{"videoRenderer":{"videoId":"aaaaaaaaaaa","title":{"runs":[{"text":"Ders 1"}]},"ownerText":{"runs":[{"text":"Kanal","navigationEndpoint":{"browseEndpoint":{"browseId":"UCx"}}}]},"lengthText":{"simpleText":"1:02:03"},"viewCountText":{"simpleText":"1.634.640 görüntüleme"}}},
{"adSlotRenderer":{"videoRenderer":{"videoId":"ccccccccccc","title":{"simpleText":"Reklam"}}}},{"gridShelfViewModel":[{"videoRenderer":{"videoId":"ddddddddddd","title":{"simpleText":"Short"}}}]},
{"lockupViewModel":{"contentType":"LOCKUP_CONTENT_TYPE_COURSE","contentId":"PLaaaaaaaaaaaaaaaa","contentImage":{"u":"https://i.ytimg.com/vi/bbbbbbbbbbb/a.jpg","o":[{"thumbnailBadgeViewModel":{"text":"1.033 video"}}]},"metadata":{"lockupMetadataViewModel":{"title":{"content":"Türev"},"metadata":{"contentMetadataViewModel":{"metadataRows":[{"metadataParts":[{"text":{"content":"Hoca"}}]}]}}}}}},
{"lockupViewModel":{"contentType":"LOCKUP_CONTENT_TYPE_VIDEO","contentId":"eeeeeeeeeee","contentImage":{"o":[{"thumbnailBadgeViewModel":{"text":"27:51"}}]},"metadata":{"lockupMetadataViewModel":{"title":{"content":"Ders 2"},"image":{"a11yLabel":"Kanala git: Hoca: Mat"},"metadata":{"contentMetadataViewModel":{"metadataRows":[{"metadataParts":[{"text":{"content":"1,3 Mn"},"accessibilityLabel":"1,3 milyon görüntüleme"},{"text":{"content":"3 yıl önce"}}]}]}}}}}},
{"videoRenderer":{"videoId":"aaaaaaaaaaa","title":{"simpleText":"Ders 1"}}},{"continuationItemRenderer":{"x":{"continuationCommand":{"token":"T"}}}}]}
"""
@Suite struct ParserTests {
    @Test func sonuclarOkunurReklamVeShortsAlinmaz() throws {
        let (items, token) = PageParser.items(in: try JSONSerialization.jsonObject(with: Data(sample.utf8)))
        #expect(items.map(\.id) == ["aaaaaaaaaaa", "PLaaaaaaaaaaaaaaaa", "eeeeeeeeeee"]); #expect(token == "T")
        #expect(items[0].seconds == 3723 && items[0].channelID == "UCx" && items[0].views == 1_634_640)
        #expect(items[1].isCourse && items[1].count == 1033 && items[1].coverID == "bbbbbbbbbbb" && items[1].channel == "Hoca")
        #expect(items[2].seconds == 1671 && items[2].views == 1_300_000 && items[2].age == "3 yıl önce" && items[2].channel == "Hoca: Mat")
    }
    @Test func metindekiAyracaTakilmaz() { #expect(PageParser.object("ytInitialData", in: Data(#"window["ytInitialData"];var ytInitialData = {"a":"};\"{"};x"#.utf8)) == Data(#"{"a":"};\"{"}"#.utf8)) }
    @Test(arguments: [("245 B görüntüleme", 245_000), ("2.1M views", 2_100_000), ("1.2B views", 1_200_000_000), ("12,345 views", 12_345), ("3 yıl önce", 0), ("980 görüntüleme", 980), ("45 bin görüntüleme", 45_000)])
    func izlenme(_ s: String, _ n: Int) { #expect(PageParser.views(s) == n) }
    @Test func baglantilar() {
        #expect(PageParser.link("https://youtu.be/aaaaaaaaaaa?t=3")?.id == "aaaaaaaaaaa"); #expect(PageParser.link("youtube.com/watch?v=aaaaaaaaaaa&list=PLaaaaaaaaaaaa")?.kind == .video)
        #expect(PageParser.link("https://www.youtube.com/playlist?list=PLaaaaaaaaaaaa")?.kind == .list)
        for s in ["türev", "https://ornek.com/watch?v=aaaaaaaaaaa", "https://youtube.com.kotu.net/watch?v=aaaaaaaaaaa"] { #expect(PageParser.link(s) == nil) }
    }
    @Test func kategoriParcaParcaGelseDeBulunur() {
        let s = CategoryScanner(), d = Data((String(repeating: "x", count: 500) + #""category":"Science \u0026 Technology","y":1"#).utf8); var found: String?
        for i in stride(from: 0, to: d.count, by: 7) where found == nil { found = s.feed(d[i..<min(i + 7, d.count)]) }
        #expect(found == "Science & Technology")
    }
    @Test func konuSiralamasi() {
        let r = TopicRanker.popular(related: [Item(id: "1", title: "Do majör", seconds: 600, views: 5)], popular: [Item(id: "2", title: "Uyku müziği", seconds: 900, views: 99), Item(id: "3", title: "PİYANO Dersi 1", seconds: 900, views: 50), Item(id: "4", title: "piyano kısa", seconds: 30, views: 80)], query: "piyano dersleri")
        #expect(r.map(\.id) == ["3", "1"])
    }
    @Test func konuAgaciTutarli() {
        let subs = Topic.tree.flatMap { $0.subs(.tr) + $0.subs(.en) }
        #expect(Set(Topic.tree.map(\.id)).count == Topic.tree.count); #expect(subs.allSatisfy { Topic.find(sub: $0.id)?.sub == $0 })
        for l in Language.allCases { for t in Topic.tree { #expect(!t.subs(l).isEmpty); #expect(t.subs(l).allSatisfy { !$0.name(l).isEmpty }) } }
    }

    @Test func istekPayi() async {
        let r = Ration(limit: 2), t = Date.now
        var got: [Bool] = []; for s in [0.0, 1, 2, 3700] { got.append(await r.take(now: t + s)) }
        #expect(got == [true, true, false, true])
        await r.rest(now: t + 3700); let resting = await r.take(now: t + 7200), after = await r.take(now: t + 7400); #expect(!resting && after)
    }
    @Test func konuDisiOneriAlinmaz() {
        let good = (0..<8).map { Item(id: "k\($0)", title: "Kaynak nasıl yapılır \($0)", seconds: 600, views: 10) }
        let r = TopicRanker.popular(related: good + [Item(id: "x", title: "Çalışma programı nasıl yapılır", seconds: 600, views: 999)], popular: [], query: "kaynak nasıl yapılır dersleri")
        #expect(r.count == 8 && !r.contains { $0.id == "x" })
    }
}
