import Foundation
import Observation
import SwiftUI

enum Screen: Hashable { case home, play }

enum SheetKind: String, Identifiable {
    case result, book, days, settings, paywall, howto, practice
    var id: String { rawValue }
}

/// いま遊んでいる面の種類
enum SessionKind: Hashable {
    /// 毎日の面（日の鍵、何面目か）
    case daily(String, Int)
    /// 過去の日（Pro。記録には残すが、続けた日数には数えない）
    case past(String, Int)
    /// 練習（Pro。山を選んでいくらでも）
    case practice(Int)

    var countsForDay: Bool { if case .daily = self { true } else { false } }
    var level: Int {
        switch self {
        case .daily(_, let l), .past(_, let l): l
        case .practice: 3
        }
    }
}

/// 面の結果（結果のシート）
struct Summary: Equatable {
    var kind: SessionKind
    var tubs: [Tub]
    var states: [TubState]
    var temps: [Int?]
    var stars: Int
    var maxStars: Int
    var newAnimals: [Int]
    var dayDone: Bool
    var streak: Int
}

@MainActor
@Observable
final class AppModel {
    // MARK: 保存
    let persists: Bool
    var save: SaveData { didSet { if persists && !holdSave { save.store() } } }
    @ObservationIgnored private var holdSave = false
    var onboarded: Bool { didSet { if persists { UserDefaults.standard.set(onboarded, forKey: "onboarded") } } }
    var soundOn: Bool { didSet { if persists { UserDefaults.standard.set(soundOn, forKey: "soundOn") } } }
    var hapticsOn: Bool { didSet { if persists { UserDefaults.standard.set(hapticsOn, forKey: "hapticsOn") } } }
    /// Pro：流す前から湯船の温度計に見込みの温度を出す
    var liveThermo: Bool { didSet { if persists { UserDefaults.standard.set(liveThermo, forKey: "liveThermo") } } }

    // MARK: 画面
    var screen: Screen = .home
    var activeSheet: SheetKind?
    var onboardingPage = 0
    var bookBand = 0
    var now: Date
    let calendar = Calendar.current
    /// 撮影の静止画（動きを止める）
    var still = false
    var reduceMotion = false
    var uiTest = false

    // MARK: 課金
    let purchases: PurchaseStore
    var forcePro = false
    var isPro: Bool { forcePro || purchases.entitlements.isPro }
    static let bundleID = Bundle.main.bundleIdentifier ?? "com.enludus.daily.027"
    static let proID = ProductID.pro(bundleID: bundleID)

    // MARK: 遊び
    var session: SessionKind = .practice(0)
    var board: Board
    var history: [[Int: Piece]] = []
    var selected: PieceKind?
    var banner: String?
    /// 湯が管を流れる動き（流した時刻）
    var flowStart: Date?
    var shakeCell: Int?
    var hintCell: Int?
    var summary: Summary?
    var practiceMountain = 0
    var practiceCount = 0

    // MARK: 手応え（数が変わると振動・音）
    var pressTick = 0
    var placeTick = 0
    var rotateTick = 0
    var flowTick = 0
    var bathTick = 0
    var leaveTick = 0
    var wrongTick = 0
    var clearTick = 0

    init(persists: Bool = true, now: Date = Date()) {
        self.persists = persists
        self.now = now
        let d = UserDefaults.standard
        save = persists ? SaveData.load() : SaveData()
        onboarded = persists ? d.bool(forKey: "onboarded") : false
        soundOn = persists ? (d.object(forKey: "soundOn") as? Bool ?? true) : true
        hapticsOn = persists ? (d.object(forKey: "hapticsOn") as? Bool ?? true) : true
        liveThermo = persists ? (d.object(forKey: "liveThermo") as? Bool ?? true) : true
        purchases = PurchaseStore(productIDs: [Self.proID], proProductIDs: [Self.proID])
        board = Board(Generator.make(seed: 1, level: 0) ?? AppModel.emptyPuzzle)
        if persists { save.refreshStreak(today: today, yesterday: yesterday) }
    }

    static let emptyPuzzle = Puzzle(seed: 0, level: 0, sources: [], tubs: [], rocks: [], solution: [:], fixed: [:], shelf: [], attempts: 0)

    var today: String { Days.key(now, calendar: calendar) }
    var yesterday: String { Days.offset(now, days: -1, calendar: calendar) }
    var todayRecord: DayRecord { save.days[today] ?? DayRecord() }
    var puzzle: Puzzle { board.puzzle }

    /// 温度計に見込みを出すか（Pro の練習と、Pro で設定がオンのとき）
    var showsLiveTemps: Bool {
        if case .practice = session { return true }
        return isPro && liveThermo
    }

    private var hintDay: String {
        switch session {
        case .daily(let d, _), .past(let d, _): d
        case .practice: today
        }
    }
    var hintsLeft: Int {
        if uiTest { return 99 }
        if case .practice = session { return 99 }
        return max(0, DailyTools.hints - (save.days[hintDay]?.hintsUsed ?? 0))
    }

    // MARK: 始める

    /// 作った面（日と何面目かごと。毎回作り直さない）
    @ObservationIgnored private var puzzleCache: [String: Puzzle] = [:]

    func puzzle(day: String, level: Int) -> Puzzle {
        let key = day + "#\(level)"
        if let p = puzzleCache[key] { return p }
        let p = DayPlan.puzzle(day: day, level: level) ?? AppModel.emptyPuzzle
        puzzleCache[key] = p
        return p
    }

    /// 今日の level 面目（はじめての人の 1 面目は、手で作った短い面）
    func dailyPuzzle(_ level: Int) -> Puzzle {
        if level == 0 && !save.tutorialDone && (save.days[today]?.played ?? 0) == 0 { return DayPlan.tutorial }
        return puzzle(day: today, level: level)
    }

    func startDaily() {
        pressTick += 1
        let rec = todayRecord
        if rec.done {
            if isPro { activeSheet = .practice } else { activeSheet = .paywall }
            return
        }
        begin(.daily(today, rec.played), puzzle: dailyPuzzle(rec.played))
    }

    func startPast(_ day: String) {
        guard isPro else { activeSheet = .paywall; return }
        let played = save.days[day]?.played ?? 0
        let level = played >= Rules.puzzlesPerDay ? 0 : played
        activeSheet = nil
        begin(.past(day, level), puzzle: puzzle(day: day, level: level))
    }

    func startPractice(_ mountain: Int) {
        guard isPro else { activeSheet = .paywall; return }
        pressTick += 1
        practiceMountain = mountain
        practiceCount += 1
        let seed = UInt64(save.practiceTotal + practiceCount) &* 2_654_435_761 &+ UInt64(now.timeIntervalSince1970) &+ UInt64(mountain)
        let level = [3, 3, 4, 4, 2][Int(seed % 5)]
        let p = Generator.make(seed: seed, level: level, pro: true, mountain: Mountain.all[mountain]) ?? puzzle(day: today, level: 3)
        activeSheet = nil
        begin(.practice(mountain), puzzle: p)
    }

    func begin(_ kind: SessionKind, puzzle p: Puzzle) {
        session = kind
        board = Board(p)
        history = []
        selected = p.shelf.first
        flowStart = nil
        hintCell = nil
        summary = nil
        banner = firstBanner
        screen = .play
    }

    private var firstBanner: String? {
        if !save.tutorialDone {
            return tr("棚の管を選んで、雪の上のマスをタップ。置いた管はタップで回る", "Pick a pipe below, then tap the snow. Tap a pipe to turn it")
        }
        return nil
    }

    // MARK: 操作

    func select(_ kind: PieceKind) {
        guard board.shelfLeft(kind) > 0 else {
            wrongTick += 1
            banner = tr("この管は もう棚にありません", "No more of this pipe on the shelf")
            return
        }
        pressTick += 1
        selected = kind
        Sound.play(.tap, on: soundOn)
    }

    func tapCell(_ cell: Int) {
        guard !board.finished else { return }
        if board.pieces[cell] != nil {
            history.append(board.pieces)
            board.rotate(cell)
            rotateTick += 1
            Sound.play(.turn, on: soundOn)
            afterChange()
            return
        }
        guard puzzle.isOpenSnow(cell) else {
            shake(cell)
            return
        }
        guard let kind = selected, board.shelfLeft(kind) > 0 else {
            shake(cell)
            banner = tr("下の棚から、置く管を選んでください", "Choose a pipe from the shelf below first")
            return
        }
        drop(kind, at: cell)
    }

    /// 棚から置く（タップでもドラッグでも）
    func drop(_ kind: PieceKind, at cell: Int) {
        guard board.canPlace(kind, at: cell) else {
            shake(cell)
            return
        }
        history.append(board.pieces)
        board.place(kind, at: cell)
        placeTick += 1
        Sound.play(.clink, on: soundOn)
        if board.shelfLeft(kind) == 0 {
            selected = PieceKind.allCases.first { board.shelfLeft($0) > 0 }
        }
        afterChange()
    }

    /// 自分で置いた管を棚に戻す（長押し）
    func lift(_ cell: Int) {
        guard let p = board.pieces[cell], !p.fixed else {
            shake(cell)
            banner = tr("木の輪の管は、回せますが動かせません", "Pipes with wooden rings turn but can't move")
            return
        }
        history.append(board.pieces)
        board.remove(cell)
        pressTick += 1
        Sound.play(.tap, on: soundOn)
        afterChange()
    }

    private func afterChange() {
        hintCell = nil
        if !save.tutorialDone {
            let fed = board.readings.contains { $0.temp != nil }
            banner = fed
                ? tr("湯船につながった！ 温度が合いそうなら「流す」", "Connected! Tap Pour when the mix looks right")
                : tr("源泉（湯）と沢（水）を、湯船の口までつなごう", "Link the hot spring and the stream to the tub")
        } else {
            banner = nil
        }
    }

    private func shake(_ cell: Int) {
        wrongTick += 1
        shakeCell = cell
        Sound.play(.thud, on: soundOn)
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(420))
            self?.shakeCell = nil
        }
    }

    func undo() {
        guard let last = history.popLast() else { return }
        pressTick += 1
        board.pieces = last
        board.filled = false
        Sound.play(.tap, on: soundOn)
        afterChange()
    }

    func resetBoard() {
        guard board.pieces != puzzle.fixed else { return }
        history.append(board.pieces)
        board.pieces = puzzle.fixed
        board.filled = false
        pressTick += 1
        Sound.play(.tap, on: soundOn)
        afterChange()
    }

    func hint() {
        guard hintsLeft > 0 else {
            wrongTick += 1
            banner = tr("今日のヒントは使いきりました", "No hints left today")
            return
        }
        guard let h = board.hint() else {
            banner = tr("管は答えのとおりです。流してみよう", "Pipes match the answer. Try pouring")
            return
        }
        history.append(board.pieces)
        board.apply(h)
        hintCell = h.cell
        if case .practice = session {} else if !uiTest { save.useHint(day: hintDay) }
        placeTick += 1
        Sound.play(.clink, on: soundOn)
        banner = trf("ヒント：光ったマスを直しました（今日あと %d 回）", "Hint: fixed the glowing tile (%d left today)", hintsLeft)
    }

    /// 流す
    func pour() {
        guard board.flowsLeft > 0, !board.finished else { return }
        let before = board.tubs
        let temps = board.flow()
        flowTick += 1
        flowStart = (still || reduceMotion || uiTest) ? nil : Date()
        Sound.play(.flow, on: soundOn)
        let newlyIn = board.tubs.indices.filter { !before[$0].done && board.tubs[$0].stars > 0 }
        let newlyLeft = board.tubs.indices.filter { !before[$0].done && board.tubs[$0] == .left }
        let delay = (still || reduceMotion || uiTest) ? 0 : 900
        Task { [weak self] in
            if delay > 0 { try? await Task.sleep(for: .milliseconds(delay)) }
            guard let self else { return }
            if !newlyIn.isEmpty {
                self.bathTick += 1
                Sound.play(.splash, on: self.soundOn)
            }
            if !newlyLeft.isEmpty {
                self.leaveTick += 1
                if newlyIn.isEmpty { Sound.play(.leave, on: self.soundOn) }
            }
            self.banner = self.flowBanner(temps)
            if self.board.finished {
                if delay > 0 { try? await Task.sleep(for: .milliseconds(700)) }
                self.finish()
            }
        }
    }

    private func flowBanner(_ temps: [Int?]) -> String? {
        if board.finished { return nil }
        var notes: [String] = []
        for (i, t) in puzzle.tubs.enumerated() where board.tubs[i] == .waiting {
            let name = Animals.all[t.animal].name
            if let v = temps[i] {
                notes.append(v > t.target
                    ? trf("%@ は あつい（%d°）", "%@: too hot (%d°)", name, v)
                    : trf("%@ は ぬるい（%d°）", "%@: too cool (%d°)", name, v))
            } else {
                notes.append(trf("%@ に 湯が来ない", "%@: no water yet", name))
            }
        }
        return notes.joined(separator: tr("・", " · "))
    }

    func finish() {
        let bathed = puzzle.tubs.indices.filter { board.tubs[$0].stars > 0 }.map { puzzle.tubs[$0].animal }
        let fresh = bathed.filter { save.met[$0] == nil }
        let perfect = board.tubs.filter { $0.stars == 3 }.count
        let left = board.tubs.filter { $0 == .left }.count
        let result = PuzzleResult(level: session.level, stars: board.stars, maxStars: board.maxStars, bathed: bathed, left: left, flowsUsed: Rules.flows - board.flowsLeft)
        var s = save
        s.recordBaths(bathed, perfect: perfect, left: left)
        s.tutorialDone = true
        var dayDone = false
        switch session {
        case .daily(let d, _):
            s.finishDaily(day: d, yesterday: yesterday, result: result)
            dayDone = s.days[d]?.done ?? false
        case .past(let d, _):
            s.finishPast(day: d, result: result)
            dayDone = s.days[d]?.done ?? false
        case .practice:
            s.practiceTotal += 1
        }
        if !still { save = s }
        if bathed.isEmpty { Sound.play(.leave, on: soundOn) } else { clearTick += 1; Sound.play(.clear, on: soundOn) }
        summary = Summary(kind: session, tubs: puzzle.tubs, states: board.tubs, temps: board.lastTemps, stars: board.stars, maxStars: board.maxStars,
                          newAnimals: fresh, dayDone: dayDone, streak: s.streak)
        activeSheet = .result
    }

    /// 結果のあと、次の面へ
    func next() {
        guard let summary else { activeSheet = nil; return }
        activeSheet = nil
        self.summary = nil
        // シートが閉じきってから次の面を出す（閉じかけのシートの下で、ボタンが押せない間をなくす）
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            self?.continueAfter(summary)
        }
    }

    private func continueAfter(_ summary: Summary) {
        switch summary.kind {
        case .daily:
            if todayRecord.done { screen = .home } else { startDaily() }
        case .past(let d, _):
            let played = save.days[d]?.played ?? 0
            if played >= Rules.puzzlesPerDay { screen = .home } else { begin(.past(d, played), puzzle: puzzle(day: d, level: played)) }
        case .practice(let m):
            startPractice(m)
        }
    }

    func resultClosed() {
        summary = nil
        screen = .home
    }

    func quit() {
        pressTick += 1
        screen = .home
        banner = nil
        flowStart = nil
    }

    func refreshDay() {
        now = Date()
        save.refreshStreak(today: today, yesterday: yesterday)
    }

    func syncPro() {
        if !isPro, case .practice = session, screen == .play { screen = .home }
    }

    func finishOnboarding() {
        pressTick += 1
        onboarded = true
    }

    /// 過去 30 日（今日を除く）
    var pastDays: [String] {
        (1...30).map { Days.offset(now, days: -$0, calendar: calendar) }
    }
}
