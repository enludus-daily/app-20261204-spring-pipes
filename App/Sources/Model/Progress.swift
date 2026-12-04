import Foundation

/// 日付の鍵（端末の暦で yyyy-MM-dd）
enum Days {
    static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func offset(_ date: Date, days: Int, calendar: Calendar = .current) -> String {
        key(calendar.date(byAdding: .day, value: days, to: date) ?? date, calendar: calendar)
    }
}

/// 湯船の今のようす
enum TubState: Equatable, Codable, Sendable {
    /// まだ待っている（湯が来ない・合わない）
    case waiting
    /// 入った（星 1〜3）
    case bathing(Int)
    /// 帰った（熱すぎ・冷たすぎ、または最後まで合わなかった）
    case left

    var done: Bool { self != .waiting }
    var stars: Int { if case .bathing(let s) = self { s } else { 0 } }
}

/// 1 面の結果
struct PuzzleResult: Codable, Hashable, Sendable {
    var level: Int
    var stars: Int
    var maxStars: Int
    var bathed: [Int]
    var left: Int
    var flowsUsed: Int
}

/// 1 日の記録
struct DayRecord: Codable, Hashable, Sendable {
    var results: [PuzzleResult] = []
    var hintsUsed = 0

    var played: Int { results.count }
    var done: Bool { played >= Rules.puzzlesPerDay }
    var stars: Int { results.map(\.stars).reduce(0, +) }
    var maxStars: Int { results.map(\.maxStars).reduce(0, +) }
    var left: Int { results.map(\.left).reduce(0, +) }
}

/// 1 日に使える道具
enum DailyTools {
    /// ヒント（答えの管を 1 つ置く・回す）
    static let hints = 3
}

/// 保存するもの（端末の中だけ。UserDefaults に JSON で。保存は 1 面ごと）
struct SaveData: Codable, Equatable, Sendable {
    var tutorialDone = false
    var streak = 0
    var bestStreak = 0
    /// 最後に 5 面を終えた日
    var lastDaily: String?
    var days: [String: DayRecord] = [:]
    /// 動物ごとの入った回数（図鑑）
    var met: [Int: Int] = [:]
    var bathsTotal = 0
    var perfectTotal = 0
    var practiceTotal = 0
    var leftTotal = 0

    var discovered: Int { met.count }
    var starsTotal: Int { days.values.map(\.stars).reduce(0, +) }

    /// 動物のなかよし度（1・3・6 回で 1・2・3）
    func friendship(_ animal: Int) -> Int {
        let n = met[animal] ?? 0
        return n >= 6 ? 3 : (n >= 3 ? 2 : (n >= 1 ? 1 : 0))
    }

    /// 入った動物を記録する（毎日の面でも練習でも）
    mutating func recordBaths(_ animals: [Int], perfect: Int, left: Int) {
        for a in animals { met[a, default: 0] += 1 }
        bathsTotal += animals.count
        perfectTotal += perfect
        leftTotal += left
    }

    /// 毎日の面を 1 つ終えた
    mutating func finishDaily(day: String, yesterday: String, result: PuzzleResult) {
        var rec = days[day] ?? DayRecord()
        guard !rec.done else { return }
        rec.results.append(result)
        days[day] = rec
        if rec.done && lastDaily != day {
            streak = lastDaily == yesterday ? streak + 1 : 1
            bestStreak = max(bestStreak, streak)
            lastDaily = day
        }
    }

    /// 過去の日（Pro）は記録だけ。続けた日数には数えない
    mutating func finishPast(day: String, result: PuzzleResult) {
        var rec = days[day] ?? DayRecord()
        guard !rec.done else { return }
        rec.results.append(result)
        days[day] = rec
    }

    /// 起動したとき：昨日も今日も終えていなければ、続けた日数を 0 にする
    mutating func refreshStreak(today: String, yesterday: String) {
        if let last = lastDaily, last != today, last != yesterday { streak = 0 }
    }

    mutating func useHint(day: String) {
        var rec = days[day] ?? DayRecord()
        rec.hintsUsed += 1
        days[day] = rec
    }

    static let key = "save.v1"

    static func load(_ defaults: UserDefaults = .standard) -> SaveData {
        guard let data = defaults.data(forKey: key), let s = try? JSONDecoder().decode(SaveData.self, from: data) else { return SaveData() }
        return s
    }

    func store(_ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }
}

/// 遊んでいる面の盤（画面から切り離す。置く・回す・外す・流す）
struct Board: Equatable, Sendable {
    let puzzle: Puzzle
    /// 置いた管（はじめからの管も含む）
    var pieces: [Int: Piece]
    var tubs: [TubState]
    var flowsLeft: Int
    /// 最後に流したときの湯船ごとの温度
    var lastTemps: [Int?]
    /// 流したあと、管を変えていない（湯が管に入ったまま）
    var filled = false

    init(_ p: Puzzle) {
        puzzle = p
        pieces = p.fixed
        tubs = Array(repeating: .waiting, count: p.tubs.count)
        flowsLeft = Rules.flows
        lastTemps = Array(repeating: nil, count: p.tubs.count)
    }

    var masks: [Int: Int] { pieces.mapValues(\.mask) }

    /// 棚に残っている管の数
    func shelfLeft(_ kind: PieceKind) -> Int {
        let total = puzzle.shelf.filter { $0 == kind }.count
        let used = pieces.values.filter { !$0.fixed && $0.kind == kind }.count
        return total - used
    }

    var finished: Bool { tubs.allSatisfy(\.done) }

    func canPlace(_ kind: PieceKind, at cell: Int) -> Bool {
        puzzle.isOpenSnow(cell) && pieces[cell] == nil && shelfLeft(kind) > 0
    }

    @discardableResult
    mutating func place(_ kind: PieceKind, at cell: Int, rotation: Int = 0) -> Bool {
        guard canPlace(kind, at: cell) else { return false }
        pieces[cell] = Piece(kind: kind, rotation: rotation, fixed: false)
        filled = false
        return true
    }

    @discardableResult
    mutating func rotate(_ cell: Int) -> Bool {
        guard var p = pieces[cell] else { return false }
        // まっすぐの管は 2 通りしかない
        p.rotation = (p.rotation + 1) % (p.kind == .straight ? 2 : 4)
        pieces[cell] = p
        filled = false
        return true
    }

    @discardableResult
    mutating func remove(_ cell: Int) -> Bool {
        guard let p = pieces[cell], !p.fixed else { return false }
        pieces[cell] = nil
        filled = false
        return true
    }

    /// 湯船ごとの今の読み（流す前の見込みにも使う）
    var readings: [TubReading] { Flow.readings(puzzle, masks: masks) }

    /// 流す：入る・帰る・待つを決める。戻り値は湯船ごとの温度
    @discardableResult
    mutating func flow() -> [Int?] {
        guard flowsLeft > 0, !finished else { return lastTemps }
        flowsLeft -= 1
        let temps = Flow.temps(puzzle, masks: masks)
        lastTemps = temps
        filled = true
        for i in tubs.indices where tubs[i] == .waiting {
            guard let t = temps[i] else { continue }
            let diff = t - puzzle.tubs[i].target
            if abs(diff) <= Rules.good {
                tubs[i] = .bathing(Rules.stars(diff))
            } else if abs(diff) > Rules.leave {
                tubs[i] = .left
            }
        }
        // 流せる回数を使いきったら、待っていた動物は帰る
        if flowsLeft == 0 {
            for i in tubs.indices where tubs[i] == .waiting { tubs[i] = .left }
        }
        return temps
    }

    var stars: Int { tubs.map(\.stars).reduce(0, +) }
    var maxStars: Int { tubs.count * 3 }

    /// 答えに近づける 1 手（置く・回す）。なければ nil
    func hint() -> HintMove? {
        let sol = puzzle.solution
        // まず向きの違う管を回す
        for c in sol.keys.sorted() {
            if let p = pieces[c], let want = sol[c], p.mask != want, p.kind == PieceKind.of(mask: want) {
                return .rotate(c)
            }
        }
        // 違う形・答えにない場所の、自分で置いた管を外す
        for c in pieces.keys.sorted() {
            guard let p = pieces[c], !p.fixed else { continue }
            if let want = sol[c], p.kind == PieceKind.of(mask: want) { continue }
            return .remove(c)
        }
        for c in sol.keys.sorted() where pieces[c] == nil {
            guard let want = sol[c], let kind = PieceKind.of(mask: want), let r = kind.rotation(for: want) else { continue }
            if shelfLeft(kind) > 0 { return .place(c, kind, r) }
        }
        return nil
    }

    @discardableResult
    mutating func apply(_ h: HintMove) -> Bool {
        switch h {
        case .rotate(let c):
            guard var p = pieces[c], let want = puzzle.solution[c], let r = p.kind.rotation(for: want) else { return false }
            p.rotation = r
            pieces[c] = p
            filled = false
            return true
        case .remove(let c):
            return remove(c)
        case .place(let c, let k, let r):
            return place(k, at: c, rotation: r)
        }
    }
}

enum HintMove: Equatable, Sendable {
    case rotate(Int)
    case remove(Int)
    case place(Int, PieceKind, Int)

    var cell: Int {
        switch self {
        case .rotate(let c), .remove(let c), .place(let c, _, _): c
        }
    }
}
