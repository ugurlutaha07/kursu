import Testing
@testable import KursuCore

private let filter = EducationFilter()
private func ok(_ title: String, _ c: Category = .unasked, _ rules: EducationFilter.Rules = .init(), course: Bool = false) -> Bool? {
    filter.judge(Item(id: "aaaaaaaaaaa", title: title, channelID: "UC1", isCourse: course), category: c, rules: rules)?.passes
}
@Suite struct FilterTests {
    @Test(arguments: ["C# Dersleri - 1 Saatte C# Öğren", "TÜREV KONU ANLATIMI", "AYT Matematik İntegral", "Python Tutorial for Beginners", "Curso de guitarra", "Уроки русского языка", "Python入門講座", "파이썬 강의", "شرح الرياضيات", "Vorlesung Analysis 1"])
    func acikDersBasligiSormadanGecer(_ t: String) { #expect(ok(t) == true) }
    @Test(arguments: ["But what is a neural network?", "Kara delikler", "微分積分"])
    func belirsizBaslikSorulurEgitimseGecer(_ t: String) { #expect(ok(t) == nil); #expect(ok(t, .named("Education")) == true) }
    @Test(arguments: [("Never Gonna Give You Up", "Music"), ("Survivor son bölüm", "Entertainment"), ("How to win every fight", "Gaming"), ("Maç özeti", "Sports"), ("Komik matematik dersi", "Comedy"), ("Telefon kutu açılımı", "Science & Technology"), ("Günlük makyajım", "Howto & Style")])
    func egitimDisiElenir(_ t: String, _ c: String) { #expect(ok(t, .named(c)) == false) }
    @Test(arguments: ["Ders Çalışma Müziği 3 saat", "lofi beats to study", "Study with me 4 hours", "Benimle ders çalış"])
    func dersGibiGorunenElenir(_ t: String) { #expect(ok(t, .named("Education")) == false) }
    @Test func kapaliKategoridekiGercekDersGecer() { #expect(ok("Piano lesson 1", .named("Music")) == true); #expect(ok("Chess tutorial: openings", .named("Gaming")) == true); #expect(ok("Ekmek nasıl yapılır", .named("Howto & Style")) == true) }
    @Test func kategoriOgrenilemezse() { #expect(ok("Kara delikler", .unknown) == true && ok("Tatil günlüğüm", .unknown) == false); #expect(ok("Fizik dersi", .unknown) == true) }
    @Test func sikiMod() { var r = EducationFilter.Rules(); r.strict = true; #expect(ok("Fizik dersi", .unasked, r) == nil); #expect(ok("Fizik dersi", .named("Education"), r) == true); #expect(ok("Piano lesson", .named("Music"), r) == false) }
    @Test func kullanicininSecimiOnde() {
        var r = EducationFilter.Rules(); r.trusted = ["UC1"]; #expect(ok("x", .named("Music"), r) == true)
        r = .init(); r.blocked = ["UC1"]; #expect(ok("Fizik dersi", .unasked, r) == false)
        r = .init(); r.hidden = ["aaaaaaaaaaa"]; #expect(ok("Fizik dersi", .unasked, r) == false)
        r = .init(); r.allowed = ["aaaaaaaaaaa"]; #expect(ok("x", .named("Music"), r) == true)
    }
    @Test func kursEtiketiYeter() { #expect(ok("Türev", course: true) == true) }
    @Test func sozcukIciRastlantiSayilmaz() { #expect(!filter.signals("Anderson show").strong); #expect(!filter.signals("Of course not").strong); #expect(filter.signals("DERSİ").strong); #expect(!filter.signals("Somehow").weak) }
}
