import SwiftUI
import UIKit

@main
struct WarmPipesApp: App {
    private let model = Launch.shared

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
        }
    }
}

struct RootView: View {
    let model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var model = model
        ZStack {
            if !model.onboarded {
                OnboardingView().transition(.opacity)
            } else if model.screen == .play {
                PlayView().transition(.opacity)
            } else {
                HomeView().transition(.opacity)
            }
        }
        // シートが出ている間は、下の画面を読み上げ・UI テストの対象から外す
        .accessibilityHidden(model.activeSheet != nil)
        .animation(Launch.isFreshUITest ? nil : .easeOut(duration: 0.25), value: model.screen)
        .transaction { t in
            if Launch.isFreshUITest {
                t.disablesAnimations = true
                t.animation = nil
            }
        }
        .environment(model)
        // 昼の雪山を自前で描くので、ライトに固定する
        .preferredColorScheme(.light)
        .sheet(item: $model.activeSheet, onDismiss: {
            if model.summary != nil && model.activeSheet == nil { model.resultClosed() }
        }) { sheet in
            SheetContent(sheet: sheet)
                .environment(model)
                .environment(\.locale, Lang.locale)
                .presentationCornerRadius(Theme.radiusL)
                .presentationDetents([.large])
        }
        // 手応えの表（README）：押す・置く・回す・流す・入る・帰る・置けない・全員
        .sensoryFeedback(trigger: model.pressTick) { _, _ in model.hapticsOn ? .selection : nil }
        .sensoryFeedback(trigger: model.placeTick) { _, _ in model.hapticsOn ? .impact(weight: .medium, intensity: 0.6) : nil }
        .sensoryFeedback(trigger: model.rotateTick) { _, _ in model.hapticsOn ? .impact(flexibility: .rigid, intensity: 0.4) : nil }
        .sensoryFeedback(trigger: model.flowTick) { _, _ in model.hapticsOn ? .impact(flexibility: .soft, intensity: 0.7) : nil }
        .sensoryFeedback(trigger: model.bathTick) { _, _ in model.hapticsOn ? .success : nil }
        .sensoryFeedback(trigger: model.leaveTick) { _, _ in model.hapticsOn ? .error : nil }
        .sensoryFeedback(trigger: model.wrongTick) { _, _ in model.hapticsOn ? .impact(flexibility: .solid, intensity: 0.3) : nil }
        .sensoryFeedback(trigger: model.clearTick) { _, _ in model.hapticsOn ? .impact(weight: .heavy, intensity: 0.9) : nil }
        .modifier(WideOverride(on: Launch.scene == "wide" || Launch.scene == "widehome"))
        .task { await Launch.run(model) }
        .task {
            await model.purchases.load()
            model.syncPro()
        }
        .onAppear { model.reduceMotion = reduceMotion }
        .onChange(of: reduceMotion) { _, v in model.reduceMotion = v }
        .onChange(of: scenePhase) { _, phase in
            guard !model.still, !Launch.isDemo, !Launch.isFreshUITest, phase == .active else { return }
            model.refreshDay()
        }
        .environment(\.locale, Lang.locale)
    }
}

/// 撮影の場面 wide だけ、広い画面の並べ方（size class regular）を強制する（Duo の内側は CI で描かれないため）
struct WideOverride: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on {
            GeometryReader { geo in
                let target: CGFloat = 820
                let scale = geo.size.width / target
                content
                    .environment(\.horizontalSizeClass, .regular)
                    .frame(width: target, height: geo.size.height / scale)
                    .scaleEffect(scale, anchor: .topLeading)
            }
        } else {
            content
        }
    }
}

/// 起動の仕方：ふつう・撮影（-screenshotScene <名前>）・デモ（-demo）・UI テスト（-uiTestFresh）。
/// 撮影とデモは見本のデータで動かし、保存されたデータを書き換えない
@MainActor
enum Launch {
    /// 撮る画面の名前。後ろに _ja を付けると日本語で撮る（CI のシミュレータは英語のため）
    static var scene: String? {
        var value = UserDefaults.standard.string(forKey: "screenshotScene") ?? ""
        if value.hasSuffix("_ja") { value = String(value.dropLast(3)) }
        return value.isEmpty || value == "launch" ? nil : value
    }

    static var forcesJapanese: Bool {
        UserDefaults.standard.string(forKey: "screenshotScene")?.hasSuffix("_ja") ?? false
    }

    static var isDemo: Bool { ProcessInfo.processInfo.arguments.contains("-demo") }
    static var isFreshUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTestFresh") }

    static let shared: AppModel = makeModel()

    /// 撮影の日（決まった日にして、毎回同じ面になるように）
    static func stageDate() -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 21, minute: 0)) ?? Date()
    }

    static func makeModel() -> AppModel {
        Lang.forcedJapanese = forcesJapanese
        if isFreshUITest {
            // シートの出入りの動きを止める（閉じかけのシートの下で、主なボタンが「押せない」と判定されないように）
            UIView.setAnimationsEnabled(false)
            let model = AppModel(persists: false, now: stageDate())
            model.uiTest = true
            model.soundOn = false
            return model
        }
        guard isDemo || scene != nil else { return AppModel() }
        let model = AppModel(persists: false, now: stageDate())
        model.still = scene != nil
        model.soundOn = isDemo
        let name = scene ?? ""
        model.onboarded = !name.hasPrefix("onboarding")
        model.onboardingPage = name == "onboarding2" ? 1 : (name == "onboarding3" ? 2 : 0)
        if name != "empty" && !name.hasPrefix("onboarding") {
            model.save = sampleSave(model)
        }
        return model
    }

    /// 見本：遊んで 6 日目くらい。今日は 2 面を終えた
    static func sampleSave(_ model: AppModel) -> SaveData {
        var s = SaveData()
        s.tutorialDone = true
        var rng = SeededRandom(seed: 42)
        for back in (1...6).reversed() {
            let day = Days.offset(model.now, days: -back, calendar: model.calendar)
            let yesterday = Days.offset(model.now, days: -back - 1, calendar: model.calendar)
            for level in 0..<Rules.puzzlesPerDay where back != 4 {
                let p = model.puzzle(day: day, level: level)
                let stars = p.tubs.map { _ in 1 + rng.int(3) }
                let bathed = p.tubs.map(\.animal)
                s.recordBaths(bathed, perfect: stars.filter { $0 == 3 }.count, left: 0)
                s.finishDaily(day: day, yesterday: yesterday, result: PuzzleResult(level: level, stars: stars.reduce(0, +), maxStars: p.tubs.count * 3, bathed: bathed, left: 0, flowsUsed: 2))
            }
        }
        for level in 0..<2 {
            let p = model.puzzle(day: model.today, level: level)
            let bathed = p.tubs.map(\.animal)
            s.recordBaths(bathed, perfect: 1, left: 0)
            s.finishDaily(day: model.today, yesterday: model.yesterday, result: PuzzleResult(level: level, stars: p.tubs.count * 3 - 1, maxStars: p.tubs.count * 3, bathed: bathed, left: 0, flowsUsed: 1))
        }
        s.useHint(day: model.today)
        return s
    }

    /// 今日の level 面目を始め、答えの配管を steps 手まで進める（ヒントと同じ手順）
    static func advance(_ model: AppModel, level: Int, steps: Int, kind: SessionKind? = nil, puzzle: Puzzle? = nil) {
        let p = puzzle ?? model.puzzle(day: model.today, level: level)
        model.begin(kind ?? .daily(model.today, level), puzzle: p)
        for _ in 0..<steps {
            guard let h = model.board.hint() else { break }
            model.board.apply(h)
        }
        model.banner = nil
    }

    static func run(_ model: AppModel) async {
        if isDemo {
            await Demo.play(model)
            return
        }
        guard let scene else { return }
        if scene.hasPrefix("onboarding") { return }
        switch scene {
        case "play", "wide":
            advance(model, level: 3, steps: 6)
            model.selected = .elbow
        case "tutorial":
            model.save = SaveData()
            advance(model, level: 0, steps: 1, puzzle: DayPlan.tutorial)
            model.banner = tr("棚の管を選んで、雪の上のマスをタップ。置いた管はタップで回る", "Pick a pipe below, then tap the snow. Tap a pipe to turn it")
        case "flowed":
            // 最短に近いつなぎ方で流して、惜しい温度が出たところ
            advance(model, level: 3, steps: 99)
            if let c = model.board.pieces.keys.sorted().first(where: { model.board.pieces[$0]?.fixed == false }) { model.board.rotate(c) }
            model.pour()
        case "hint":
            advance(model, level: 4, steps: 4)
            if let h = model.board.hint() {
                model.board.apply(h)
                model.hintCell = h.cell
            }
            model.banner = trf("ヒント：光ったマスを直しました（今日あと %d 回）", "Hint: fixed the glowing tile (%d left today)", 1)
        case "result":
            advance(model, level: 3, steps: 99)
            model.pour()
            model.forcePro = false
        case "fail":
            advance(model, level: 2, steps: 0)
            // 熱い源泉をそのまま湯船へ（考えずにつなぐと帰る）
            model.board.flowsLeft = 1
            for i in model.board.tubs.indices { model.board.lastTemps[i] = model.puzzle.tubs[i].target + 14 }
            model.board.tubs = model.board.tubs.map { _ in .left }
            model.finish()
        case "pro":
            model.forcePro = true
            let p = Generator.make(seed: 99_001, level: 4, pro: true, mountain: Mountain.all[1]) ?? model.puzzle(day: model.today, level: 4)
            advance(model, level: 4, steps: 5, kind: .practice(1), puzzle: p)
        case "book": model.activeSheet = .book
        case "days": model.activeSheet = .days
        case "settings": model.activeSheet = .settings
        case "paywall": model.activeSheet = .paywall
        case "howto": model.activeSheet = .howto
        case "practice":
            model.forcePro = true
            model.activeSheet = .practice
        default: break
        }
    }
}

/// デモの再生（YouTube の録画用。人の操作なしで約 18 秒）
/// ホームの見本 → 今日の湯 → 棚から管を置いて回す → 流す → 動物が湯に入る → 結果
@MainActor
enum Demo {
    static func play(_ model: AppModel) async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
        model.onboarded = true
        await wait(2.2)
        model.startDaily()
        await wait(1.0)
        let start = Date()
        while let h = model.board.hint(), Date().timeIntervalSince(start) < 9 {
            switch h {
            case .place(let c, let k, let r):
                model.selected = k
                model.drop(k, at: c)
                for _ in 0..<r {
                    await wait(0.15)
                    model.board.rotate(c)
                    model.rotateTick += 1
                }
            default:
                model.board.apply(h)
                model.rotateTick += 1
            }
            await wait(0.45)
        }
        await wait(0.4)
        model.pour()
    }
}
