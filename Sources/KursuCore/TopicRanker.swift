import Foundation

/// Bir konunun "popüler" listesi. YouTube'un ham popülerlik sıralaması konudan uzaklaşabildiği için,
/// önce konuyla ilgili videolar alınır, ham listeden yalnızca konu adını taşıyanlar eklenir, sonra izlenmeye göre dizilir.
public enum TopicRanker {
    private static let filler: Set = ["ders", "dersi", "dersleri", "konu", "anlatimi", "egitimi", "egitim", "temel", "ve", "giris", "nasil", "yapimi", "tutorial", "course", "full", "lesson", "lessons", "learn", "for", "beginners", "and", "how", "to", "lecture", "training", "basics"]

    public static func keywords(_ query: String) -> [String] {
        EducationFilter.normalize(query).split(separator: " ").map(String.init).filter { !filler.contains($0) }
    }
    public static func popular(related: [Item], popular: [Item], query: String) -> [Item] {
        let words = keywords(query); var seen = Set<String>()
        let extra = popular.filter { i in let t = EducationFilter.normalize(i.title); return !words.isEmpty && words.allSatisfy { t.contains($0.count > 5 ? String($0.dropLast(1)) : $0) } }
        return (related + extra).filter { $0.kind == .video && ($0.seconds == 0 || $0.seconds >= 180) && seen.insert($0.id).inserted }.sorted { $0.views > $1.views }
    }
}
