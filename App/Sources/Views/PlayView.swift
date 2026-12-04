import SwiftUI

/// 遊ぶ画面：雪山の斜面（6×8 マス）・下の棚・流す
struct PlayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var boardFrame: CGRect = .zero
    @State private var dragKind: PieceKind?
    @State private var dragPoint: CGPoint = .zero

    var body: some View {
        ZStack {
            Theme.snowShade.opacity(0.5).ignoresSafeArea()
            if sizeClass == .regular {
                wide
            } else {
                compact
            }
            if let kind = dragKind {
                PieceIcon(kind: kind, rotation: 0, size: max(44, boardFrame.width / CGFloat(Grid.width)))
                    .position(dragPoint)
                    .opacity(0.85)
                    .allowsHitTesting(false)
            }
        }
        .coordinateSpace(name: "play")
    }

    // MARK: 並べ方

    private var compact: some View {
        VStack(spacing: 6) {
            PlayTopBar()
            TubStrip(compact: true)
            boardArea
            BannerLine()
            shelf
        }
        .padding(.horizontal, 12)
        .safeAreaInset(edge: .bottom) {
            BottomBar()
                .padding(.horizontal, 12)
                .padding(.top, 6)
                .padding(.bottom, 4)
                .background(Theme.snow.opacity(0.96).ignoresSafeArea(edges: .bottom))
        }
    }

    /// Duo の内側など広い画面：左に斜面、右に動物の好みと温度計・棚・ボタン
    private var wide: some View {
        HStack(alignment: .top, spacing: 18) {
            boardArea
            VStack(spacing: 10) {
                PlayTopBar()
                TubStrip(compact: false)
                BannerLine()
                Spacer(minLength: 0)
                shelf
                BottomBar()
            }
            .frame(width: 330)
        }
        .padding(16)
    }

    private var boardArea: some View {
        GeometryReader { g in
            let cell = floor(min(g.size.width / CGFloat(Grid.width), g.size.height / CGFloat(Grid.height)))
            BoardView(cell: cell)
                .frame(width: cell * CGFloat(Grid.width), height: cell * CGFloat(Grid.height))
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("play")) } action: { boardFrame = $0 }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: sizeClass == .regular ? .top : .center)
        }
    }

    // MARK: 棚

    private var shelf: some View {
        HStack(spacing: 10) {
            ForEach(PieceKind.allCases, id: \.self) { kind in
                ShelfTile(kind: kind, count: model.board.shelfLeft(kind), selected: model.selected == kind)
                    .onTapGesture { model.select(kind) }
                    .gesture(
                        DragGesture(minimumDistance: 6, coordinateSpace: .named("play"))
                            .onChanged { v in
                                guard model.board.shelfLeft(kind) > 0 else { return }
                                dragKind = kind
                                dragPoint = v.location
                            }
                            .onEnded { v in
                                defer { dragKind = nil }
                                guard dragKind != nil, boardFrame.contains(v.location) else { return }
                                let cell = boardFrame.width / CGFloat(Grid.width)
                                let x = Int((v.location.x - boardFrame.minX) / cell)
                                let y = Int((v.location.y - boardFrame.minY) / cell)
                                guard x >= 0, x < Grid.width, y >= 0, y < Grid.height else { return }
                                model.selected = kind
                                model.drop(kind, at: Grid.index(x, y))
                            }
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(trf("%@ の管、残り %d", "%@ pipe, %d left", kind.name, model.board.shelfLeft(kind)))
                    .accessibilityAddTraits(model.selected == kind ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { model.select(kind) }
                    .accessibilityIdentifier("shelf.\(kind.rawValue)")
            }
            Button {
                model.hint()
            } label: {
                VStack(spacing: 2) {
                    Image(systemName: "lightbulb.fill").font(.system(size: 18, weight: .semibold))
                    Text(model.hintsLeft > 9 ? tr("ヒント", "Hint") : trf("ヒント %d", "Hint %d", model.hintsLeft))
                        .font(Theme.label(11))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundStyle(model.hintsLeft > 0 ? Theme.copperDeep : Theme.inkSoft.opacity(0.5))
                .frame(width: 64, height: 60)
                .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper))
                .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(Theme.snowDeep, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("main.hint")
        }
        .frame(height: 64)
    }
}

extension PieceKind {
    var name: String {
        switch self {
        case .straight: tr("まっすぐ", "Straight")
        case .elbow: tr("曲がり", "Bend")
        case .tee: tr("T 字", "Tee")
        }
    }
}

/// 棚の 1 枠（木の棚に銅の管）
struct ShelfTile: View {
    let kind: PieceKind
    let count: Int
    let selected: Bool
    var body: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous)
                .fill(selected ? Theme.woodLight.opacity(0.55) : Theme.paper)
                .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(selected ? Theme.copperDeep : Theme.snowDeep, lineWidth: selected ? 2.5 : 1))
            PieceIcon(kind: kind, rotation: 0, size: 46)
                .equatable()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(count > 0 ? 1 : 0.3)
            Text(verbatim: "×\(count)")
                .font(Theme.number(12))
                .foregroundStyle(count > 0 ? Theme.paper : Theme.inkSoft)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(count > 0 ? Theme.fir : Theme.snowShade))
                .offset(x: 4, y: -4)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 60)
        .scaleEffect(selected ? 1.04 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: selected)
    }
}

/// 管の絵（棚・ドラッグ中）
struct PieceIcon: View, Equatable {
    let kind: PieceKind
    let rotation: Int
    let size: CGFloat

    nonisolated static func == (a: PieceIcon, b: PieceIcon) -> Bool { a.kind == b.kind && a.rotation == b.rotation && a.size == b.size }
    var body: some View {
        Canvas { ctx, s in
            let r = CGRect(x: (s.width - size) / 2, y: (s.height - size) / 2, width: size, height: size)
            Paint.pipe(ctx, r, mask: Grid.rotate(kind.baseMask, rotation), fixed: false, water: nil)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// 斜面の盤
struct BoardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    let cell: CGFloat

    var body: some View {
        let animating = !model.still && !model.reduceMotion && !model.uiTest && model.activeSheet == nil && model.screen == .play
        ZStack(alignment: .topLeading) {
            // 雪と木は面が変わったときだけ描く
            SlopeLayer(rocks: model.puzzle.rocks, cell: cell).equatable()
            Group {
                if animating {
                    TimelineView(.animation(minimumInterval: 0.1)) { tl in
                        Canvas { ctx, _ in paint(ctx, t: tl.date.timeIntervalSinceReferenceDate, now: tl.date) }
                    }
                } else {
                    // 止めている間（撮影・UI テスト・シート・動きを減らす）は 1 回だけ描く
                    Canvas { ctx, _ in paint(ctx, t: 0, now: .distantFuture) }
                }
            }
            .accessibilityHidden(true)
            // マスを押す所（見えない）
            VStack(spacing: 0) {
                ForEach(0..<Grid.height, id: \.self) { y in
                    HStack(spacing: 0) {
                        ForEach(0..<Grid.width, id: \.self) { x in
                            let i = Grid.index(x, y)
                            // マスごとの読み上げは VoiceOver のときだけ（48 マスの要素は UI テストの問い合わせを重くする）
                            let open = voiceOver && model.puzzle.isOpenSnow(i)
                            Rectangle()
                                .fill(Color.white.opacity(0.001))
                                .frame(width: cell, height: cell)
                                .contentShape(Rectangle())
                                .onTapGesture { model.tapCell(i) }
                                .onLongPressGesture(minimumDuration: 0.45) { model.lift(i) }
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(open ? cellLabel(i) : "")
                                .accessibilityAddTraits(.isButton)
                                .accessibilityAction { model.tapCell(i) }
                                .accessibilityIdentifier("cell.\(i)")
                                .accessibilityHidden(!open)
                        }
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(Theme.snowDeep, lineWidth: 1))
        .shadow(color: Theme.firDeep.opacity(0.12), radius: 10, y: 4)
        .accessibilityElement(children: voiceOver ? .contain : .ignore)
        .accessibilityLabel(voiceOver ? "" : tr("雪山の斜面の盤", "Snowy slope board"))
        .accessibilityIdentifier("board")
    }

    private func cellLabel(_ i: Int) -> String {
        let p = model.puzzle
        let (x, y) = Grid.xy(i)
        let pos = trf("%d 列 %d 行", "Column %d, row %d", x + 1, y + 1)
        if let s = p.sources.first(where: { $0.pos == i }) {
            return pos + "、" + (s.hot ? trf("源泉 %d°", "Hot spring %d°", s.temp) : trf("沢 %d°", "Stream %d°", s.temp))
        }
        if let t = p.tubs.first(where: { $0.pos == i }) {
            return pos + "、" + trf("%@ の湯船、好み %d°", "%@'s tub, likes %d°", Animals.all[t.animal].name, t.target)
        }
        if p.rocks.contains(i) { return pos + "、" + tr("木", "Tree") }
        if let piece = model.board.pieces[i] { return pos + "、" + piece.kind.name + (piece.fixed ? tr("（動かせない）", " (fixed)") : "") }
        return pos + "、" + tr("雪", "Snow")
    }

    private func paint(_ ctx: GraphicsContext, t: Double, now: Date) {
        let board = model.board
        let p = board.puzzle
        let s = cell
        func rect(_ i: Int) -> CGRect {
            let (x, y) = Grid.xy(i)
            return CGRect(x: CGFloat(x) * s, y: CGFloat(y) * s, width: s, height: s)
        }
        // 湯の入った管（流したあと）
        let water: [Int: CellWater] = board.filled ? Flow.water(p, masks: board.masks) : [:]
        var reach = Int.max
        if let start = model.flowStart {
            reach = Int(now.timeIntervalSince(start) / 0.07)
        }
        let progress = CGFloat(t.truncatingRemainder(dividingBy: 10))
        for (c, piece) in board.pieces.sorted(by: { $0.key < $1.key }) {
            var color: Color?
            if let w = water[c], w.distance <= reach { color = Theme.water(w.temp) }
            var cctx = ctx
            if model.shakeCell == c { cctx.translateBy(x: CGFloat(sin(t * 40)) * 3, y: 0) }
            Paint.pipe(cctx, rect(c), mask: piece.mask, fixed: piece.fixed, water: color, progress: progress)
        }
        for src in p.sources {
            if src.hot { Paint.hotSpring(ctx, rect(src.pos), dir: src.dir, temp: src.temp, t: t) } else { Paint.stream(ctx, rect(src.pos), dir: src.dir, temp: src.temp, t: t) }
        }
        let live = model.showsLiveTemps ? board.readings.map(\.temp) : []
        for (i, tub) in p.tubs.enumerated() {
            let state = board.tubs[i]
            var temp: Int? = nil
            if case .bathing = state { temp = board.lastTemps[i] } else if board.filled { temp = board.lastTemps[i] }
            Paint.tub(ctx, rect(tub.pos), tub: tub, state: state, water: temp, t: t, shiver: state == .waiting)
            let r = rect(tub.pos)
            Paint.tag(ctx, temp: tub.target, at: CGPoint(x: r.midX + s * 0.24, y: r.minY + s * 0.14), size: s * 0.85)
            if state == .waiting, let v = live.indices.contains(i) ? live[i] : nil {
                Paint.tag(ctx, temp: v, at: CGPoint(x: r.midX, y: r.maxY - s * 0.1), size: s * 0.8, prefix: "→")
            }
        }
        if let h = model.hintCell {
            ctx.stroke(Path(roundedRect: rect(h).insetBy(dx: 2, dy: 2), cornerRadius: 8), with: .color(Theme.star), lineWidth: 3)
        }
        if let w = model.shakeCell {
            ctx.stroke(Path(roundedRect: rect(w).insetBy(dx: 2, dy: 2), cornerRadius: 8), with: .color(Theme.alert.opacity(0.6)), lineWidth: 2)
        }
    }
}

/// 雪の斜面と木（面が変わったときだけ描き直す）
struct SlopeLayer: View, Equatable {
    let rocks: Set<Int>
    let cell: CGFloat

    nonisolated static func == (a: SlopeLayer, b: SlopeLayer) -> Bool { a.rocks == b.rocks && a.cell == b.cell }

    var body: some View {
        Canvas { ctx, _ in
            let s = cell
            func rect(_ i: Int) -> CGRect {
                let (x, y) = Grid.xy(i)
                return CGRect(x: CGFloat(x) * s, y: CGFloat(y) * s, width: s, height: s)
            }
            for i in 0..<Grid.count { Paint.snowTile(ctx, rect(i), i) }
            for i in rocks.sorted() {
                let (x, y) = Grid.xy(i)
                let corner = (x == 0 || x == Grid.width - 1) && (y == 0 || y == Grid.height - 1)
                if !corner && i % 3 == 0 { Paint.boulder(ctx, rect(i)) } else { Paint.tree(ctx, rect(i), tall: i % 2 == 0) }
            }
        }
        .accessibilityHidden(true)
    }
}

/// 上の帯：戻る・何面目か・流せる回数
struct PlayTopBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 10) {
            Button {
                model.quit()
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.paper))
                    .overlay(Circle().stroke(Theme.snowDeep, lineWidth: 1))
            }
            .accessibilityLabel(tr("ホームへ", "Back home"))
            .accessibilityIdentifier("main.quit")
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(Theme.title(17))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(subtitle)
                    .font(Theme.label(11, .medium))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 4)
            HStack(spacing: 3) {
                ForEach(0..<Rules.flows, id: \.self) { k in
                    Image(systemName: "drop.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(k < model.board.flowsLeft ? Theme.hot : Theme.snowDeep)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(Capsule().fill(Theme.paper))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(trf("流せる回数 あと %d", "%d pours left", model.board.flowsLeft))
        }
        .frame(height: 46)
    }

    private var title: String {
        switch model.session {
        case .daily(_, let l): trf("今日の湯 %d / %d", "Today %d / %d", l + 1, Rules.puzzlesPerDay)
        case .past(let d, let l): trf("%@ の湯 %d / %d", "%@ · %d / %d", String(d.suffix(5)), l + 1, Rules.puzzlesPerDay)
        case .practice(let m): trf("練習・%@", "Practice · %@", Mountain.all[m].name)
        }
    }

    private var subtitle: String {
        trf("湯は 1 マスで %d° 冷める・±%d° で入る", "Hot water cools %d° per tile · ±%d° to soak", Rules.cool, Rules.good)
    }
}

/// 湯船ごとの好み・温度・ようす
struct TubStrip: View {
    @Environment(AppModel.self) private var model
    let compact: Bool

    var body: some View {
        let board = model.board
        let readings = board.readings
        let layout = compact ? AnyLayout(HStackLayout(spacing: 6)) : AnyLayout(VStackLayout(spacing: 8))
        layout {
            ForEach(Array(board.puzzle.tubs.enumerated()), id: \.offset) { i, tub in
                TubChip(tub: tub, state: board.tubs[i], last: board.lastTemps[i], reading: readings.indices.contains(i) ? readings[i] : nil,
                        sources: board.puzzle.sources, live: model.showsLiveTemps, compact: compact)
            }
        }
        .frame(height: compact ? 62 : nil)
    }
}

struct TubChip: View {
    let tub: Tub
    let state: TubState
    let last: Int?
    let reading: TubReading?
    let sources: [Source]
    let live: Bool
    let compact: Bool

    var body: some View {
        let animal = Animals.all[tub.animal]
        HStack(spacing: 6) {
            AnimalFace(animal: animal, mood: mood)
                .equatable()
                .frame(width: compact ? 34 : 48, height: compact ? 34 : 48)
            VStack(alignment: .leading, spacing: 1) {
                Text(animal.name)
                    .font(Theme.label(compact ? 11 : 14))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                HStack(spacing: 3) {
                    Text(tr("好み", "Likes")).font(Theme.label(10, .medium)).foregroundStyle(Theme.inkSoft)
                    Text(verbatim: "\(tub.target)°").font(Theme.number(compact ? 14 : 17)).foregroundStyle(Theme.ink)
                }
                .lineLimit(1)
                statusLine
            }
            Spacer(minLength: 0)
            if !compact { thermometer }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.radiusS + 2, style: .continuous).fill(Theme.paper))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusS + 2, style: .continuous).stroke(borderColor, lineWidth: state == .waiting ? 1 : 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
    }

    private var mood: Mood {
        switch state {
        case .bathing: .happy
        case .left: .sad
        case .waiting: .cold
        }
    }

    private var borderColor: Color {
        switch state {
        case .bathing: Theme.star
        case .left: Theme.alert.opacity(0.6)
        case .waiting: Theme.snowDeep
        }
    }

    @ViewBuilder private var statusLine: some View {
        switch state {
        case .bathing(let s):
            HStack(spacing: 1) {
                ForEach(0..<3, id: \.self) { k in
                    Image(systemName: k < s ? "star.fill" : "star").font(.system(size: 9, weight: .bold)).foregroundStyle(k < s ? Theme.star : Theme.snowDeep)
                }
            }
        case .left:
            Text(tr("帰った", "Went home")).font(Theme.label(10)).foregroundStyle(Theme.alert)
        case .waiting:
            HStack(spacing: 3) {
                // つながっている源（湯＝橙、水＝水色）
                ForEach(Array((reading?.feeds ?? []).enumerated()), id: \.offset) { _, f in
                    Circle().fill(Theme.water(sources[f.source].temp)).frame(width: 8, height: 8)
                }
                if live, let v = reading?.temp {
                    Text(verbatim: "→\(v)°").font(Theme.number(10)).foregroundStyle(Theme.copperDeep)
                } else if let last {
                    Text(trf("前 %d°", "was %d°", last)).font(Theme.number(10)).foregroundStyle(Theme.inkSoft)
                } else if (reading?.feeds ?? []).isEmpty {
                    Text(tr("湯なし", "No water")).font(Theme.label(10, .medium)).foregroundStyle(Theme.inkSoft)
                }
            }
            .lineLimit(1)
        }
    }

    /// 温度計（広い画面）：好みの幅と、見込み・前回の温度
    private var thermometer: some View {
        Canvas { ctx, size in
            let top: CGFloat = 4, bottom = size.height - 4
            func y(_ t: Int) -> CGFloat { bottom - (bottom - top) * CGFloat(min(max(t, 0), 80)) / 80 }
            let x = size.width / 2
            ctx.fill(Path(roundedRect: CGRect(x: x - 4, y: top, width: 8, height: bottom - top), cornerRadius: 4), with: .color(Theme.snowShade))
            let band = CGRect(x: x - 7, y: y(tub.target + Rules.good), width: 14, height: y(tub.target - Rules.good) - y(tub.target + Rules.good))
            ctx.fill(Path(roundedRect: band, cornerRadius: 3), with: .color(Theme.star.opacity(0.5)))
            let shown = live ? reading?.temp : last
            if let v = shown {
                ctx.fill(Path(roundedRect: CGRect(x: x - 3, y: y(v), width: 6, height: bottom - y(v)), cornerRadius: 3), with: .color(Theme.water(v)))
            }
        }
        .frame(width: 24, height: 56)
        .accessibilityHidden(true)
    }

    private var accessibility: String {
        let animal = Animals.all[tub.animal]
        var s = trf("%@、好み %d°", "%@, likes %d°", animal.name, tub.target)
        switch state {
        case .bathing(let k): s += tr("、入った 星 ", ", soaking, stars ") + "\(k)"
        case .left: s += tr("、帰った", ", went home")
        case .waiting:
            if let v = live ? reading?.temp : last { s += trf("、%d°", ", %d°", v) }
        }
        return s
    }
}

/// 一行の案内
struct BannerLine: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Text(model.banner ?? tr("管はタップで回る・長押しで棚に戻す", "Tap a pipe to turn · hold to put it back"))
            .font(Theme.label(12, .medium))
            .foregroundStyle(model.banner == nil ? Theme.inkSoft : Theme.ink)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
            .frame(height: 34)
    }
}

/// 下に固定する主なボタン
struct BottomBar: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        HStack(spacing: 8) {
            Button(tr("戻す", "Undo")) { model.undo() }
                .buttonStyle(WoodButtonStyle())
                .frame(width: 76)
                .disabled(model.history.isEmpty)
                .opacity(model.history.isEmpty ? 0.55 : 1)
                .accessibilityIdentifier("main.undo")
            Button(tr("はじめから", "Reset")) { model.resetBoard() }
                .buttonStyle(WoodButtonStyle())
                .frame(width: 96)
                .accessibilityIdentifier("play.reset")
            Button {
                model.pour()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "drop.fill")
                    Text(trf("流す（あと %d）", "Pour (%d left)", model.board.flowsLeft))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .buttonStyle(WoodButtonStyle(prominent: true))
            .frame(maxWidth: .infinity)
            .disabled(model.board.flowsLeft == 0 || model.board.finished)
            .accessibilityIdentifier("main.pour")
        }
    }
}
