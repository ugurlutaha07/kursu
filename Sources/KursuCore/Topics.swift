// Konu ağacı. Yeni dal eklemek için bir satır yeterli; boş sorgu, konunun o dilde gösterilmeyeceği anlamına gelir.
// Simgeler SF Symbols adlarıdır.

public struct Topic: Identifiable, Hashable, Sendable {
    public struct Sub: Identifiable, Hashable, Sendable {
        public let id, icon: String
        let tr, en, queryTR, queryEN: String
        public func name(_ lang: Language) -> String { lang == .tr ? tr : en }
        public func query(_ lang: Language) -> String { lang == .tr ? queryTR : queryEN }
    }
    public let id, icon: String
    public let color: UInt32
    let tr, en: String
    let all: [Sub]
    public func name(_ lang: Language) -> String { lang == .tr ? tr : en }
    public func subs(_ lang: Language) -> [Sub] { all.filter { !$0.query(lang).isEmpty } }

    public static func find(sub id: String) -> (topic: Topic, sub: Sub)? {
        for t in tree { if let s = t.all.first(where: { $0.id == id }) { return (t, s) } }
        return nil
    }
}

private func s(_ id: String, _ icon: String, _ tr: String, _ en: String, _ queryTR: String, _ queryEN: String) -> Topic.Sub {
    .init(id: id, icon: icon, tr: tr, en: en, queryTR: queryTR, queryEN: queryEN)
}

extension Topic {
    public static let tree: [Topic] = [
        Topic(id: "language", icon: "character.bubble", color: 0xC2315A, tr: "Diller", en: "Languages", all: [
            s("language.english", "a.square", "İngilizce", "English", "ingilizce dersleri", "english lessons"),
            s("language.englishspeak", "waveform", "İngilizce konuşma", "English speaking", "ingilizce konuşma dersleri", "english speaking lessons"),
            s("language.german", "d.square", "Almanca", "German", "almanca dersleri", "learn german lessons"),
            s("language.french", "f.square", "Fransızca", "French", "fransızca dersleri", "learn french lessons"),
            s("language.spanish", "e.square", "İspanyolca", "Spanish", "ispanyolca dersleri", "learn spanish lessons"),
            s("language.russian", "r.square", "Rusça", "Russian", "rusça dersleri", "learn russian lessons"),
            s("language.arabic", "textformat", "Arapça", "Arabic", "arapça dersleri", "learn arabic lessons"),
            s("language.japanese", "character.ja", "Japonca", "Japanese", "japonca dersleri", "learn japanese lessons"),
            s("language.korean", "character.ko", "Korece", "Korean", "korece dersleri", "learn korean lessons"),
            s("language.turkish", "t.square", "Türkçe dil bilgisi", "Turkish", "türkçe dil bilgisi konu anlatımı", "learn turkish lessons"),
        ]),
        Topic(id: "code", icon: "chevron.left.forwardslash.chevron.right", color: 0x5B55B0, tr: "Yazılım", en: "Programming", all: [
            s("code.start", "play.square", "Sıfırdan başlangıç", "Getting started", "programlamaya giriş dersleri", "programming for beginners"),
            s("code.python", "terminal", "Python", "Python", "python dersleri", "python tutorial"),
            s("code.csharp", "number", "C#", "C#", "c# dersleri", "c# tutorial"),
            s("code.java", "cup.and.saucer", "Java", "Java", "java dersleri", "java tutorial"),
            s("code.js", "curlybraces", "JavaScript", "JavaScript", "javascript dersleri", "javascript tutorial"),
            s("code.web", "globe", "Web geliştirme", "Web development", "html css dersleri", "web development course"),
            s("code.mobile", "iphone", "Mobil uygulama", "Mobile apps", "mobil uygulama geliştirme dersleri flutter", "mobile app development tutorial"),
            s("code.games", "gamecontroller", "Oyun geliştirme", "Game development", "unity dersleri", "unity game development tutorial"),
            s("code.algorithms", "arrow.triangle.branch", "Algoritmalar", "Algorithms", "algoritma ve veri yapıları dersleri", "algorithms and data structures course"),
            s("code.database", "cylinder.split.1x2", "Veritabanı ve SQL", "Databases and SQL", "sql dersleri", "sql tutorial"),
            s("code.security", "lock.shield", "Siber güvenlik", "Cyber security", "siber güvenlik dersleri", "cyber security course"),
            s("code.git", "arrow.triangle.pull", "Git ve GitHub", "Git and GitHub", "git github dersleri", "git and github tutorial"),
        ]),
        Topic(id: "science", icon: "atom", color: 0x2F8F83, tr: "Fen bilimleri", en: "Science", all: [
            s("science.physics", "bolt", "Fizik", "Physics", "fizik konu anlatımı", "physics lessons"),
            s("science.chemistry", "flask", "Kimya", "Chemistry", "kimya konu anlatımı", "chemistry lessons"),
            s("science.biology", "leaf", "Biyoloji", "Biology", "biyoloji konu anlatımı", "biology lessons"),
            s("science.astronomy", "sparkle", "Astronomi", "Astronomy", "astronomi dersi uzay", "astronomy course"),
            s("science.anatomy", "figure.stand", "Anatomi ve tıp", "Anatomy and medicine", "anatomi dersleri tıp", "anatomy lectures"),
            s("science.genetics", "allergens", "Genetik", "Genetics", "genetik kalıtım konu anlatımı", "genetics lesson"),
            s("science.earth", "mountain.2", "Yer bilimleri", "Earth science", "jeoloji dersleri", "geology lecture"),
            s("science.experiments", "testtube.2", "Deneyler", "Experiments", "fen deneyleri", "science experiments explained"),
        ]),
        Topic(id: "home", icon: "house", color: 0xA65E2E, tr: "Ev ve el işi", en: "Home and making", all: [
            s("home.cooking", "fork.knife", "Yemek yapımı", "Cooking", "yemek yapmayı öğrenmek temel teknikler", "cooking lessons techniques"),
            s("home.baking", "birthday.cake", "Ekmek ve pasta", "Baking", "evde ekmek nasıl yapılır", "baking for beginners how to"),
            s("home.repair", "wrench.adjustable", "Ev tamiratı", "Home repair", "ev tamiratı nasıl yapılır", "home repair how to"),
            s("home.garden", "tree", "Bahçe ve bitkiler", "Gardening", "bitki bakımı nasıl yapılır", "gardening for beginners"),
            s("home.sewing", "scissors", "Dikiş ve örgü", "Sewing and knitting", "dikiş dersleri", "sewing tutorial for beginners"),
            s("home.wood", "hammer", "Ahşap işleri", "Woodworking", "ahşap işleri dersleri", "woodworking tutorial"),
        ]),
        Topic(id: "culture", icon: "theatermasks", color: 0x8A3F5C, tr: "Kültür ve belgesel", en: "Culture and documentaries", all: [
            s("culture.nature", "pawprint", "Doğa belgeselleri", "Nature documentaries", "doğa belgeseli", "nature documentary"),
            s("culture.space", "moon.stars", "Uzay belgeselleri", "Space documentaries", "uzay belgeseli", "space documentary"),
            s("culture.histdoc", "scroll", "Tarih belgeselleri", "History documentaries", "tarih belgeseli", "history documentary"),
            s("culture.literature", "books.vertical", "Edebiyat ve kitaplar", "Literature and books", "edebiyat kitap incelemesi anlatımı", "literature lecture"),
            s("culture.arthistory", "paintpalette", "Sanat tarihi", "Art history", "sanat tarihi dersleri", "art history lecture"),
            s("culture.film", "movieclapper", "Sinema", "Film studies", "sinema tarihi anlatımı", "film studies explained"),
        ]),
        Topic(id: "design", icon: "paintbrush.pointed", color: 0xC0477F, tr: "Tasarım ve medya", en: "Design and media", all: [
            s("design.photoshop", "photo", "Photoshop", "Photoshop", "photoshop dersleri", "photoshop tutorial"),
            s("design.illustrator", "pencil.and.outline", "Illustrator", "Illustrator", "illustrator dersleri", "illustrator tutorial"),
            s("design.ui", "rectangle.3.group", "Arayüz tasarımı", "UI design", "figma ui ux dersleri", "figma ui design course"),
            s("design.video", "film", "Video kurgu", "Video editing", "video düzenleme dersleri premiere", "video editing tutorial"),
            s("design.blender", "cube.transparent", "3B ve Blender", "3D and Blender", "blender dersleri", "blender tutorial"),
            s("design.photo", "camera", "Fotoğrafçılık", "Photography", "fotoğrafçılık dersleri", "photography course"),
            s("design.cad", "ruler", "AutoCAD ve çizim", "AutoCAD and drafting", "autocad dersleri", "autocad tutorial"),
        ]),
        Topic(id: "health", icon: "figure.walk", color: 0x2F7D5B, tr: "Sağlık ve spor", en: "Health and fitness", all: [
            s("health.fitness", "dumbbell", "Egzersiz", "Exercise", "evde egzersiz nasıl yapılır", "home workout for beginners"),
            s("health.yoga", "figure.mind.and.body", "Yoga ve esneme", "Yoga and stretching", "yoga dersleri başlangıç", "yoga for beginners lesson"),
            s("health.nutrition", "carrot", "Beslenme", "Nutrition", "sağlıklı beslenme nasıl olmalı", "nutrition explained"),
            s("health.sleep", "bed.double", "Uyku", "Sleep", "uyku düzeni nasıl sağlanır", "sleep science explained"),
            s("health.mind", "heart.text.square", "Ruh sağlığı", "Mental health", "kaygı stres nasıl yönetilir psikoloji", "mental health explained"),
            s("health.firstaid", "cross.case", "İlk yardım", "First aid", "ilk yardım eğitimi", "first aid training course"),
        ]),
        Topic(id: "business", icon: "briefcase", color: 0x4C7A3F, tr: "Ekonomi ve iş", en: "Business and economics", all: [
            s("business.economics", "chart.xyaxis.line", "Ekonomi", "Economics", "iktisat dersleri", "economics course"),
            s("business.money", "banknote", "Finansal okuryazarlık", "Personal finance", "finansal okuryazarlık eğitimi", "personal finance course"),
            s("business.accounting", "list.bullet.rectangle", "Muhasebe", "Accounting", "muhasebe dersleri", "accounting course"),
            s("business.startup", "lightbulb", "Girişimcilik", "Entrepreneurship", "girişimcilik dersleri", "entrepreneurship course"),
            s("business.marketing", "megaphone", "Dijital pazarlama", "Digital marketing", "dijital pazarlama eğitimi", "digital marketing course"),
            s("business.project", "calendar", "Proje yönetimi", "Project management", "proje yönetimi eğitimi", "project management course"),
        ]),
        Topic(id: "music", icon: "pianokeys", color: 0xA0522D, tr: "Müzik", en: "Music", all: [
            s("music.guitar", "guitars", "Gitar", "Guitar", "gitar dersleri", "guitar lessons"),
            s("music.piano", "pianokeys", "Piyano", "Piano", "piyano dersleri", "piano lessons"),
            s("music.baglama", "music.note", "Bağlama", "", "bağlama dersleri", ""),
            s("music.violin", "music.quarternote.3", "Keman", "Violin", "keman dersleri", "violin lessons"),
            s("music.singing", "music.mic", "Şan", "Singing", "şan dersi ses eğitimi", "singing lessons"),
            s("music.theory", "music.note.list", "Müzik teorisi", "Music theory", "müzik teorisi nota dersleri", "music theory course"),
            s("music.production", "slider.vertical.3", "Müzik prodüksiyonu", "Music production", "fl studio dersleri", "music production tutorial"),
        ]),
        Topic(id: "ai", icon: "brain", color: 0x8A4FA3, tr: "Yapay zekâ ve veri", en: "AI and data", all: [
            s("ai.basics", "sparkles", "Yapay zekâ temelleri", "AI basics", "yapay zeka dersleri", "artificial intelligence course"),
            s("ai.ml", "circle.hexagongrid", "Makine öğrenmesi", "Machine learning", "makine öğrenmesi dersleri", "machine learning course"),
            s("ai.deep", "point.3.connected.trianglepath.dotted", "Derin öğrenme", "Deep learning", "derin öğrenme dersleri", "deep learning course"),
            s("ai.datascience", "chart.dots.scatter", "Veri bilimi", "Data science", "veri bilimi dersleri", "data science course"),
            s("ai.excel", "tablecells", "Excel", "Excel", "excel dersleri", "excel tutorial"),
            s("ai.powerbi", "chart.pie", "Power BI", "Power BI", "power bi dersleri", "power bi tutorial"),
        ]),
        Topic(id: "history", icon: "building.columns", color: 0x8C6A2F, tr: "Tarih ve toplum", en: "History and society", all: [
            s("history.ottoman", "crown", "Osmanlı tarihi", "Ottoman history", "osmanlı tarihi ders", "ottoman empire history lecture"),
            s("history.republic", "flag", "Cumhuriyet tarihi", "Modern history", "inkılap tarihi konu anlatımı", "modern history lecture"),
            s("history.world", "globe.europe.africa", "Dünya tarihi", "World history", "dünya tarihi dersi", "world history course"),
            s("history.geography", "map", "Coğrafya", "Geography", "coğrafya konu anlatımı", "geography lesson"),
            s("history.philosophy", "person.and.background.dotted", "Felsefe", "Philosophy", "felsefe dersleri", "philosophy course"),
            s("history.psychology", "brain.head.profile", "Psikoloji", "Psychology", "psikoloji dersleri", "psychology course"),
            s("history.sociology", "person.3", "Sosyoloji", "Sociology", "sosyoloji dersleri", "sociology course"),
            s("history.law", "scalemass", "Hukuk", "Law", "hukuk dersleri", "law lecture"),
        ]),
        Topic(id: "math", icon: "function", color: 0x3B6FB6, tr: "Matematik", en: "Mathematics", all: [
            s("math.basic", "plus.forwardslash.minus", "Temel matematik", "Arithmetic and pre-algebra", "temel matematik konu anlatımı", "pre algebra full course"),
            s("math.algebra", "x.squareroot", "Denklemler ve cebir", "Algebra", "denklemler konu anlatımı matematik", "algebra lessons"),
            s("math.functions", "point.topleft.down.to.point.bottomright.curvepath", "Fonksiyonlar", "Functions", "fonksiyonlar konu anlatımı", "functions math lesson"),
            s("math.geometry", "triangle", "Geometri", "Geometry", "geometri konu anlatımı", "geometry lessons"),
            s("math.trig", "angle", "Trigonometri", "Trigonometry", "trigonometri konu anlatımı", "trigonometry full course"),
            s("math.derivative", "chart.line.uptrend.xyaxis", "Türev", "Derivatives", "türev konu anlatımı", "derivatives calculus lesson"),
            s("math.integral", "sum", "İntegral", "Integrals", "integral konu anlatımı", "integrals calculus lesson"),
            s("math.stats", "chart.bar", "Olasılık ve istatistik", "Probability and statistics", "olasılık ve istatistik dersleri", "statistics full course"),
            s("math.linear", "square.grid.3x3", "Lineer cebir", "Linear algebra", "lineer cebir dersleri", "linear algebra course"),
        ]),
        Topic(id: "hobby", icon: "puzzlepiece", color: 0x6B5A9E, tr: "Hobi ve beceri", en: "Hobbies and skills", all: [
            s("hobby.drawing", "pencil.tip", "Çizim", "Drawing", "karakalem çizim dersleri", "drawing lessons"),
            s("hobby.painting", "paintbrush", "Resim ve boyama", "Painting", "suluboya dersleri", "watercolor painting tutorial"),
            s("hobby.chess", "checkerboard.rectangle", "Satranç", "Chess", "satranç dersleri", "chess lessons"),
            s("hobby.speech", "mic", "Diksiyon ve hitabet", "Public speaking", "diksiyon dersleri", "public speaking course"),
            s("hobby.driving", "steeringwheel", "Araba kullanmak", "Driving", "direksiyon dersi", "driving lesson"),
            s("hobby.productivity", "clock.badge.checkmark", "Verimlilik", "Productivity", "zaman yönetimi verimli çalışma teknikleri", "time management productivity explained"),
        ]),
        Topic(id: "engineering", icon: "gearshape.2", color: 0x56707F, tr: "Mühendislik", en: "Engineering", all: [
            s("engineering.electronics", "cpu", "Elektronik", "Electronics", "elektronik dersleri", "electronics course"),
            s("engineering.arduino", "memorychip", "Arduino ve robotik", "Arduino and robotics", "arduino dersleri", "arduino tutorial"),
            s("engineering.electric", "powerplug", "Elektrik", "Electrical", "elektrik tesisatı dersleri", "electrical engineering lecture"),
            s("engineering.mechanics", "wrench.and.screwdriver", "Makine", "Mechanical", "makine mühendisliği dersleri", "mechanical engineering lecture"),
            s("engineering.solid", "cube", "SolidWorks", "SolidWorks", "solidworks dersleri", "solidworks tutorial"),
            s("engineering.car", "car", "Otomotiv", "Automotive", "araba motoru nasıl çalışır", "how car engines work lesson"),
            s("engineering.network", "network", "Ağ sistemleri", "Networking", "network dersleri ccna", "networking course ccna"),
        ]),
        Topic(id: "exam", icon: "checklist", color: 0xB4572B, tr: "Sınavlar", en: "Exams", all: [
            s("exam.tyt", "1.circle", "TYT", "", "tyt konu anlatımı", ""),
            s("exam.ayt", "2.circle", "AYT", "", "ayt konu anlatımı", ""),
            s("exam.lgs", "3.circle", "LGS", "", "lgs konu anlatımı", ""),
            s("exam.kpss", "4.circle", "KPSS", "", "kpss konu anlatımı", ""),
            s("exam.ydt", "5.circle", "YDT ve YDS", "", "ydt yds dersleri", ""),
            s("exam.ales", "6.circle", "ALES ve DGS", "", "ales dgs konu anlatımı", ""),
            s("exam.sat", "1.circle", "", "SAT", "", "sat prep course"),
            s("exam.ielts", "2.circle", "IELTS", "IELTS", "ielts dersleri", "ielts lessons"),
            s("exam.toefl", "3.circle", "TOEFL", "TOEFL", "toefl dersleri", "toefl lessons"),
            s("exam.gcse", "4.circle", "", "GCSE", "", "gcse revision lesson"),
            s("exam.gre", "5.circle", "", "GRE", "", "gre prep course"),
        ]),
    ]
}
