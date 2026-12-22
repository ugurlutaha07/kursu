import Foundation

/// Eğitim süzgeci. Ağ erişimi yok; yalnızca başlık, tür ve YouTube'un verdiği kategoriye bakar.
/// Karar sırası: kullanıcının kendi seçimi, YouTube'un kurs etiketi, kategori ve başlık.
public struct EducationFilter: Sendable {
    public struct Rules: Sendable {
        public var strict = false
        public var allowed: Set<String> = [], hidden: Set<String> = []
        public var trusted: Set<String> = [], blocked: Set<String> = []
        public init() {}
    }
    public struct Signals: Sendable { public let strong, weak, hard, soft: Bool }
    private enum Kind { case open, tech, mixed, closed }

    private let strong, weak, hard, soft: NSRegularExpression
    public init() {
        (strong, weak, hard, soft) = (Self.compile(Self.strongWords), Self.compile(Self.weakWords), Self.compile(Self.hardNo), Self.compile(Self.softNo))
    }

    /// `category` hiç verilmediyse (`.unasked`) ve gerekiyorsa `nil` döner: kategori sorulmalıdır.
    public func judge(_ item: Item, category: Category, rules: Rules = .init()) -> Verdict? {
        if rules.hidden.contains(item.id) { return .init(false, .hidden) }
        if rules.allowed.contains(item.id) { return .init(true, .allowed) }
        if rules.blocked.contains(item.channelID) { return .init(false, .blocked) }
        if rules.trusted.contains(item.channelID) { return .init(true, .trusted) }
        let s = signals(item.title)
        if s.hard { return .init(false, .title) }
        if item.isCourse { return .init(true, .course) }
        let clear = s.strong && !s.soft
        switch category {
        case .unasked: return clear && !rules.strict ? .init(true, .title) : nil
        case .unknown: return clear || (s.weak && !s.soft && !rules.strict) ? .init(true, .title) : .init(false, .unknown)
        case .named(let name):
            let yes = Verdict(true, .category, name), no = Verdict(false, .category, name), kind = Self.kind(name)
            if kind == .open { return yes }
            if s.soft { return .init(false, .title) }
            if rules.strict { return kind == .tech && (s.strong || s.weak) ? yes : no }
            return kind == .tech || s.strong || (kind == .mixed && s.weak) ? yes : no
        }
    }

    public func signals(_ title: String) -> Signals {
        let t = Self.normalize(title).replacingOccurrences(of: #"\bof course\b"#, with: " ", options: .regularExpression)
        let hit = { (r: NSRegularExpression) in r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
        return .init(strong: hit(strong), weak: hit(weak), hard: hit(hard), soft: hit(soft))
    }

    public static func normalize(_ s: String) -> String {
        let lower = s.replacingOccurrences(of: "İ", with: "i").replacingOccurrences(of: "I", with: "i").lowercased().replacingOccurrences(of: "ı", with: "i").replacingOccurrences(of: "’", with: "'")
        var out = String.UnicodeScalarView()
        for u in lower.decomposedStringWithCanonicalMapping.unicodeScalars where !(0x300...0x36F).contains(u.value) { out.append(u) }
        return String(out).precomposedStringWithCanonicalMapping
    }

    private static func kind(_ c: String) -> Kind {
        switch c {
        case "Education": .open
        case "Science & Technology": .tech
        case "Howto & Style", "People & Blogs", "Nonprofits & Activism", "News & Politics", "Autos & Vehicles", "Travel & Events", "Pets & Animals", "Sports": .mixed
        default: .closed                                   // Müzik, Oyun, Eğlence, Komedi...
        }
    }

    private static func compile(_ words: [String]) -> NSRegularExpression {
        let parts = Set(words).map { w -> String in
            let open = w.hasSuffix("*"), body = NSRegularExpression.escapedPattern(for: normalize(open ? String(w.dropLast()) : w))
            // Sözcük arası boşluk kullanmayan yazılarda sınır aranmaz
            if body.unicodeScalars.contains(where: { (0x0E00...0x0EFF).contains($0.value) || (0x3040...0x30FF).contains($0.value) || (0x3400...0x9FFF).contains($0.value) || (0xAC00...0xD7AF).contains($0.value) }) { return body }
            return #"(?<![\p{L}\p{N}])"# + body + (open ? "" : #"(?![\p{L}\p{N}])"#)
        }
        return try! NSRegularExpression(pattern: parts.joined(separator: "|"))
    }

    // Sondaki * "bu harflerle başlayan sözcük" demektir. Kendi dilin için sözcük eklemen yeterli.
    private static let strongWords = [
        "belgesel*", "documentary", "documentaries", "nasil yapilir",
        "ders", "dersi", "dersleri", "dersler", "konu anlatimi*", "konu ozeti", "soru cozum*", "kurs", "kursu", "kurslari", "tyt", "ayt", "yks", "lgs", "kpss", "ales", "yds", "yokdil", "egitim seti", "egitimi",
        "lesson*", "tutorial*", "course*", "lecture*", "bootcamp", "masterclass", "full course", "exam prep", "gcse", "ielts", "toefl", "mcat", "ap calculus", "problem set", "study guide",
        "unterricht", "vorlesung*", "lernvideo", "nachhilfe", "kurs*", "cours", "tuto", "tutoriel*", "lecon*", "curso*", "clase*", "leccion*", "tutoriales", "aula*", "videoaula*", "licao", "lezione", "lezioni", "corso", "lekcja", "lekcje", "pelajaran", "belajar", "bai giang", "bai hoc",
        "урок*", "лекци*", "курс", "курсы", "обучение", "درس", "دروس", "شرح", "دورة", "محاضرة", "पाठ", "कोर्स", "ट्यूटोरियल", "講座", "授業", "講義", "入門", "解説", "강의", "강좌", "수업", "教程", "课程", "課程", "讲解", "教學", "教学", "บทเรียน",
    ]
    private static let weakWords = [
        "egzersiz*", "antrenman*", "beslenme*", "tarif", "tarifi", "yapimi", "tamir*", "onarim*", "bakimi", "teknik*", "taktik*", "ipucu", "ipuclari", "workout*", "exercise*", "recipe*", "diy", "repair*", "fix", "technique*", "tips",
        "nasil", "nedir", "neden", "niye", "nicin", "ogren*", "egitim*", "rehber*", "anlatim*", "matemati*", "fizik*", "kimya*", "biyoloji*", "tarih", "tarihi", "cografya", "edebiyat*", "geometri*", "ingilizce*", "programlama*", "yazilim*", "belgesel*", "deney*", "kara deli*", "karadeli*", "uzay*", "evren*", "gezegen*", "astronom*", "atom*", "felsefe*", "psikoloji*", "ekonomi*",
        "how", "why", "what is", "what are", "learn*", "explain*", "guide", "basics", "beginner*", "introduction", "intro to", "math*", "physics", "chemistry", "biology", "history of", "algebra", "calculus", "geometry", "grammar", "programming", "coding", "documentary", "science", "theory", "fundamentals", "step by step",
        "wie", "warum", "erklart", "lernen", "grundlagen", "comment", "pourquoi", "apprendre", "expliqu*", "como", "por que", "aprend*", "explica*", "imparare", "spiegaz*", "jak", "cara", "как", "почему", "что такое", "كيف", "تعلم", "कैसे", "सीखें", "使い方", "勉強", "学ぶ", "방법", "배우기", "数学", "數學", "物理", "化学", "微积分", "微積分", "如何", "学习", "學習", "怎么",
    ]
    /// Ders gibi görünse de öğretmeyen türler: Eğitim kategorisinde bile elenir.
    private static let hardNo = [
        "ders calisma muzi*", "calisma muzi*", "odaklanma muzi*", "study music", "focus music", "music for study*", "music to study*", "lofi", "lo-fi", "lo fi", "asmr", "white noise", "benimle ders calis*", "benimle calis*", "study with me", "prank*", "gameplay", "let's play", "montage", "official video", "official music video", "official audio", "lyrics", "sarki sozleri", "karaoke",
    ]
    private static let softNo = [
        "saka", "sakasi", "sakalar*", "komik*", "eglenceli anlar", "caps", "tepki", "tepkisi", "tepki videosu", "vlog*", "skec*", "parodi*", "fragman*", "dizi", "bolum fragmani", "kutu acilimi", "cekilis*", "magazin", "mac ozeti", "ders verdi", "hayat dersi",
        "funny", "meme*", "reaction", "reacts", "reacting", "unboxing", "giveaway", "trailer", "parody", "comedy", "highlights", "drama", "gossip", "haul", "remix", "mukbang", "vine*", "fails", "tier list", "speedrun", "leaked", "rumor*", "taught a lesson",
        "lustig*", "drole*", "gracios*", "engracad*", "divertente", "приколы", "реакция", "трейлер", "مضحك", "搞笑", "웃긴", "実況", "切り抜き",
    ]
}
