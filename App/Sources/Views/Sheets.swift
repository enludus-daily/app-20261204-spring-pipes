import StoreKit
import SwiftUI

struct SheetContent: View {
    let sheet: SheetKind
    var body: some View {
        ZStack {
            Theme.snow.ignoresSafeArea()
            switch sheet {
            case .result: ResultSheet()
            case .book: BookSheet()
            case .days: DaysSheet()
            case .settings: SettingsSheet()
            case .paywall: PaywallSheet()
            case .howto: HowtoSheet()
            case .practice: PracticeSheet()
            }
        }
    }
}

/// シートの見出しと閉じる
struct SheetHeader: View {
    @Environment(AppModel.self) private var model
    let title: String
    var detail: String? = nil
    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.title(24)).foregroundStyle(Theme.ink)
                if let detail { Text(detail).font(Theme.label(12, .medium)).foregroundStyle(Theme.inkSoft) }
            }
            Spacer()
            Button { model.activeSheet = nil } label: {
                Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.paper))
                    .overlay(Circle().stroke(Theme.snowDeep, lineWidth: 1))
            }
            .accessibilityLabel(tr("閉じる", "Close"))
            .accessibilityIdentifier("main.close")
        }
    }
}

// MARK: - 結果

struct ResultSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let s = model.summary {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 14) {
                        heading(s)
                        ForEach(Array(s.tubs.enumerated()), id: \.offset) { i, tub in
                            row(tub, state: s.states[i], temp: s.temps[i], new: s.newAnimals.contains(tub.animal))
                        }
                        if s.dayDone, case .daily = s.kind { dayDone(s) }
                        if !model.isPro { proCard }
                    }
                    .padding(20)
                }
                .scrollBounceBehavior(.basedOnSize)
                buttons(s)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            }
        } else {
            Color.clear
        }
    }

    private func heading(_ s: Summary) -> some View {
        let all = s.states.allSatisfy { $0.stars > 0 }
        let none = s.states.allSatisfy { $0.stars == 0 }
        return VStack(spacing: 6) {
            Text(all ? tr("みんな、ぽかぽか", "Everyone's toasty") : (none ? tr("みんな帰ってしまった", "Everyone went home") : tr("湯船に入れた子がいる", "Some hopped in")))
                .font(Theme.title(26))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            HStack(spacing: 4) {
                ForEach(0..<s.maxStars, id: \.self) { k in
                    Image(systemName: k < s.stars ? "star.fill" : "star")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(k < s.stars ? Theme.star : Theme.snowDeep)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(trf("星 %d / %d", "%d of %d stars", s.stars, s.maxStars))
        }
        .padding(.top, 8)
    }

    private func row(_ tub: Tub, state: TubState, temp: Int?, new: Bool) -> some View {
        let a = Animals.all[tub.animal]
        return HStack(spacing: 12) {
            AnimalFace(animal: a, mood: state.stars > 0 ? .happy : .sad)
                .frame(width: 58, height: 58)
                .background(Circle().fill(Theme.band(a.band).opacity(0.25)))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(a.name).font(Theme.label(16, .bold)).foregroundStyle(Theme.ink)
                    if new {
                        Text(tr("はじめて", "NEW")).font(Theme.label(10, .bold)).foregroundStyle(Theme.paper)
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(Capsule().fill(Theme.copper))
                    }
                }
                Text(state.stars > 0 ? "「\(a.line)」" : tr("「また来るね」", "\"Maybe next time.\""))
                    .font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
                HStack(spacing: 8) {
                    Text(trf("好み %d°", "Likes %d°", tub.target)).font(Theme.number(12)).foregroundStyle(Theme.inkSoft)
                    if let temp { TempTag(temp: temp, small: true) } else { Text(tr("湯なし", "No water")).font(Theme.label(11)).foregroundStyle(Theme.inkSoft) }
                }
            }
            Spacer(minLength: 0)
            Text(verbatim: state.stars > 0 ? String(repeating: "★", count: state.stars) : "—")
                .font(Theme.number(15))
                .foregroundStyle(state.stars > 0 ? Theme.star : Theme.inkSoft)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(Theme.snowLine, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func dayDone(_ s: Summary) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "flame.fill").font(.system(size: 22)).foregroundStyle(Theme.hot)
            Text(trf("今日の 5 面おしまい。%d 日つづけています", "All five done. %d-day streak", s.streak))
                .font(Theme.label(15, .bold)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
            Text(tr("明日は、また新しい山の湯と動物たちが待っています", "New springs and animals arrive tomorrow"))
                .font(Theme.body(12)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.woodLight.opacity(0.3)))
    }

    /// 価値を感じた直後にだけ見せる Pro の案内（押し付けない。シートの中の 1 枚）
    private var proCard: some View {
        Button {
            model.activeSheet = .paywall
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "mountain.2.fill").font(.system(size: 20)).foregroundStyle(Theme.copper)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("もっと遊ぶなら Pro", "Want more? Pro")).font(Theme.label(14, .bold)).foregroundStyle(Theme.ink)
                    Text(tr("火山・氷河・森の練習、温度計、過去 30 日、動物 32 匹", "Volcano, glacier & forest practice, live thermometer, 30 past days, 32 animals"))
                        .font(Theme.body(11)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").foregroundStyle(Theme.inkSoft)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(Theme.copper.opacity(0.6), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("result.pro")
    }

    private func buttons(_ s: Summary) -> some View {
        let label: String
        switch s.kind {
        case .daily: label = s.dayDone ? tr("ホームへ", "Back home") : tr("次の湯へ", "Next spring")
        case .past: label = s.dayDone ? tr("ホームへ", "Back home") : tr("次の湯へ", "Next spring")
        case .practice: label = tr("もう 1 面", "Another one")
        }
        return HStack(spacing: 10) {
            if case .practice = s.kind {
                Button(tr("ホーム", "Home")) { model.activeSheet = nil }
                    .buttonStyle(WoodButtonStyle())
                    .frame(width: 100)
                    .accessibilityIdentifier("main.resultHome")
            }
            Button(label) { model.next() }
                .buttonStyle(WoodButtonStyle(prominent: true))
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("main.next")
        }
    }
}

// MARK: - 図鑑

struct BookSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: tr("動物の図鑑", "Animal book"), detail: trf("%d / %d 匹に会った", "Met %d of %d", model.save.discovered, Animals.all.count))
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(0..<Animals.bands.count, id: \.self) { b in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Circle().fill(Theme.band(b)).frame(width: 10, height: 10)
                                Text(Animals.bandName(b)).font(Theme.label(14, .bold)).foregroundStyle(Theme.ink)
                                Text(verbatim: bandRange(b))
                                    .font(Theme.number(12)).foregroundStyle(Theme.inkSoft)
                            }
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                                ForEach(Animals.all.filter { $0.band == b }) { a in cell(a) }
                            }
                        }
                    }
                    Text(tr("Pro の動物（錠前）は、Pro の練習の山と過去の日に来ます", "Pro animals (lock) visit in Pro practice and past days"))
                        .font(Theme.body(11)).foregroundStyle(Theme.inkSoft)
                }
                .padding(.bottom, 20)
            }
        }
        .padding(20)
    }

    private func bandRange(_ b: Int) -> String {
        let r = Animals.bands[b]
        return r.lowerBound == 0 ? "≤\(r.upperBound)°" : "\(r.lowerBound)–\(r.upperBound)°"
    }

    private func cell(_ a: Animal) -> some View {
        let met = model.save.met[a.id] ?? 0
        let level = model.save.friendship(a.id)
        return VStack(spacing: 3) {
            AnimalFace(animal: a, mood: met > 0 ? .happy : .calm, locked: met == 0)
                .frame(width: 54, height: 54)
            Text(met > 0 ? a.name : "？？？").font(Theme.label(11, .bold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.6)
            HStack(spacing: 1) {
                if a.pro && !model.isPro {
                    Image(systemName: "lock.fill").font(.system(size: 9)).foregroundStyle(Theme.inkSoft)
                } else {
                    ForEach(0..<3, id: \.self) { k in
                        Image(systemName: k < level ? "heart.fill" : "heart").font(.system(size: 8)).foregroundStyle(k < level ? Theme.hot : Theme.snowDeep)
                    }
                }
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(met > 0 ? trf("%@、%d 回", "%@, %d visits", a.name, met) : tr("まだ会っていない", "Not met yet"))
    }
}

// MARK: - 過去の日（Pro）

struct DaysSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: tr("過去の日", "Past days"), detail: tr("見のがした日の 5 面を遊べます（Pro）", "Play the five springs of days you missed (Pro)"))
            if !model.isPro {
                VStack(spacing: 10) {
                    Text(tr("過去 30 日の 5 面（150 面）は Pro で遊べます。続けた日数には数えません。", "Pro unlocks the last 30 days (150 springs). They don't count toward your streak."))
                        .font(Theme.body(14)).foregroundStyle(Theme.inkSoft)
                    Button(tr("Pro を見る", "See Pro")) { model.activeSheet = .paywall }
                        .buttonStyle(WoodButtonStyle(prominent: true))
                        .accessibilityIdentifier("days.seePro")
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper))
            }
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(model.pastDays, id: \.self) { day in
                        let rec = model.save.days[day] ?? DayRecord()
                        Button {
                            model.startPast(day)
                        } label: {
                            HStack {
                                Text(verbatim: day).font(Theme.number(14)).foregroundStyle(Theme.ink)
                                Spacer()
                                Text(rec.done ? trf("★ %d", "★ %d", rec.stars) : trf("%d / 5", "%d / 5", rec.played))
                                    .font(Theme.number(13)).foregroundStyle(rec.done ? Theme.copperDeep : Theme.inkSoft)
                                Image(systemName: model.isPro ? "chevron.forward" : "lock.fill").font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: Theme.radiusS + 2, style: .continuous).fill(Theme.paper))
                        }
                        .buttonStyle(.plain)
                        .opacity(model.isPro ? 1 : 0.6)
                    }
                }
                .padding(.bottom, 20)
            }
        }
        .padding(20)
    }
}

// MARK: - 練習の山（Pro）

struct PracticeSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: tr("練習の山", "Practice peaks"), detail: tr("温度計がいつも見える。いくらでも遊べます", "Live thermometer on. Play as much as you like"))
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(Mountain.all) { m in
                        Button {
                            model.startPractice(m.id)
                        } label: {
                            HStack(spacing: 12) {
                                MountainBadge(id: m.id).frame(width: 64, height: 48)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(m.name).font(Theme.label(16, .bold)).foregroundStyle(Theme.ink)
                                    Text(trf("源泉 %d〜%d°・沢 %d〜%d°", "Springs %d–%d° · Streams %d–%d°", m.hotTemps.min() ?? 0, m.hotTemps.max() ?? 0, m.coldTemps.min() ?? 0, m.coldTemps.max() ?? 0))
                                        .font(Theme.number(12)).foregroundStyle(Theme.inkSoft)
                                }
                                Spacer()
                                Image(systemName: "chevron.forward").foregroundStyle(Theme.inkSoft)
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("practice.\(m.id)")
                    }
                }
            }
        }
        .padding(20)
    }
}

/// 山の小さな絵（雪山・火山・氷河・森）
struct MountainBadge: View {
    let id: Int
    var body: some View {
        Canvas { ctx, size in
            let sky: [Color] = [Theme.skyMid, Color(hex: 0xF2C7B0), Color(hex: 0xCFE3EE), Color(hex: 0xD7E4D4)]
            ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 10), with: .color(sky[id]))
            var m = Path()
            m.move(to: CGPoint(x: 0, y: size.height))
            m.addLine(to: CGPoint(x: size.width * 0.45, y: size.height * 0.2))
            m.addLine(to: CGPoint(x: size.width, y: size.height))
            m.closeSubpath()
            let body: [Color] = [Theme.ridgeFar, Color(hex: 0x8C6A5C), Color(hex: 0x9CC3D6), Theme.firLight]
            ctx.fill(m, with: .color(body[id]))
            if id == 1 {
                ctx.fill(Path(ellipseIn: CGRect(x: size.width * 0.38, y: size.height * 0.12, width: size.width * 0.16, height: size.height * 0.12)), with: .color(Theme.hot))
                Paint.steam(ctx, base: CGPoint(x: size.width * 0.46, y: size.height * 0.15), height: size.height * 0.15, spread: 5, t: 0, count: 2)
            } else {
                var cap = Path()
                cap.move(to: CGPoint(x: size.width * 0.33, y: size.height * 0.42))
                cap.addLine(to: CGPoint(x: size.width * 0.45, y: size.height * 0.2))
                cap.addLine(to: CGPoint(x: size.width * 0.58, y: size.height * 0.42))
                cap.closeSubpath()
                ctx.fill(cap, with: .color(.white))
            }
            if id == 3 || id == 0 {
                for k in 0..<3 {
                    Paint.tree(ctx, CGRect(x: CGFloat(k) * size.width * 0.3, y: size.height * 0.45, width: size.width * 0.3, height: size.height * 0.55), tall: k % 2 == 0)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 設定

struct SettingsSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var bindable = model
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: tr("設定", "Settings"))
            ScrollView {
                VStack(spacing: 10) {
                    group {
                        Toggle(tr("効果音", "Sound effects"), isOn: $bindable.soundOn)
                        Divider()
                        Toggle(tr("振動", "Haptics"), isOn: $bindable.hapticsOn)
                    }
                    group {
                        Toggle(isOn: $bindable.liveThermo) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tr("毎日の面でも温度計を出す（Pro）", "Live thermometer in daily springs (Pro)"))
                                Text(tr("流す前から、湯船に着く温度の見込みが出ます", "Shows the expected tub temperature before you pour"))
                                    .font(Theme.body(11)).foregroundStyle(Theme.inkSoft)
                            }
                        }
                        .disabled(!model.isPro)
                    }
                    group {
                        Button {
                            model.activeSheet = .paywall
                        } label: {
                            row(icon: "sparkles", title: model.isPro ? tr("Pro（購入済み）", "Pro (owned)") : tr("Pro を見る", "See Pro"))
                        }
                        .accessibilityIdentifier("main.seePro")
                        Divider()
                        Button {
                            Task { await model.purchases.restore(); model.syncPro() }
                        } label: {
                            row(icon: "arrow.clockwise", title: tr("購入を復元", "Restore purchases"))
                        }
                        Divider()
                        Button {
                            model.activeSheet = .howto
                        } label: {
                            row(icon: "questionmark.circle", title: tr("遊び方をもう一度見る", "How to play"))
                        }
                    }
                    group {
                        Label(tr("遊んだ記録は端末の中だけに保存します。集めるデータはありません。", "Progress is saved only on this device. We collect no data."), systemImage: "lock.fill")
                            .font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
                        if let url = URL(string: "https://github.com/enludus-daily/app-20261204-spring-pipes/blob/main/PRIVACY.md") {
                            Divider()
                            Link(destination: url) { row(icon: "doc.text", title: tr("プライバシーポリシー", "Privacy policy")) }
                        }
                    }
                }
                .padding(.bottom, 20)
            }
        }
        .font(Theme.body(15))
        .foregroundStyle(Theme.ink)
        .tint(Theme.copper)
        .padding(20)
    }

    private func group<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) { content() }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper))
    }

    private func row(icon: String, title: String) -> some View {
        HStack {
            Image(systemName: icon).foregroundStyle(Theme.copper).frame(width: 24)
            Text(title).foregroundStyle(Theme.ink)
            Spacer()
            Image(systemName: "chevron.forward").font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
        }
        .contentShape(Rectangle())
    }
}

// MARK: - 遊び方

struct HowtoSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: tr("遊び方", "How to play"))
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(0..<3, id: \.self) { page in
                        OnboardingArt(page: page)
                            .frame(height: 170)
                            .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper))
                    }
                    rule("drop.fill", tr("つながった湯と水は同じ量ずつ混ざる（平均）", "Everything that reaches a tub mixes evenly (average)"))
                    rule("thermometer.medium", trf("湯は 1 マスで %d° 冷める。沢の水は冷めない", "Hot water cools %d° per tile; stream water doesn't", Rules.cool))
                    rule("star.fill", tr("好みの ±1° で ★3・±2° で ★2・±3° で ★1", "±1° for ★3, ±2° for ★2, ±3° for ★1"))
                    rule("figure.walk", trf("±%d° を超えると帰る。3 回流しても合わなければ帰る", "Off by more than %d° and they leave. Still off after 3 pours? They leave", Rules.leave))
                    rule("hand.tap.fill", tr("管はタップで回す・長押しで棚に戻す・棚から引っぱって置ける", "Tap to turn · hold to return · drag from the shelf to place"))
                    rule("lightbulb.fill", trf("ヒントは 1 日 %d 回。答えの管を 1 つ直す", "%d hints a day. Each fixes one tile", DailyTools.hints))
                }
                .padding(.bottom, 20)
            }
        }
        .padding(20)
    }

    private func rule(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).foregroundStyle(Theme.copper).frame(width: 22)
            Text(text).font(Theme.body(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Pro（課金の画面）

struct PaywallSheet: View {
    @Environment(AppModel.self) private var model
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: tr("ゆけむり配管 Pro", "Warm Pipes Pro"), detail: tr("1 回の買い切り。広告もサブスクもありません", "One purchase. No ads, no subscription"))
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    perk(MountainBadge(id: 1), tr("練習の山が 4 つ（雪山・火山・氷河・森）", "4 practice peaks: snow, volcano, glacier, forest"), tr("源泉と沢の温度の幅が山ごとに違う。いくらでも遊べる", "Each has its own spring temperatures. Unlimited springs"))
                    perk(thermo, tr("温度計がいつも見える", "Live thermometer"), tr("流す前に、湯船に着く温度の見込みが分かる", "See the expected temperature before you pour"))
                    perk(AnimalFace(animal: Animals.all[31]), tr("動物が 16 → 32 匹", "16 → 32 animals"), tr("パンダ・カバ・ラッコ・アルパカなど 16 匹が来る", "Panda, hippo, sea otter, alpaca and 12 more"))
                    perk(calendarArt, tr("過去 30 日の 5 面（150 面）", "The last 30 days (150 springs)"), tr("忙しかった日のぶんも、あとから遊べる", "Catch up on the days you missed"))
                    Text(tr("毎日の 5 面・図鑑の 16 匹・続けた日数は、ずっと無料です。", "The daily five, 16 animals and your streak stay free forever."))
                        .font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
                }
            }
            if let message { Text(message).font(Theme.body(12)).foregroundStyle(Theme.copperDeep) }
            buyButton
            Button(tr("購入を復元", "Restore purchases")) {
                Task {
                    busy = true
                    await model.purchases.restore()
                    model.syncPro()
                    busy = false
                    message = model.isPro ? tr("復元しました", "Restored") : tr("復元できる購入はありませんでした", "No purchases to restore")
                }
            }
            .font(Theme.label(13))
            .foregroundStyle(Theme.inkSoft)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("paywall.restore")
        }
        .padding(20)
    }

    @ViewBuilder private var buyButton: some View {
        if model.isPro {
            Text(tr("Pro をお使いいただき、ありがとうございます", "Thanks for supporting Warm Pipes"))
                .font(Theme.label(15, .bold)).foregroundStyle(Theme.fir).frame(maxWidth: .infinity)
        } else if let product = model.purchases.products.first {
            Button {
                Task {
                    busy = true
                    let r = await model.purchases.purchase(product)
                    busy = false
                    switch r {
                    case .purchased: message = tr("ありがとうございます！", "Thank you!"); model.syncPro()
                    case .pending: message = tr("承認を待っています", "Waiting for approval")
                    case .failed: message = tr("購入できませんでした。時間をおいてもう一度", "Purchase failed. Please try again later")
                    case .cancelled: break
                    }
                }
            } label: {
                Text(trf("%@ で Pro にする", "Get Pro for %@", product.displayPrice))
            }
            .buttonStyle(WoodButtonStyle(prominent: true))
            .disabled(busy)
            .accessibilityIdentifier("paywall.buy")
        } else {
            VStack(spacing: 4) {
                Text(model.purchases.loadState == .loading ? tr("読み込み中…", "Loading…") : tr("いまは購入できません", "Purchases aren't available right now"))
                    .font(Theme.label(14, .bold)).foregroundStyle(Theme.ink)
                Text(tr("通信のよい所で、あとで開き直してください。毎日の 5 面はそのまま遊べます", "Try again later with a connection. The daily five are still free to play"))
                    .font(Theme.body(11)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper))
        }
    }

    private var thermo: some View {
        Canvas { ctx, size in
            let x = size.width / 2
            ctx.fill(Path(roundedRect: CGRect(x: x - 5, y: 4, width: 10, height: size.height - 8), cornerRadius: 5), with: .color(Theme.snowShade))
            ctx.fill(Path(roundedRect: CGRect(x: x - 9, y: size.height * 0.35, width: 18, height: size.height * 0.16), cornerRadius: 4), with: .color(Theme.star.opacity(0.5)))
            ctx.fill(Path(roundedRect: CGRect(x: x - 3.5, y: size.height * 0.42, width: 7, height: size.height * 0.58 - 4), cornerRadius: 3.5), with: .color(Theme.water(40)))
        }
    }

    private var calendarArt: some View {
        Canvas { ctx, size in
            for k in 0..<12 {
                let x = CGFloat(k % 4) * size.width / 4 + 3, y = CGFloat(k / 4) * size.height / 3 + 3
                let r = CGRect(x: x, y: y, width: size.width / 4 - 6, height: size.height / 3 - 6)
                ctx.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(k % 3 == 0 ? Theme.copper.opacity(0.7) : Theme.snowShade))
            }
        }
    }

    private func perk<A: View>(_ art: A, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 12) {
            art.frame(width: 56, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.label(14, .bold)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                Text(detail).font(Theme.body(12)).foregroundStyle(Theme.inkSoft).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper))
        .accessibilityElement(children: .combine)
    }
}
