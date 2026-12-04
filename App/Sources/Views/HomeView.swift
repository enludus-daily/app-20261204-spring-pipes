import SwiftUI

/// ホーム：雪山の空・今日の 5 面の山道・今日のお客・図鑑などの入口
struct HomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack(alignment: .top) {
            Theme.snow.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    header
                    stats
                    TrailCard()
                    menu
                    guests
                }
                .padding(.bottom, 16)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                model.startDaily()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: model.todayRecord.done ? "mountain.2.fill" : "drop.fill")
                    Text(mainTitle).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .buttonStyle(WoodButtonStyle(prominent: true))
            .accessibilityIdentifier("main.daily")
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .background(Theme.snow.opacity(0.96).ignoresSafeArea(edges: .bottom))
        }
    }

    private var mainTitle: String {
        let rec = model.todayRecord
        if rec.done { return model.isPro ? tr("今日の 5 面はおしまい・練習へ", "All 5 done · Practice") : tr("今日の 5 面はおしまい・Pro を見る", "All 5 done · See Pro") }
        if rec.played == 0 { return tr("今日の湯を引く", "Start today's springs") }
        return trf("つづき（%d / %d 面目）", "Continue (%d / %d)", rec.played + 1, Rules.puzzlesPerDay)
    }

    private var header: some View {
        ZStack(alignment: .bottomLeading) {
            SkyBackdrop()
                .frame(height: 176)
            VStack(alignment: .leading, spacing: 4) {
                Text(tr("ゆけむり配管", "Warm Pipes"))
                    .font(Theme.title(34))
                    .foregroundStyle(Theme.ink)
                    .shadow(color: Theme.snow.opacity(0.9), radius: 6)
                    .kerning(-0.5)
                Text(tr("雪山の湯と沢の水を混ぜて、動物をあたためる", "Mix hot springs and snowmelt to warm the animals"))
                    .font(Theme.label(13, .medium))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: Theme.radiusL, bottomTrailingRadius: Theme.radiusL, style: .continuous))
    }

    private var stats: some View {
        HStack(spacing: 10) {
            StatTile(value: "\(model.save.streak)", label: tr("続けた日", "Day streak"), icon: "flame.fill", tint: Theme.hot)
            StatTile(value: "\(model.save.starsTotal)", label: tr("あつめた星", "Stars"), icon: "star.fill", tint: Theme.star)
            StatTile(value: "\(model.save.discovered)/\(model.isPro ? Animals.all.count : Animals.freeCount)", label: tr("会った動物", "Animals met"), icon: "pawprint.fill", tint: Theme.copper)
        }
        .padding(.horizontal, 16)
    }

    /// 今日来る動物（5 面ぶん）
    private var guests: some View {
        let list = (0..<Rules.puzzlesPerDay).flatMap { model.puzzle(day: model.today, level: $0).tubs }
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(tr("今日のお客", "Today's guests")).font(Theme.label(15, .bold)).foregroundStyle(Theme.ink)
                Spacer()
                Text(trf("%d 匹", "%d animals", list.count)).font(Theme.label(12, .medium)).foregroundStyle(Theme.inkSoft)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(list.enumerated()), id: \.offset) { _, tub in
                        VStack(spacing: 2) {
                            AnimalFace(animal: Animals.all[tub.animal], mood: .calm)
                                .frame(width: 48, height: 48)
                                .background(Circle().fill(Theme.band(Animals.band(for: tub.target)).opacity(0.25)))
                            Text(verbatim: "\(tub.target)°").font(Theme.number(12)).foregroundStyle(Theme.ink)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(trf("%@、好み %d°", "%@, likes %d°", Animals.all[tub.animal].name, tub.target))
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous).fill(Theme.paper))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous).stroke(Theme.snowLine, lineWidth: 1))
        .padding(.horizontal, 16)
    }

    private var menu: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            MenuTile(title: tr("図鑑", "Animal book"), detail: trf("%d 匹に会った", "Met %d", model.save.discovered), icon: "pawprint.fill", id: "main.book") { model.activeSheet = .book }
            MenuTile(title: tr("過去の日", "Past days"), detail: model.isPro ? tr("30 日ぶん", "Last 30 days") : "Pro", icon: "calendar", id: "main.days") { model.activeSheet = .days }
            MenuTile(title: tr("設定", "Settings"), detail: tr("音・振動・Pro", "Sound · Haptics · Pro"), icon: "gearshape.fill", id: "main.settings") { model.activeSheet = .settings }
            MenuTile(title: tr("練習の山", "Practice peaks"), detail: model.isPro ? tr("4 つの山", "4 mountains") : "Pro", icon: "mountain.2.fill", id: "home.practice") {
                model.activeSheet = model.isPro ? .practice : .paywall
            }
            MenuTile(title: tr("遊び方", "How to play"), detail: tr("混ぜ方と冷め方", "Mixing & cooling"), icon: "questionmark.circle.fill", id: "home.howto") { model.activeSheet = .howto }
            MenuTile(title: "Pro", detail: model.isPro ? tr("ありがとう", "Thank you") : tr("買い切り", "One-time"), icon: "sparkles", id: "home.pro") { model.activeSheet = .paywall }
        }
        .padding(.horizontal, 16)
    }
}

struct StatTile: View {
    let value: String
    let label: String
    let icon: String
    let tint: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: icon).font(.system(size: 13, weight: .bold)).foregroundStyle(tint)
            Text(verbatim: value).font(Theme.number(22)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(Theme.label(11, .medium)).foregroundStyle(Theme.inkSoft).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(Theme.snowLine, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

struct MenuTile: View {
    let title: String
    let detail: String
    let icon: String
    let id: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.paper)
                    .frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.fir))
                Text(title).font(Theme.label(13, .bold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.6)
                Text(detail).font(Theme.label(10, .medium)).foregroundStyle(Theme.inkSoft).lineLimit(1).minimumScaleFactor(0.6)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(Theme.snowLine, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/// 今日の 5 面の山道（下から上へ登る）
struct TrailCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let rec = model.todayRecord
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(tr("今日の 5 面", "Today's 5 springs")).font(Theme.label(15, .bold)).foregroundStyle(Theme.ink)
                Spacer()
                Text(trf("星 %d", "Stars %d", rec.stars))
                    .font(Theme.number(12)).foregroundStyle(Theme.inkSoft)
            }
            Canvas { ctx, size in
                let pts = (0..<Rules.puzzlesPerDay).map { k -> CGPoint in
                    let f = CGFloat(k) / CGFloat(Rules.puzzlesPerDay - 1)
                    return CGPoint(x: size.width * (0.1 + 0.8 * f), y: size.height * (0.78 - 0.5 * f) + (k % 2 == 0 ? 0 : -6))
                }
                var path = Path()
                path.move(to: pts[0])
                for k in 1..<pts.count {
                    let a = pts[k - 1], b = pts[k]
                    path.addQuadCurve(to: b, control: CGPoint(x: (a.x + b.x) / 2, y: max(a.y, b.y) + 14))
                }
                ctx.stroke(path, with: .color(Theme.snowDeep), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [2, 8]))
                for (k, p) in pts.enumerated() {
                    let done = k < rec.played
                    let current = k == rec.played
                    let r: CGFloat = current ? 17 : 14
                    let circle = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
                    ctx.fill(Path(ellipseIn: circle.offsetBy(dx: 0, dy: 3)), with: .color(Theme.snowDeep.opacity(0.6)))
                    ctx.fill(Path(ellipseIn: circle), with: .color(done ? Theme.copper : (current ? Theme.paper : Theme.snowShade)))
                    ctx.stroke(Path(ellipseIn: circle), with: .color(done ? Theme.copperDeep : (current ? Theme.copper : Theme.snowDeep)), lineWidth: current ? 3 : 1.5)
                    let label = ctx.resolve(Text(verbatim: "\(k + 1)").font(Theme.number(current ? 15 : 13)).foregroundColor(done ? Theme.paper : Theme.ink))
                    ctx.draw(label, at: p)
                    if done, k < rec.results.count {
                        let s = rec.results[k]
                        let txt = ctx.resolve(Text(verbatim: "★\(s.stars)").font(Theme.number(11)).foregroundColor(Theme.copperDeep))
                        ctx.draw(txt, at: CGPoint(x: p.x, y: p.y + r + 9))
                    }
                    if current {
                        Paint.steam(ctx, base: CGPoint(x: p.x, y: p.y - r - 2), height: 16, spread: 6, t: 0, count: 2)
                    }
                }
                // 山小屋（5 面目の先）
                let top = pts[pts.count - 1]
                var roof = Path()
                roof.move(to: CGPoint(x: top.x + 4, y: top.y - 34))
                roof.addLine(to: CGPoint(x: top.x + 22, y: top.y - 48))
                roof.addLine(to: CGPoint(x: top.x + 40, y: top.y - 34))
                roof.closeSubpath()
                ctx.fill(Path(CGRect(x: top.x + 9, y: top.y - 34, width: 26, height: 16)), with: .color(Theme.wood))
                ctx.fill(roof, with: .color(Theme.firDeep))
                ctx.fill(Path(CGRect(x: top.x + 19, y: top.y - 29, width: 6, height: 7)), with: .color(Theme.star))
            }
            .frame(height: 120)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(trf("今日の 5 面のうち %d 面", "%d of 5 springs done today", rec.played))
            Text(trailNote(rec))
                .font(Theme.label(12, .medium))
                .foregroundStyle(Theme.inkSoft)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous).fill(Theme.paper))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous).stroke(Theme.snowLine, lineWidth: 1))
        .padding(.horizontal, 16)
    }

    private func trailNote(_ rec: DayRecord) -> String {
        if rec.done { return trf("今日は %d 匹があたたまりました。また明日、新しい 5 面が届きます", "%d animals warmed up today. Five new springs arrive tomorrow", rec.results.map(\.bathed.count).reduce(0, +)) }
        if rec.played == 0 { return tr("1 面目は 1 つの湯船から。だんだん湯船と源が増えます", "Spring 1 has one tub. More tubs and sources come later") }
        return trf("あと %d 面。5 面目は湯船が 3 つ", "%d to go. Spring 5 has three tubs", Rules.puzzlesPerDay - rec.played)
    }
}
