import SwiftUI

/// はじめの案内 3 ページ：つなぐ → 混ぜる・冷める → 好みに合わせる
struct OnboardingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let page = model.onboardingPage
        VStack(spacing: 0) {
            SkyBackdrop()
                .frame(height: 150)
                .overlay(alignment: .bottomLeading) {
                    Text(tr("ゆけむり配管", "Warm Pipes"))
                        .font(Theme.title(30))
                        .foregroundStyle(Theme.ink)
                        .shadow(color: Theme.snow.opacity(0.9), radius: 6)
                        .padding(20)
                }
            VStack(alignment: .leading, spacing: 14) {
                Text(trf("%d / 3", "%d / 3", page + 1)).font(Theme.number(13)).foregroundStyle(Theme.copperDeep)
                Text(titles[page]).font(Theme.title(24)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                Text(bodies[page]).font(Theme.body(15)).foregroundStyle(Theme.inkSoft).fixedSize(horizontal: false, vertical: true)
                OnboardingArt(page: page)
                    .frame(maxWidth: .infinity)
                    .frame(height: 210)
                    .background(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous).fill(Theme.paper))
                    .overlay(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous).stroke(Theme.snowLine, lineWidth: 1))
                if page == 2 {
                    Label(tr("遊んだ記録は端末の中だけ。外には送りません", "Your progress stays on this device. Nothing is sent anywhere"), systemImage: "lock.fill")
                        .font(Theme.label(12, .medium))
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            .padding(20)
            Spacer(minLength: 0)
        }
        .background(Theme.snow.ignoresSafeArea())
        .ignoresSafeArea(edges: .top)
        .safeAreaInset(edge: .bottom) {
            Group {
                if page < 2 {
                    Button(tr("次へ", "Next")) {
                        model.pressTick += 1
                        model.onboardingPage += 1
                    }
                    .buttonStyle(WoodButtonStyle(prominent: true))
                    .accessibilityIdentifier("main.onboardNext")
                } else {
                    Button(tr("はじめる", "Let's go")) { model.finishOnboarding() }
                        .buttonStyle(WoodButtonStyle(prominent: true))
                        .accessibilityIdentifier("main.onboardStart")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
        }
    }

    private var titles: [String] {
        [tr("源泉と沢を、管でつなぐ", "Pipe the springs to the tubs"),
         tr("合流すると混ざり、遠いと冷める", "Pipes that meet mix. Long pipes cool"),
         tr("動物の好みの温度に", "Match each animal's favorite temperature")]
    }

    private var bodies: [String] {
        [tr("棚から銅の管を雪の上に置き、タップで回して、湯船の口までつなぎます。木の輪の管は回せますが動かせません。", "Place copper pipes from the shelf, tap to turn them, and connect them to the tub. Pipes with wooden rings turn but stay put."),
         tr("つながった湯と水は同じ量ずつ混ざって平均の温度に。湯は 1 マスで 2° 冷めます。沢の水は冷めません。", "Everything feeding a tub mixes evenly. Hot water cools 2° per tile; snowmelt stays cold."),
         tr("好みの ±3° なら入って星。±10° を超えると帰ってしまいます。流せるのは 1 面 3 回まで。", "Within ±3° they hop in for stars. Off by more than 10° and they leave. You get three pours per spring.")]
    }
}

/// 案内の絵（止まった絵。1 回だけ描く）
struct OnboardingArt: View {
    let page: Int
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width / 5, size.height / 3.2)
            let ox = (size.width - s * 5) / 2, oy = (size.height - s * 3) / 2
            func r(_ x: Int, _ y: Int) -> CGRect { CGRect(x: ox + CGFloat(x) * s, y: oy + CGFloat(y) * s, width: s, height: s) }
            for y in 0..<3 { for x in 0..<5 { Paint.snowTile(ctx, r(x, y), x + y * 5) } }
            switch page {
            case 0:
                Paint.hotSpring(ctx, r(0, 0), dir: .s, temp: 70, t: 0)
                Paint.pipe(ctx, r(0, 1), mask: Dir.n.rawValue | Dir.e.rawValue, fixed: false, water: nil)
                Paint.pipe(ctx, r(1, 1), mask: Dir.w.rawValue | Dir.e.rawValue, fixed: true, water: nil)
                Paint.pipe(ctx, r(2, 1), mask: Dir.w.rawValue | Dir.s.rawValue, fixed: false, water: nil)
                Paint.tree(ctx, r(4, 0), tall: true)
                Paint.boulder(ctx, r(3, 2))
                Paint.tub(ctx, r(2, 2), tub: Tub(pos: 0, dir: .n, target: 40, animal: 18), state: .waiting, water: nil, t: 0, shiver: false)
            case 1:
                Paint.hotSpring(ctx, r(0, 0), dir: .s, temp: 80, t: 0)
                Paint.stream(ctx, r(4, 0), dir: .w, temp: 10, t: 0)
                Paint.pipe(ctx, r(0, 1), mask: Dir.n.rawValue | Dir.e.rawValue, fixed: false, water: Theme.water(78))
                Paint.pipe(ctx, r(1, 1), mask: Dir.w.rawValue | Dir.e.rawValue, fixed: false, water: Theme.water(76))
                Paint.pipe(ctx, r(2, 1), mask: Dir.w.rawValue | Dir.e.rawValue | Dir.s.rawValue, fixed: false, water: Theme.water(43))
                Paint.pipe(ctx, r(3, 1), mask: Dir.w.rawValue | Dir.n.rawValue, fixed: false, water: Theme.water(10))
                Paint.pipe(ctx, r(3, 0), mask: Dir.s.rawValue | Dir.e.rawValue, fixed: false, water: Theme.water(10))
                Paint.tub(ctx, r(2, 2), tub: Tub(pos: 0, dir: .n, target: 42, animal: 24), state: .bathing(3), water: 42, t: 0, shiver: false)
                Paint.tag(ctx, temp: 42, at: CGPoint(x: r(3, 2).midX, y: r(3, 2).midY), size: s, prefix: "(74+10)÷2 = ")
            default:
                Paint.tub(ctx, r(0, 1), tub: Tub(pos: 0, dir: .n, target: 12, animal: 0), state: .bathing(3), water: 12, t: 0, shiver: false)
                Paint.tub(ctx, r(2, 1), tub: Tub(pos: 0, dir: .n, target: 38, animal: 18), state: .bathing(2), water: 40, t: 0, shiver: false)
                Paint.tub(ctx, r(4, 1), tub: Tub(pos: 0, dir: .n, target: 20, animal: 6), state: .left, water: 52, t: 0, shiver: false)
                Paint.tag(ctx, temp: 12, at: CGPoint(x: r(0, 2).midX, y: r(0, 2).minY + s * 0.3), size: s)
                Paint.tag(ctx, temp: 38, at: CGPoint(x: r(2, 2).midX, y: r(2, 2).minY + s * 0.3), size: s)
                Paint.tag(ctx, temp: 20, at: CGPoint(x: r(4, 2).midX, y: r(4, 2).minY + s * 0.3), size: s)
                Paint.tag(ctx, temp: 52, at: CGPoint(x: r(4, 0).midX, y: r(4, 0).midY), size: s, prefix: "✕ ")
            }
        }
        .accessibilityHidden(true)
    }
}
