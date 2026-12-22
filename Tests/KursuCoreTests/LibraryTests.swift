import Foundation
import Testing
@testable import KursuCore

@Suite struct LibraryTests {
    let a = Item(id: "aaaaaaaaaaa", title: "A", channel: "K"), b = Item(id: "bbbbbbbbbbb", title: "B")
    @Test func ilerleme() {
        var l = Library(); l.record(a, time: 100, duration: 1000); l.record(b, time: 975, duration: 1000)
        #expect(l.inProgress.map(\.item.id) == [a.id] && l.finished.map(\.item.id) == [b.id]); #expect(l.fraction(a.id) == 0.1 && l.fraction(b.id) == 1)
        l.record(b, time: 10, duration: 1000); #expect(l.progress[b.id]!.done)   // biten ders yeniden açılınca bitmemiş sayılmaz
        l.record(a, time: 5, duration: 0); #expect(l.progress[a.id]!.time == 100)
    }
    @Test func begeniVeKoleksiyon() {
        var l = Library(); let on = Library.toggle(a, in: &l.liked), off = Library.toggle(a, in: &l.liked); #expect(on && !off && l.liked.isEmpty)
        let c = Library.Collection(name: "Sınav"); l.collections = [c]; let first = l.add(a, to: c.id), again = l.add(a, to: c.id); #expect(first && !again); #expect(l.collections[0].items == [a])
    }
    @Test func notlar() {
        var l = Library(); l.addNote("ikinci", at: 90, to: a); l.addNote("ilk", at: 5, to: a); let n = l.notebooks[a.id]!
        #expect(n.notes.map(\.text) == ["ilk", "ikinci"]); #expect(Library.markdown(n).contains("[1:30](https://www.youtube.com/watch?v=aaaaaaaaaaa&t=90s)"))
        n.notes.forEach { l.removeNote($0.id, from: a.id) }; #expect(l.notebooks.isEmpty)
    }
    @Test func tekrarAraliklari() {
        var l = Library(); let now = Date(timeIntervalSince1970: 1_800_000_000); l.startReview(a, now: now)
        #expect(l.dueReviews(now: now).isEmpty); #expect(l.dueReviews(now: now + 86400).count == 1)
        l.reviewed(a.id, now: now + 86400); #expect(l.dueReviews(now: now + 5 * 86400).isEmpty); #expect(l.dueReviews(now: now + 8 * 86400).count == 1)
        l.reviewed(a.id); l.reviewed(a.id); #expect(l.reviews.isEmpty)
    }
    @Test func haftalikSure() { var l = Library(); let now = Date.now; l.addWatched(60, now: now); l.addWatched(30, now: now - 3 * 86400); l.addWatched(500, now: now - 9 * 86400); #expect(l.watchedThisWeek(now: now) == 90) }
    @Test func kayitGidipGelir() throws { var l = Library(); l.record(a, time: 50, duration: 100, now: Date(timeIntervalSince1970: 1000)); l.liked = [a]; #expect(try JSONDecoder().decode(Library.self, from: JSONEncoder().encode(l)) == l) }
    @Test func eskiSurumAktarimi() {
        let old = #"{"v":1,"prefs":{"lang":"en","theme":"dark","strict":true,"covers":true,"rate":1.5},"saved":[{"kind":"list","id":"PL1","title":"L"},{"kind":"video","id":"v","title":"V"}],"hist":{"x":{"item":{"id":"x","title":"X"},"t":5.5,"d":9,"at":1000,"done":false}},"notes":{"x":{"item":{"id":"x","title":"X"},"list":[{"t":3,"x":"n","at":1}]}},"allowed":["q"],"trusted":[],"blocked":[{"id":"UC","name":"N"}]}"#
        let l = Library(electron: Data(old.utf8)); #expect(l?.lists.count == 1 && l?.later.count == 1 && l?.progress["x"]?.time == 5.5 && l?.notebooks["x"]?.notes.count == 1 && l?.preferences.rate == 1.5 && l?.blocked.count == 1)
    }

    @Test func eskiKayitOkunur() throws {
        var l = Library(); l.addSearch("a"); l.addSearch("b"); l.addSearch("a"); #expect(l.searches == ["a", "b"])
        l.searches = nil                                   // 2.0 kayıtlarında bu alanlar yoktu
        let d = try JSONEncoder().encode(l), text = String(decoding: d, as: UTF8.self)
        #expect(!text.contains("welcomed") && !text.contains("searches"))
        #expect(try JSONDecoder().decode(Library.self, from: d).preferences == l.preferences)
    }
}
