import SwiftUI

/// 動物の顔の表情
enum Mood: Sendable { case calm, happy, cold, sad }

/// 雪山の部品を Canvas に描く（銅の管・木の湯船・源泉・沢・針葉樹・フェルトの動物）
enum Paint {
    static func mid(_ r: CGRect, _ d: Dir) -> CGPoint {
        switch d {
        case .n: CGPoint(x: r.midX, y: r.minY)
        case .s: CGPoint(x: r.midX, y: r.maxY)
        case .e: CGPoint(x: r.maxX, y: r.midY)
        case .w: CGPoint(x: r.minX, y: r.midY)
        }
    }

    // MARK: 雪と木

    static func snowTile(_ ctx: GraphicsContext, _ r: CGRect, _ i: Int) {
        ctx.fill(Path(r), with: .color(Theme.snow))
        // 吹きだまりの影（右下だけ少し青く）
        var shade = Path()
        shade.move(to: CGPoint(x: r.minX, y: r.maxY))
        shade.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY - r.height * 0.28), control: CGPoint(x: r.midX, y: r.maxY - r.height * 0.02))
        shade.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        shade.closeSubpath()
        ctx.fill(shade, with: .color(Theme.snowShade.opacity(0.55)))
        // 雪のきらめき（マスごとに決まった位置）
        var h = UInt64(i &* 2_654_435_761 &+ 97)
        for _ in 0..<2 {
            h = h &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let x = r.minX + CGFloat((h >> 20) % 1000) / 1000 * r.width
            let y = r.minY + CGFloat((h >> 40) % 1000) / 1000 * r.height
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)), with: .color(Theme.snowDeep.opacity(0.5)))
        }
        ctx.stroke(Path(r.insetBy(dx: 0.25, dy: 0.25)), with: .color(Theme.snowLine.opacity(0.55)), lineWidth: 0.5)
    }

    static func tree(_ ctx: GraphicsContext, _ r: CGRect, tall: Bool) {
        let s = r.width
        let base = CGPoint(x: r.midX, y: r.maxY - s * 0.12)
        ctx.fill(Path(ellipseIn: CGRect(x: base.x - s * 0.3, y: base.y - s * 0.05, width: s * 0.6, height: s * 0.12)), with: .color(Theme.snowShade))
        ctx.fill(Path(CGRect(x: base.x - s * 0.05, y: base.y - s * 0.14, width: s * 0.1, height: s * 0.16)), with: .color(Theme.woodDeep))
        let tiers = tall ? 3 : 2
        let height = s * (tall ? 0.78 : 0.6)
        for k in 0..<tiers {
            let f = CGFloat(k) / CGFloat(tiers)
            let bottom = base.y - s * 0.1 - height * f * 0.72
            let half = s * (0.34 - 0.08 * CGFloat(k))
            let top = bottom - height * 0.5
            var tri = Path()
            tri.move(to: CGPoint(x: base.x, y: top))
            tri.addLine(to: CGPoint(x: base.x + half, y: bottom))
            tri.addLine(to: CGPoint(x: base.x - half, y: bottom))
            tri.closeSubpath()
            ctx.fill(tri, with: .color(k % 2 == 0 ? Theme.fir : Theme.firDeep))
            // 雪の帽子
            var cap = Path()
            cap.move(to: CGPoint(x: base.x, y: top))
            cap.addLine(to: CGPoint(x: base.x + half * 0.45, y: top + (bottom - top) * 0.42))
            cap.addQuadCurve(to: CGPoint(x: base.x - half * 0.45, y: top + (bottom - top) * 0.42), control: CGPoint(x: base.x, y: top + (bottom - top) * 0.62))
            cap.closeSubpath()
            ctx.fill(cap, with: .color(Theme.snow))
        }
    }

    static func boulder(_ ctx: GraphicsContext, _ r: CGRect) {
        let s = r.width
        let body = CGRect(x: r.midX - s * 0.34, y: r.midY - s * 0.16, width: s * 0.68, height: s * 0.44)
        ctx.fill(Path(ellipseIn: body.offsetBy(dx: 0, dy: s * 0.05)), with: .color(Theme.snowShade))
        ctx.fill(Path(roundedRect: body, cornerRadius: s * 0.2), with: .color(Theme.stone))
        ctx.fill(Path(roundedRect: CGRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), cornerRadius: s * 0.16), with: .color(Theme.stoneDeep.opacity(0.35)))
        var cap = Path()
        cap.addRoundedRect(in: CGRect(x: body.minX + s * 0.04, y: body.minY - s * 0.04, width: body.width - s * 0.08, height: s * 0.16), cornerSize: CGSize(width: s * 0.08, height: s * 0.08))
        ctx.fill(cap, with: .color(Theme.snow))
    }

    // MARK: 管

    static func pipePath(_ mask: Int, in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY)
        let dirs = Dir.allCases.filter { Grid.has(mask, $0) }
        var p = Path()
        if dirs.count == 2 && mask != 5 && mask != 10 {
            p.move(to: mid(r, dirs[0]))
            p.addQuadCurve(to: mid(r, dirs[1]), control: c)
        } else {
            for d in dirs {
                p.move(to: c)
                p.addLine(to: mid(r, d))
            }
        }
        return p
    }

    /// 銅の管。water があれば中の湯を見せる。fixed は木の輪（回せるが動かせない）
    static func pipe(_ ctx: GraphicsContext, _ r: CGRect, mask: Int, fixed: Bool, water: Color?, progress: CGFloat = 1) {
        let w = r.width * 0.3
        let path = pipePath(mask, in: r)
        var shadow = ctx
        shadow.translateBy(x: 0, y: w * 0.18)
        shadow.stroke(path, with: .color(Theme.snowDeep.opacity(0.7)), style: StrokeStyle(lineWidth: w + 2, lineCap: .butt, lineJoin: .round))
        ctx.stroke(path, with: .color(Theme.copperDeep), style: StrokeStyle(lineWidth: w + 3, lineCap: .butt, lineJoin: .round))
        ctx.stroke(path, with: .color(Theme.copper), style: StrokeStyle(lineWidth: w, lineCap: .butt, lineJoin: .round))
        if mask.nonzeroBitCount >= 3 {
            let hub = CGRect(x: r.midX - w * 0.72, y: r.midY - w * 0.72, width: w * 1.44, height: w * 1.44)
            ctx.fill(Path(ellipseIn: hub), with: .color(Theme.copperDeep))
            ctx.fill(Path(ellipseIn: hub.insetBy(dx: 1.5, dy: 1.5)), with: .color(Theme.copper))
        }
        if let water {
            // 管の中の湯：濃い銅の溝の中に、温度の色の湯と白い流れ
            ctx.stroke(path, with: .color(Theme.firDeep.opacity(0.85)), style: StrokeStyle(lineWidth: w * 0.66, lineCap: .butt, lineJoin: .round))
            ctx.stroke(path, with: .color(water), style: StrokeStyle(lineWidth: w * 0.5, lineCap: .butt, lineJoin: .round))
            var shine = ctx
            shine.opacity = 0.85
            shine.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: w * 0.13, lineCap: .round, lineJoin: .round, dash: [w * 0.45, w * 0.8], dashPhase: -progress * w * 4))
        } else {
            var hi = ctx
            hi.translateBy(x: -w * 0.16, y: -w * 0.16)
            hi.opacity = 0.75
            hi.stroke(path, with: .color(Theme.copperLight), style: StrokeStyle(lineWidth: w * 0.22, lineCap: .butt, lineJoin: .round))
        }
        // つなぎ目のつば
        for d in Dir.allCases where Grid.has(mask, d) {
            let m = mid(r, d)
            let t: CGFloat = 4
            let rect: CGRect = (d == .n || d == .s)
                ? CGRect(x: m.x - w / 2 - 3, y: d == .n ? m.y : m.y - t, width: w + 6, height: t)
                : CGRect(x: d == .w ? m.x : m.x - t, y: m.y - w / 2 - 3, width: t, height: w + 6)
            ctx.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(Theme.copperDeep))
        }
        if fixed {
            let ring = CGRect(x: r.midX - w * 0.42, y: r.midY - w * 0.42, width: w * 0.84, height: w * 0.84)
            ctx.fill(Path(ellipseIn: ring), with: .color(Theme.woodLight))
            ctx.stroke(Path(ellipseIn: ring), with: .color(Theme.woodDeep), lineWidth: 1.5)
            ctx.fill(Path(ellipseIn: ring.insetBy(dx: w * 0.28, dy: w * 0.28)), with: .color(Theme.woodDeep))
        }
    }

    // MARK: 湯気

    static func steam(_ ctx: GraphicsContext, base: CGPoint, height: CGFloat, spread: CGFloat, t: Double, count: Int = 3) {
        for k in 0..<count {
            let x0 = base.x + (CGFloat(k) - CGFloat(count - 1) / 2) * spread
            var p = Path()
            let steps = 10
            for j in 0...steps {
                let f = CGFloat(j) / CGFloat(steps)
                let y = base.y - f * height
                let x = x0 + sin(Double(f) * 5 + t * 2.4 + Double(k) * 1.7) * Double(spread * 0.25 * (0.4 + f))
                if j == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
            }
            var c = ctx
            c.opacity = 0.75
            c.stroke(p, with: .color(.white), style: StrokeStyle(lineWidth: max(1.5, spread * 0.22), lineCap: .round))
        }
    }

    // MARK: 源泉・沢

    static func hotSpring(_ ctx: GraphicsContext, _ r: CGRect, dir: Dir, temp: Int, t: Double) {
        let s = r.width
        let stub = Path { p in
            p.move(to: CGPoint(x: r.midX, y: r.midY))
            p.addLine(to: mid(r, dir))
        }
        ctx.stroke(stub, with: .color(Theme.copperDeep), style: StrokeStyle(lineWidth: s * 0.3 + 3))
        ctx.stroke(stub, with: .color(Theme.copper), style: StrokeStyle(lineWidth: s * 0.3))
        ctx.stroke(stub, with: .color(Theme.water(temp)), style: StrokeStyle(lineWidth: s * 0.15))
        let pool = CGRect(x: r.midX - s * 0.38, y: r.midY - s * 0.26, width: s * 0.76, height: s * 0.42)
        ctx.fill(Path(ellipseIn: pool.insetBy(dx: -s * 0.05, dy: -s * 0.05)), with: .color(Theme.stoneDeep))
        ctx.fill(Path(ellipseIn: pool.insetBy(dx: -s * 0.02, dy: -s * 0.02)), with: .color(Theme.stone))
        ctx.fill(Path(ellipseIn: pool.insetBy(dx: s * 0.04, dy: s * 0.04)), with: .color(Theme.water(temp)))
        ctx.fill(Path(ellipseIn: CGRect(x: pool.midX - s * 0.14, y: pool.midY - s * 0.08, width: s * 0.18, height: s * 0.06)), with: .color(.white.opacity(0.5)))
        // 石のふち
        for k in 0..<5 {
            let a = Double(k) / 5 * .pi * 2 + 0.4
            let p = CGPoint(x: pool.midX + cos(a) * pool.width * 0.52, y: pool.midY + sin(a) * pool.height * 0.55)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - s * 0.06, y: p.y - s * 0.045, width: s * 0.12, height: s * 0.09)), with: .color(Theme.stone))
        }
        steam(ctx, base: CGPoint(x: pool.midX, y: pool.midY - s * 0.05), height: s * 0.36, spread: s * 0.14, t: t)
        tag(ctx, temp: temp, at: CGPoint(x: r.midX, y: r.maxY - s * 0.13), size: s)
    }

    static func stream(_ ctx: GraphicsContext, _ r: CGRect, dir: Dir, temp: Int, t: Double) {
        let s = r.width
        let stub = Path { p in
            p.move(to: CGPoint(x: r.midX, y: r.midY))
            p.addLine(to: mid(r, dir))
        }
        ctx.stroke(stub, with: .color(Theme.copperDeep), style: StrokeStyle(lineWidth: s * 0.3 + 3))
        ctx.stroke(stub, with: .color(Theme.copper), style: StrokeStyle(lineWidth: s * 0.3))
        ctx.stroke(stub, with: .color(Theme.water(temp)), style: StrokeStyle(lineWidth: s * 0.15))
        // 外側のふちを流れる沢（縦の帯）
        let outerLeft = dir == .e
        let bandX = outerLeft ? r.minX : r.maxX - s * 0.46
        let band = CGRect(x: bandX, y: r.minY, width: s * 0.46, height: r.height)
        var wave = Path()
        let edgeX = outerLeft ? band.maxX : band.minX
        wave.move(to: CGPoint(x: outerLeft ? band.minX : band.maxX, y: band.minY))
        wave.addLine(to: CGPoint(x: edgeX, y: band.minY))
        for j in 0...8 {
            let f = CGFloat(j) / 8
            let x = edgeX + CGFloat(sin(Double(f) * 9 + 0.6)) * s * 0.04
            wave.addLine(to: CGPoint(x: x, y: band.minY + f * band.height))
        }
        wave.addLine(to: CGPoint(x: outerLeft ? band.minX : band.maxX, y: band.maxY))
        wave.closeSubpath()
        ctx.fill(wave, with: .color(Theme.water(temp)))
        for k in 0..<3 {
            let y = band.minY + (CGFloat(k) + 0.5) / 3 * band.height + CGFloat(sin(t * 1.5 + Double(k))) * 2
            var ripple = Path()
            ripple.move(to: CGPoint(x: band.minX + s * 0.08, y: y))
            ripple.addQuadCurve(to: CGPoint(x: band.maxX - s * 0.08, y: y), control: CGPoint(x: band.midX, y: y - s * 0.06))
            ctx.stroke(ripple, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        }
        // 氷のかけら
        let ice = CGRect(x: band.midX - s * 0.06, y: r.minY + s * 0.12, width: s * 0.13, height: s * 0.09)
        ctx.fill(Path(roundedRect: ice, cornerRadius: 2), with: .color(.white.opacity(0.9)))
        // 取り口の木の枠
        let box = CGRect(x: r.midX - s * 0.2, y: r.midY - s * 0.2, width: s * 0.4, height: s * 0.4)
        ctx.fill(Path(roundedRect: box, cornerRadius: 4), with: .color(Theme.wood))
        ctx.fill(Path(roundedRect: box.insetBy(dx: s * 0.07, dy: s * 0.07), cornerRadius: 3), with: .color(Theme.water(temp)))
        ctx.stroke(Path(roundedRect: box, cornerRadius: 4), with: .color(Theme.woodDeep), lineWidth: 1.5)
        tag(ctx, temp: temp, at: CGPoint(x: r.midX + (outerLeft ? s * 0.12 : -s * 0.12), y: r.maxY - s * 0.13), size: s)
    }

    /// 温度の札
    static func tag(_ ctx: GraphicsContext, temp: Int, at p: CGPoint, size s: CGFloat, prefix: String = "") {
        let text = ctx.resolve(Text(verbatim: prefix + "\(temp)°").font(.system(size: max(10, s * 0.2), weight: .bold, design: .rounded)).foregroundColor(Theme.ink))
        let m = text.measure(in: CGSize(width: 200, height: 40))
        let box = CGRect(x: p.x - m.width / 2 - 5, y: p.y - m.height / 2 - 1.5, width: m.width + 10, height: m.height + 3)
        ctx.fill(Path(roundedRect: box, cornerRadius: box.height / 2), with: .color(Theme.paper))
        ctx.stroke(Path(roundedRect: box, cornerRadius: box.height / 2), with: .color(Theme.water(temp)), lineWidth: 1.5)
        ctx.draw(text, at: p)
    }

    // MARK: 湯船

    /// 木の湯船（動物も描く）
    static func tub(_ ctx: GraphicsContext, _ r: CGRect, tub: Tub, state: TubState, water: Int?, t: Double, shiver: Bool) {
        let s = r.width
        let stub = Path { p in
            p.move(to: CGPoint(x: r.midX, y: r.midY))
            p.addLine(to: mid(r, tub.dir))
        }
        ctx.stroke(stub, with: .color(Theme.copperDeep), style: StrokeStyle(lineWidth: s * 0.3 + 3))
        ctx.stroke(stub, with: .color(Theme.copper), style: StrokeStyle(lineWidth: s * 0.3))
        let animal = Animals.all[tub.animal]
        let rim = CGRect(x: r.midX - s * 0.4, y: r.midY - s * 0.06, width: s * 0.8, height: s * 0.24)
        let body = CGRect(x: rim.minX + s * 0.02, y: rim.midY, width: rim.width - s * 0.04, height: s * 0.32)
        ctx.fill(Path(ellipseIn: body.offsetBy(dx: 0, dy: s * 0.06).insetBy(dx: -s * 0.02, dy: s * 0.08)), with: .color(Theme.snowShade))
        // 胴（板の並び）
        let bodyPath = Path(roundedRect: body, cornerRadii: RectangleCornerRadii(topLeading: 0, bottomLeading: s * 0.12, bottomTrailing: s * 0.12, topTrailing: 0))
        ctx.fill(bodyPath, with: .color(Theme.wood))
        for k in 1..<6 {
            let x = body.minX + body.width * CGFloat(k) / 6
            ctx.stroke(Path { p in p.move(to: CGPoint(x: x, y: body.minY)); p.addLine(to: CGPoint(x: x, y: body.maxY - 2)) }, with: .color(Theme.woodDeep.opacity(0.35)), lineWidth: 1)
        }
        // 銅のたが
        for f in [0.35, 0.78] {
            let y = body.minY + body.height * f
            ctx.fill(Path(CGRect(x: body.minX, y: y, width: body.width, height: 2.5)), with: .color(Theme.copperDeep))
        }
        // ふちと湯
        ctx.fill(Path(ellipseIn: rim), with: .color(Theme.woodDeep))
        let inner = rim.insetBy(dx: s * 0.04, dy: s * 0.035)
        let waterColor: Color = water.map { Theme.water($0) } ?? Theme.woodDeep.opacity(0.6)
        ctx.fill(Path(ellipseIn: inner), with: .color(waterColor))
        switch state {
        case .bathing:
            // 湯につかった顔
            animalFace(ctx, animal, center: CGPoint(x: r.midX, y: inner.midY - s * 0.08), radius: s * 0.22, mood: .happy)
            ctx.fill(Path(ellipseIn: CGRect(x: inner.minX + s * 0.05, y: inner.midY - s * 0.005, width: inner.width - s * 0.1, height: inner.height * 0.55)), with: .color(waterColor))
            ctx.stroke(Path(ellipseIn: rim), with: .color(Theme.woodDeep), lineWidth: 2)
            steam(ctx, base: CGPoint(x: r.midX, y: inner.minY - s * 0.12), height: s * 0.28, spread: s * 0.16, t: t, count: 2)
        case .waiting:
            let dx = shiver ? CGFloat(sin(t * 30)) * 1.2 : 0
            animalFace(ctx, animal, center: CGPoint(x: r.midX - s * 0.2 + dx, y: r.minY + s * 0.27), radius: s * 0.2, mood: .cold)
        case .left:
            // 帰ったあとの足あと
            for k in 0..<3 {
                let p = CGPoint(x: r.midX - s * 0.18 + CGFloat(k) * s * 0.17, y: r.minY + s * 0.18 + CGFloat(k % 2) * s * 0.06)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: s * 0.07, height: s * 0.09)), with: .color(Theme.snowDeep))
            }
        }
    }

    // MARK: 動物（フェルトの丸い顔）

    static func animalFace(_ ctx: GraphicsContext, _ a: Animal, center c: CGPoint, radius r: CGFloat, mood: Mood) {
        let fur = Color(hex: a.fur), face = Color(hex: a.face), accent = Color(hex: a.accent)
        // 耳
        switch a.ears {
        case .round:
            for sx in [-1.0, 1.0] {
                let e = CGRect(x: c.x + sx * r * 0.68 - r * 0.32, y: c.y - r * 0.98, width: r * 0.64, height: r * 0.64)
                ctx.fill(Path(ellipseIn: e), with: .color(fur))
                ctx.fill(Path(ellipseIn: e.insetBy(dx: r * 0.14, dy: r * 0.14)), with: .color(accent.opacity(0.35)))
            }
        case .pointy:
            for sx in [-1.0, 1.0] {
                var p = Path()
                p.move(to: CGPoint(x: c.x + sx * r * 0.25, y: c.y - r * 0.8))
                p.addLine(to: CGPoint(x: c.x + sx * r * 0.82, y: c.y - r * 1.25))
                p.addLine(to: CGPoint(x: c.x + sx * r * 0.9, y: c.y - r * 0.35))
                p.closeSubpath()
                ctx.fill(p, with: .color(fur))
            }
        case .long:
            for sx in [-1.0, 1.0] {
                var e = ctx
                e.translateBy(x: c.x + sx * r * 0.42, y: c.y - r * 1.05)
                e.rotate(by: .degrees(sx * 14))
                e.fill(Path(ellipseIn: CGRect(x: -r * 0.2, y: -r * 0.6, width: r * 0.4, height: r * 1.1)), with: .color(fur))
                e.fill(Path(ellipseIn: CGRect(x: -r * 0.09, y: -r * 0.45, width: r * 0.18, height: r * 0.8)), with: .color(accent.opacity(0.3)))
            }
        case .antler:
            for sx in [-1.0, 1.0] {
                var p = Path()
                p.move(to: CGPoint(x: c.x + sx * r * 0.4, y: c.y - r * 0.75))
                p.addLine(to: CGPoint(x: c.x + sx * r * 0.8, y: c.y - r * 1.5))
                p.move(to: CGPoint(x: c.x + sx * r * 0.62, y: c.y - r * 1.12))
                p.addLine(to: CGPoint(x: c.x + sx * r * 1.05, y: c.y - r * 1.2))
                p.move(to: CGPoint(x: c.x + sx * r * 0.72, y: c.y - r * 1.32))
                p.addLine(to: CGPoint(x: c.x + sx * r * 0.55, y: c.y - r * 1.65))
                ctx.stroke(p, with: .color(Theme.woodDeep), style: StrokeStyle(lineWidth: r * 0.14, lineCap: .round, lineJoin: .round))
            }
        case .tiny:
            for sx in [-1.0, 1.0] {
                let e = CGRect(x: c.x + sx * r * 0.7 - r * 0.2, y: c.y - r * 0.85, width: r * 0.4, height: r * 0.36)
                ctx.fill(Path(ellipseIn: e), with: .color(fur))
            }
        case .horn:
            for sx in [-1.0, 1.0] {
                var p = Path()
                p.move(to: CGPoint(x: c.x + sx * r * 0.2, y: c.y - r * 0.75))
                p.addQuadCurve(to: CGPoint(x: c.x + sx * r * 1.05, y: c.y - r * 0.3), control: CGPoint(x: c.x + sx * r * 1.0, y: c.y - r * 1.05))
                ctx.stroke(p, with: .color(accent), style: StrokeStyle(lineWidth: r * 0.2, lineCap: .round))
            }
        case .none:
            break
        }
        // 頭（フェルトの粒）
        let head = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
        ctx.fill(Path(ellipseIn: head.offsetBy(dx: 0, dy: r * 0.08)), with: .color(.black.opacity(0.08)))
        ctx.fill(Path(ellipseIn: head), with: .color(fur))
        var h = UInt64(a.id &* 7_919 &+ 13)
        for _ in 0..<9 {
            h = h &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let ang = Double((h >> 24) % 628) / 100
            let dist = Double((h >> 44) % 80) / 100 * Double(r)
            let p = CGPoint(x: c.x + CGFloat(cos(ang) * dist), y: c.y + CGFloat(sin(ang) * dist))
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 1, y: p.y - 1, width: 2, height: 2)), with: .color(.white.opacity(0.18)))
        }
        // 顔のまわり
        let muzzle = CGRect(x: c.x - r * 0.62, y: c.y - r * 0.12, width: r * 1.24, height: r * 0.92)
        ctx.fill(Path(ellipseIn: muzzle), with: .color(face))
        if a.mask {
            for sx in [-1.0, 1.0] {
                ctx.fill(Path(ellipseIn: CGRect(x: c.x + sx * r * 0.38 - r * 0.24, y: c.y - r * 0.28, width: r * 0.48, height: r * 0.36)), with: .color(accent.opacity(0.85)))
            }
        }
        // 目
        let eyeColor = Theme.ink
        for sx in [-1.0, 1.0] {
            let e = CGPoint(x: c.x + sx * r * 0.38, y: c.y - r * 0.1)
            switch mood {
            case .happy:
                var p = Path()
                p.move(to: CGPoint(x: e.x - r * 0.13, y: e.y + r * 0.02))
                p.addQuadCurve(to: CGPoint(x: e.x + r * 0.13, y: e.y + r * 0.02), control: CGPoint(x: e.x, y: e.y - r * 0.14))
                ctx.stroke(p, with: .color(a.mask ? .white : eyeColor), style: StrokeStyle(lineWidth: max(1.2, r * 0.08), lineCap: .round))
            case .sad:
                ctx.fill(Path(ellipseIn: CGRect(x: e.x - r * 0.07, y: e.y, width: r * 0.14, height: r * 0.14)), with: .color(a.mask ? .white : eyeColor))
                var brow = Path()
                brow.move(to: CGPoint(x: e.x - sx * r * 0.14, y: e.y - r * 0.16))
                brow.addLine(to: CGPoint(x: e.x + sx * r * 0.1, y: e.y - r * 0.08))
                ctx.stroke(brow, with: .color(eyeColor), lineWidth: max(1, r * 0.06))
            case .calm, .cold:
                ctx.fill(Path(ellipseIn: CGRect(x: e.x - r * 0.08, y: e.y - r * 0.08, width: r * 0.16, height: r * 0.17)), with: .color(a.mask ? .white : eyeColor))
                ctx.fill(Path(ellipseIn: CGRect(x: e.x - r * 0.02, y: e.y - r * 0.06, width: r * 0.05, height: r * 0.05)), with: .color(.white))
            }
        }
        // ほお
        for sx in [-1.0, 1.0] {
            let color: Color = mood == .cold ? Theme.cool : Color(hex: 0xF0A3A0)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x + sx * r * 0.62 - r * 0.15, y: c.y + r * 0.15, width: r * 0.3, height: r * 0.18)), with: .color(color.opacity(0.6)))
        }
        // 口もと
        switch a.snout {
        case .beak:
            var p = Path()
            p.move(to: CGPoint(x: c.x - r * 0.16, y: c.y + r * 0.12))
            p.addLine(to: CGPoint(x: c.x + r * 0.16, y: c.y + r * 0.12))
            p.addLine(to: CGPoint(x: c.x, y: c.y + r * 0.42))
            p.closeSubpath()
            ctx.fill(p, with: .color(accent))
        case .bill:
            ctx.fill(Path(roundedRect: CGRect(x: c.x - r * 0.3, y: c.y + r * 0.1, width: r * 0.6, height: r * 0.26), cornerRadius: r * 0.13), with: .color(accent))
        case .nose:
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.1, y: c.y + r * 0.1, width: r * 0.2, height: r * 0.14)), with: .color(accent))
            mouth(ctx, c, r)
        case .muzzle:
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.3, y: c.y + r * 0.06, width: r * 0.6, height: r * 0.4)), with: .color(.white.opacity(0.35)))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.12, y: c.y + r * 0.08, width: r * 0.24, height: r * 0.16)), with: .color(accent))
            mouth(ctx, c, r)
        case .flat:
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.34, y: c.y + r * 0.06, width: r * 0.68, height: r * 0.4)), with: .color(accent.opacity(0.45)))
            for sx in [-1.0, 1.0] {
                ctx.fill(Path(ellipseIn: CGRect(x: c.x + sx * r * 0.12 - r * 0.04, y: c.y + r * 0.16, width: r * 0.08, height: r * 0.08)), with: .color(Theme.ink.opacity(0.7)))
            }
        }
        if mood == .cold {
            // ふるえる線
            for sx in [-1.0, 1.0] {
                var p = Path()
                p.move(to: CGPoint(x: c.x + sx * r * 1.15, y: c.y - r * 0.3))
                p.addLine(to: CGPoint(x: c.x + sx * r * 1.3, y: c.y - r * 0.15))
                p.addLine(to: CGPoint(x: c.x + sx * r * 1.15, y: c.y))
                ctx.stroke(p, with: .color(Theme.cool), style: StrokeStyle(lineWidth: max(1, r * 0.07), lineCap: .round))
            }
        }
    }

    private static func mouth(_ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat) {
        var p = Path()
        p.move(to: CGPoint(x: c.x - r * 0.12, y: c.y + r * 0.3))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r * 0.28), control: CGPoint(x: c.x - r * 0.06, y: c.y + r * 0.36))
        p.addQuadCurve(to: CGPoint(x: c.x + r * 0.12, y: c.y + r * 0.3), control: CGPoint(x: c.x + r * 0.06, y: c.y + r * 0.36))
        ctx.stroke(p, with: .color(Theme.ink.opacity(0.7)), style: StrokeStyle(lineWidth: max(1, r * 0.06), lineCap: .round))
    }

    // MARK: 空と山

    static func ridges(_ ctx: GraphicsContext, _ size: CGSize) {
        var far = Path()
        far.move(to: CGPoint(x: 0, y: size.height))
        let peaks: [(CGFloat, CGFloat)] = [(0, 0.62), (0.18, 0.34), (0.32, 0.5), (0.52, 0.18), (0.7, 0.44), (0.86, 0.3), (1, 0.52)]
        for (x, y) in peaks { far.addLine(to: CGPoint(x: x * size.width, y: y * size.height)) }
        far.addLine(to: CGPoint(x: size.width, y: size.height))
        far.closeSubpath()
        ctx.fill(far, with: .color(Theme.ridgeFar))
        // 山頂の雪
        var caps = Path()
        caps.move(to: CGPoint(x: 0.45 * size.width, y: 0.27 * size.height))
        caps.addLine(to: CGPoint(x: 0.52 * size.width, y: 0.18 * size.height))
        caps.addLine(to: CGPoint(x: 0.6 * size.width, y: 0.29 * size.height))
        caps.addLine(to: CGPoint(x: 0.55 * size.width, y: 0.26 * size.height))
        caps.addLine(to: CGPoint(x: 0.51 * size.width, y: 0.3 * size.height))
        caps.closeSubpath()
        ctx.fill(caps, with: .color(.white.opacity(0.9)))
        var near = Path()
        near.move(to: CGPoint(x: 0, y: size.height))
        near.addLine(to: CGPoint(x: 0, y: size.height * 0.78))
        near.addQuadCurve(to: CGPoint(x: size.width * 0.55, y: size.height * 0.7), control: CGPoint(x: size.width * 0.25, y: size.height * 0.6))
        near.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.66), control: CGPoint(x: size.width * 0.8, y: size.height * 0.78))
        near.addLine(to: CGPoint(x: size.width, y: size.height))
        near.closeSubpath()
        ctx.fill(near, with: .color(Theme.ridgeNear))
        // 尾根の針葉樹
        for k in 0..<5 {
            let x = size.width * (0.58 + CGFloat(k) * 0.09)
            let base = size.height * (0.8 - CGFloat(k % 3) * 0.03)
            let h = size.height * (0.12 + CGFloat((k * 7) % 4) * 0.02)
            var tri = Path()
            tri.move(to: CGPoint(x: x, y: base - h))
            tri.addLine(to: CGPoint(x: x + h * 0.32, y: base))
            tri.addLine(to: CGPoint(x: x - h * 0.32, y: base))
            tri.closeSubpath()
            ctx.fill(tri, with: .color(k % 2 == 0 ? Theme.fir : Theme.firLight))
        }
    }
}

/// 動物の顔（図鑑・結果・湯船の札）
struct AnimalFace: View, Equatable {
    let animal: Animal
    let mood: Mood
    let locked: Bool

    init(animal: Animal, mood: Mood = .calm, locked: Bool = false) {
        self.animal = animal
        self.mood = mood
        self.locked = locked
    }

    nonisolated static func == (a: AnimalFace, b: AnimalFace) -> Bool { a.animal.id == b.animal.id && a.mood == b.mood && a.locked == b.locked }

    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width, size.height) * 0.3
            let c = CGPoint(x: size.width / 2, y: size.height * 0.56)
            if locked {
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(Theme.snowDeep.opacity(0.6)))
                let q = ctx.resolve(Text(verbatim: "?").font(.system(size: r, weight: .heavy, design: .rounded)).foregroundColor(Theme.paper))
                ctx.draw(q, at: c)
            } else {
                Paint.animalFace(ctx, animal, center: c, radius: r, mood: mood)
            }
        }
        .accessibilityHidden(true)
    }
}

/// 空と雪山（ホームの上・案内）
struct SkyBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.skyTop, Theme.skyMid, Theme.skyLow], startPoint: .top, endPoint: .bottom)
            Canvas { ctx, size in Paint.ridges(ctx, size) }
        }
        .accessibilityHidden(true)
    }
}
