import Foundation

/// 耳の形（絵を描くため）
enum EarKind: Int, Sendable { case none, round, pointy, long, antler, tiny, horn }
/// 口もとの形
enum SnoutKind: Int, Sendable { case beak, bill, nose, muzzle, flat }

/// 湯船に入る動物（図鑑。好みの温度の帯で分ける）
struct Animal: Identifiable, Sendable {
    let id: Int
    let ja: String
    let en: String
    /// 温度の帯（0 氷 〜 4 あつめ）
    let band: Int
    let pro: Bool
    /// 毛の色・顔の色・差し色（RGB 16 進）
    let fur: UInt32
    let face: UInt32
    let accent: UInt32
    let ears: EarKind
    let snout: SnoutKind
    /// 目のまわりの模様
    let mask: Bool
    let lineJa: String
    let lineEn: String

    var name: String { tr(ja, en) }
    var line: String { tr(lineJa, lineEn) }
}

enum Animals {
    /// 帯の温度（下限〜上限）
    static let bands: [ClosedRange<Int>] = [0...17, 18...29, 30...35, 36...40, 41...46]

    static func band(for temp: Int) -> Int {
        bands.firstIndex { $0.contains(temp) } ?? (temp < 0 ? 0 : bands.count - 1)
    }

    static func bandName(_ b: Int) -> String {
        switch b {
        case 0: tr("氷水", "Icy")
        case 1: tr("ひんやり", "Cool")
        case 2: tr("ぬるめ", "Lukewarm")
        case 3: tr("ほかほか", "Warm")
        default: tr("あつめ", "Hot")
        }
    }

    static let all: [Animal] = [
        // 氷水（〜17°）
        Animal(id: 0, ja: "ペンギン", en: "Penguin", band: 0, pro: false, fur: 0x2F3A45, face: 0xF4F1EA, accent: 0xF2A23A, ears: .none, snout: .beak, mask: false,
               lineJa: "冷たいのが いちばん。", lineEn: "The colder, the better."),
        Animal(id: 1, ja: "ホッキョクギツネ", en: "Arctic Fox", band: 0, pro: false, fur: 0xF1F0EC, face: 0xFFFFFF, accent: 0x3A3F45, ears: .pointy, snout: .muzzle, mask: false,
               lineJa: "しっぽで 顔を 温めるの。", lineEn: "I warm my face with my tail."),
        Animal(id: 2, ja: "ツノメドリ", en: "Puffin", band: 0, pro: false, fur: 0x2B2F36, face: 0xF5F2EC, accent: 0xEE7A3A, ears: .none, snout: .beak, mask: false,
               lineJa: "海の水と 同じくらいで。", lineEn: "Same as the sea, please."),
        Animal(id: 3, ja: "セイウチ", en: "Walrus", band: 0, pro: true, fur: 0xA87B62, face: 0xC79C83, accent: 0xF4EEE2, ears: .none, snout: .muzzle, mask: false,
               lineJa: "きばが くもるのは いや。", lineEn: "Don't fog up my tusks."),
        Animal(id: 4, ja: "ユキヒョウ", en: "Snow Leopard", band: 0, pro: true, fur: 0xE6E1D8, face: 0xF4F1EA, accent: 0x6B6A68, ears: .round, snout: .nose, mask: false,
               lineJa: "岩の上で 見はってから入る。", lineEn: "I check from the rocks first."),
        Animal(id: 5, ja: "アザラシの子", en: "Seal Pup", band: 0, pro: true, fur: 0xEDEBE6, face: 0xFAF8F4, accent: 0x3B3D42, ears: .none, snout: .muzzle, mask: false,
               lineJa: "ぷかぷか、ひえひえ。", lineEn: "Float, chill, repeat."),
        // ひんやり（18〜29°）
        Animal(id: 6, ja: "シロクマ", en: "Polar Bear", band: 1, pro: false, fur: 0xF2EFE7, face: 0xFAF8F2, accent: 0x2E3134, ears: .round, snout: .muzzle, mask: false,
               lineJa: "あつすぎると 帰るよ。", lineEn: "Too hot and I'm gone."),
        Animal(id: 7, ja: "トナカイ", en: "Reindeer", band: 1, pro: false, fur: 0x9C7457, face: 0xC9A88C, accent: 0x5E4433, ears: .antler, snout: .nose, mask: false,
               lineJa: "ソリのあとは ひんやり湯。", lineEn: "A cool soak after the sleigh."),
        Animal(id: 8, ja: "シロフクロウ", en: "Snowy Owl", band: 1, pro: false, fur: 0xF3F1EA, face: 0xFFFFFF, accent: 0xE5B53A, ears: .tiny, snout: .beak, mask: false,
               lineJa: "羽が ぬれすぎない くらいで。", lineEn: "Not too wet for my feathers."),
        Animal(id: 9, ja: "ジャコウウシ", en: "Musk Ox", band: 1, pro: true, fur: 0x5B4436, face: 0x7A5E4C, accent: 0xD9CDB8, ears: .horn, snout: .muzzle, mask: false,
               lineJa: "毛が長いから ぬるくていい。", lineEn: "My coat is thick. Keep it cool."),
        Animal(id: 10, ja: "ユキウサギ", en: "Snow Hare", band: 1, pro: true, fur: 0xF4F2EE, face: 0xFFFFFF, accent: 0x2E2E2E, ears: .long, snout: .nose, mask: false,
               lineJa: "耳の先だけ 出しておく。", lineEn: "Just my ear tips stay out."),
        Animal(id: 11, ja: "オコジョ", en: "Stoat", band: 1, pro: true, fur: 0xF5F2EA, face: 0xFFFFFF, accent: 0x2A2A2A, ears: .tiny, snout: .nose, mask: false,
               lineJa: "すばやく入って すばやく出る。", lineEn: "In quick, out quick."),
        // ぬるめ（30〜35°）
        Animal(id: 12, ja: "カワウソ", en: "Otter", band: 2, pro: false, fur: 0x8A6248, face: 0xC9A58A, accent: 0x3E2C22, ears: .tiny, snout: .muzzle, mask: false,
               lineJa: "石を ひとつ 持ってきた。", lineEn: "I brought a pebble."),
        Animal(id: 13, ja: "アヒル", en: "Duck", band: 2, pro: false, fur: 0xF6E9B8, face: 0xFBF3D2, accent: 0xEE9A3A, ears: .none, snout: .bill, mask: false,
               lineJa: "ぬるめで 長く浮きたい。", lineEn: "Lukewarm, long float."),
        Animal(id: 14, ja: "ビーバー", en: "Beaver", band: 2, pro: false, fur: 0x7A5039, face: 0xA67A5C, accent: 0xF4EAD8, ears: .tiny, snout: .muzzle, mask: false,
               lineJa: "この湯船、いい木だね。", lineEn: "Nice wood on this tub."),
        Animal(id: 15, ja: "ラッコ", en: "Sea Otter", band: 2, pro: true, fur: 0x6E5446, face: 0xD8C6B4, accent: 0x3A2A22, ears: .tiny, snout: .muzzle, mask: false,
               lineJa: "手を つないで 入ろう。", lineEn: "Let's hold hands in."),
        Animal(id: 16, ja: "カエル", en: "Frog", band: 2, pro: true, fur: 0x8DB87A, face: 0xC6DDB0, accent: 0x3F5A32, ears: .none, snout: .flat, mask: false,
               lineJa: "冬眠の前に ひとっぷろ。", lineEn: "One soak before I hibernate."),
        Animal(id: 17, ja: "カモノハシ", en: "Platypus", band: 2, pro: true, fur: 0x7B5A45, face: 0x9C7A62, accent: 0x3B3533, ears: .none, snout: .bill, mask: false,
               lineJa: "くちばしで 温度を はかる。", lineEn: "My bill reads the temperature."),
        // ほかほか（36〜40°）
        Animal(id: 18, ja: "カピバラ", en: "Capybara", band: 3, pro: false, fur: 0xA97C55, face: 0xC29872, accent: 0x5A3F2C, ears: .tiny, snout: .flat, mask: false,
               lineJa: "目を 閉じて 待ってる。", lineEn: "Eyes closed, waiting."),
        Animal(id: 19, ja: "レッサーパンダ", en: "Red Panda", band: 3, pro: false, fur: 0xC2643A, face: 0xF4EDE4, accent: 0x5A2C1E, ears: .pointy, snout: .nose, mask: true,
               lineJa: "しっぽは 外に 干しておく。", lineEn: "Tail stays out to dry."),
        Animal(id: 20, ja: "ハリネズミ", en: "Hedgehog", band: 3, pro: false, fur: 0x8E7462, face: 0xEBD9C4, accent: 0x3A2E26, ears: .tiny, snout: .nose, mask: false,
               lineJa: "とげが ふにゃっとなる温度で。", lineEn: "Warm enough to soften my spines."),
        Animal(id: 21, ja: "ヒツジ", en: "Sheep", band: 3, pro: true, fur: 0xF3EEE4, face: 0x5B4A40, accent: 0x2E2622, ears: .long, snout: .flat, mask: false,
               lineJa: "毛が ふくらんで 浮いちゃう。", lineEn: "My wool makes me float."),
        Animal(id: 22, ja: "コアラ", en: "Koala", band: 3, pro: true, fur: 0x9EA3A6, face: 0xC6CACC, accent: 0x2E3235, ears: .round, snout: .nose, mask: false,
               lineJa: "ユーカリの においが いい。", lineEn: "Smells like eucalyptus."),
        Animal(id: 23, ja: "アルパカ", en: "Alpaca", band: 3, pro: true, fur: 0xEBDCC6, face: 0xF5ECDD, accent: 0x6B5646, ears: .long, snout: .muzzle, mask: false,
               lineJa: "首まで つかるのが 夢。", lineEn: "Neck-deep is the dream."),
        // あつめ（41〜46°）
        Animal(id: 24, ja: "ニホンザル", en: "Snow Monkey", band: 4, pro: false, fur: 0xA9958A, face: 0xE59A8C, accent: 0x6E5A50, ears: .tiny, snout: .flat, mask: false,
               lineJa: "あつめが いちばん。", lineEn: "Hot is best."),
        Animal(id: 25, ja: "タヌキ", en: "Tanuki", band: 4, pro: false, fur: 0x8C7258, face: 0xD9C6AE, accent: 0x2E2620, ears: .round, snout: .muzzle, mask: true,
               lineJa: "化けるのは お湯のあと。", lineEn: "Tricks after the bath."),
        Animal(id: 26, ja: "クマ", en: "Brown Bear", band: 4, pro: false, fur: 0x7A5440, face: 0xA9805F, accent: 0x2E2018, ears: .round, snout: .muzzle, mask: false,
               lineJa: "冬眠の前に あったまる。", lineEn: "Warming up before winter sleep."),
        Animal(id: 27, ja: "キツネ", en: "Red Fox", band: 4, pro: false, fur: 0xD8783E, face: 0xF6EEE4, accent: 0x3A2A22, ears: .pointy, snout: .muzzle, mask: false,
               lineJa: "しっぽの先まで ぽかぽかに。", lineEn: "Warm to the tip of my tail."),
        Animal(id: 28, ja: "カバ", en: "Hippo", band: 4, pro: true, fur: 0x9D8C9C, face: 0xC9A9B4, accent: 0x5A4A58, ears: .tiny, snout: .flat, mask: false,
               lineJa: "湯船、もうひとまわり 大きく。", lineEn: "A bigger tub next time?"),
        Animal(id: 29, ja: "ブタ", en: "Pig", band: 4, pro: true, fur: 0xF0B9B0, face: 0xF6CFC8, accent: 0xC9837A, ears: .pointy, snout: .flat, mask: false,
               lineJa: "ほっぺまで ピンクになる。", lineEn: "Pink right up to my cheeks."),
        Animal(id: 30, ja: "アライグマ", en: "Raccoon", band: 4, pro: true, fur: 0x8E8A86, face: 0xE8E4DE, accent: 0x2C2A28, ears: .pointy, snout: .muzzle, mask: true,
               lineJa: "まず 手を 洗わせて。", lineEn: "Let me wash my paws first."),
        Animal(id: 31, ja: "パンダ", en: "Panda", band: 4, pro: true, fur: 0xF4F2EE, face: 0xFFFFFF, accent: 0x2B2B2B, ears: .round, snout: .muzzle, mask: true,
               lineJa: "竹の湯船は ないの？", lineEn: "No bamboo tub?"),
    ]

    static var freeCount: Int { all.filter { !$0.pro }.count }

    /// 温度から動物を選ぶ（同じ面で同じ動物が並ばないように）
    static func pick(for temp: Int, pro: Bool, rng: inout SeededRandom, avoiding: [Int] = []) -> Int {
        let b = band(for: temp)
        var list = all.filter { $0.band == b && (pro || !$0.pro) }.map(\.id)
        let rest = list.filter { !avoiding.contains($0) }
        if !rest.isEmpty { list = rest }
        return list[rng.int(list.count)]
    }
}

/// 練習の山（Pro は 4 つ）。源泉と沢の温度の幅と、木の数が変わる
struct Mountain: Identifiable, Sendable {
    let id: Int
    let ja: String
    let en: String
    let pro: Bool
    let hotTemps: [Int]
    let coldTemps: [Int]
    let extraTrees: Int
    var name: String { tr(ja, en) }

    static let all: [Mountain] = [
        Mountain(id: 0, ja: "雪山", en: "Snow Peak", pro: false, hotTemps: Rules.hotTemps, coldTemps: Rules.coldTemps, extraTrees: 0),
        Mountain(id: 1, ja: "火山", en: "Volcano", pro: true, hotTemps: [78, 82, 86, 90, 94, 98], coldTemps: [8, 12, 16, 20], extraTrees: 0),
        Mountain(id: 2, ja: "氷河", en: "Glacier", pro: true, hotTemps: [56, 60, 64, 68, 72], coldTemps: [1, 2, 3, 4, 6], extraTrees: 0),
        Mountain(id: 3, ja: "森", en: "Forest", pro: true, hotTemps: [62, 68, 74, 80, 86], coldTemps: [6, 9, 12, 15], extraTrees: 2),
    ]
}
