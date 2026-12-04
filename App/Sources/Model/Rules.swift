import Foundation

// 配管と湯の決まり（画面から切り離してテストする）。
// 参照の試作（Python）と同じ乱数・同じ手順で作るので、同じ種なら同じ面になる。
//
// - 上の源泉（58〜94°）と横の沢（4〜16°）を管でつなぎ、湯船に引く
// - 湯船につながった源の湯と水は、同じ量ずつ混ざる（平均）
// - 湯は 1 マス流れるごとに 2° 冷める（5° より下にはならない）。沢の水は冷めない
// - 好みの ±3° で入湯（±1 ★3・±2 ★2・±3 ★1）。±10° を超えると帰る

/// 決まった種から同じ並びを出す乱数（SplitMix64）
struct SeededRandom: Sendable {
    var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func int(_ n: Int) -> Int { Int(next() % UInt64(n)) }
    mutating func double() -> Double { Double(next() >> 11) * 0x1.0p-53 }

    /// 先頭から k 個を選ぶ（Fisher–Yates を途中まで）
    mutating func sample<T>(_ list: [T], _ k: Int) -> [T] {
        var a = list
        for i in 0..<k {
            let j = i + int(a.count - i)
            a.swapAt(i, j)
        }
        return Array(a.prefix(k))
    }

    mutating func shuffled<T>(_ list: [T]) -> [T] { sample(list, list.count) }
}

/// 管の口の向き（ビット）
enum Dir: Int, CaseIterable, Sendable {
    case n = 1, e = 2, s = 4, w = 8

    var opposite: Dir {
        switch self {
        case .n: .s
        case .s: .n
        case .e: .w
        case .w: .e
        }
    }

    var dx: Int { self == .e ? 1 : (self == .w ? -1 : 0) }
    var dy: Int { self == .s ? 1 : (self == .n ? -1 : 0) }
}

/// 管の形
enum PieceKind: Int, Codable, CaseIterable, Sendable {
    case straight = 0, elbow = 1, tee = 2

    var baseMask: Int {
        switch self {
        case .straight: Dir.n.rawValue | Dir.s.rawValue
        case .elbow: Dir.n.rawValue | Dir.e.rawValue
        case .tee: Dir.n.rawValue | Dir.e.rawValue | Dir.s.rawValue
        }
    }

    static func of(mask: Int) -> PieceKind? {
        switch mask.nonzeroBitCount {
        case 3: .tee
        case 2: (mask == 5 || mask == 10) ? .straight : .elbow
        default: nil
        }
    }

    /// その形で mask になる回し方（0〜3）
    func rotation(for mask: Int) -> Int? {
        (0..<4).first { Grid.rotate(baseMask, $0) == mask }
    }
}

enum Grid {
    static let width = 6
    static let height = 8
    static var count: Int { width * height }

    static func index(_ x: Int, _ y: Int) -> Int { y * width + x }
    static func xy(_ i: Int) -> (x: Int, y: Int) { (i % width, i / width) }

    static func neighbor(_ i: Int, _ d: Dir) -> Int? {
        let (x, y) = xy(i)
        let nx = x + d.dx, ny = y + d.dy
        guard nx >= 0, nx < width, ny >= 0, ny < height else { return nil }
        return index(nx, ny)
    }

    /// 時計回りに r 回（90° ずつ）回す
    static func rotate(_ mask: Int, _ r: Int) -> Int {
        var m = mask
        for _ in 0..<((r % 4 + 4) % 4) { m = ((m << 1) | (m >> 3)) & 15 }
        return m
    }

    static func has(_ mask: Int, _ d: Dir) -> Bool { mask & d.rawValue != 0 }
}

/// 決まりの数
enum Rules {
    /// 湯が 1 マスで冷める温度
    static let cool = 2
    /// 湯はこれより下に冷めない
    static let floor = 5
    /// 入湯できる幅（±）
    static let good = 3
    /// これを超えてずれると帰る（±）
    static let leave = 10
    /// 1 面で流せる回数
    static let flows = 3
    /// 面の湯船の温度の上限
    static let maxTarget = 46
    static let hotTemps = [58, 64, 70, 76, 82, 88, 94]
    static let coldTemps = [4, 8, 12, 16]
    /// 何面目か → (源泉, 沢, 湯船)
    static let layouts: [(hot: Int, cold: Int, tubs: Int)] = [(1, 1, 1), (1, 2, 2), (2, 1, 2), (2, 2, 2), (2, 2, 3)]
    static let puzzlesPerDay = 5

    /// 源から d マス流れて着いた温度
    static func arrive(_ s: Source, _ d: Int) -> Int {
        s.hot ? max(floor, s.temp - cool * d) : s.temp
    }

    /// 同じ量ずつ混ぜた温度（四捨五入）
    static func mix(_ values: [Int]) -> Int {
        let k = values.count
        return (2 * values.reduce(0, +) + k) / (2 * k)
    }

    /// ずれから星（0 は入れない）
    static func stars(_ diff: Int) -> Int {
        switch abs(diff) {
        case 0...1: 3
        case 2: 2
        case 3: 1
        default: 0
        }
    }
}

/// 源（源泉＝湯、沢＝水）
struct Source: Equatable, Hashable, Sendable {
    var pos: Int
    var dir: Dir
    var hot: Bool
    var temp: Int
    var entry: Int { Grid.neighbor(pos, dir) ?? pos }
}

/// 湯船（動物が入る）
struct Tub: Equatable, Hashable, Sendable {
    var pos: Int
    var dir: Dir
    var target: Int
    var animal: Int
    var entry: Int { Grid.neighbor(pos, dir) ?? pos }
}

/// 置いた管
struct Piece: Equatable, Hashable, Codable, Sendable {
    var kind: PieceKind
    var rotation: Int
    /// はじめから置いてある管（回せるが、動かせない）
    var fixed: Bool
    var mask: Int { Grid.rotate(kind.baseMask, rotation) }
}

/// 1 面
struct Puzzle: Equatable, Sendable {
    var seed: UInt64
    var level: Int
    var sources: [Source]
    var tubs: [Tub]
    var rocks: Set<Int>
    /// 答えの配管（マス → 口のビット）
    var solution: [Int: Int]
    /// はじめから置いてある管（回し方はずらしてある）
    var fixed: [Int: Piece]
    /// 下の棚（置ける管）
    var shelf: [PieceKind]
    var attempts: Int

    var terminals: [Int: Int] {
        var t: [Int: Int] = [:]
        for s in sources { t[s.pos] = s.dir.rawValue }
        for b in tubs { t[b.pos] = b.dir.rawValue }
        return t
    }

    func isOpenSnow(_ i: Int) -> Bool {
        !rocks.contains(i) && terminals[i] == nil
    }
}

/// 流した結果（湯船ごと）
struct TubReading: Equatable, Sendable {
    /// つながっている源（源の番号, 管のマス数）
    var feeds: [(source: Int, distance: Int)]
    /// 着いた温度（つながっていなければ nil）
    var temp: Int?

    static func == (a: TubReading, b: TubReading) -> Bool {
        a.temp == b.temp && a.feeds.map(\.source) == b.feeds.map(\.source) && a.feeds.map(\.distance) == b.feeds.map(\.distance)
    }
}

enum Flow {
    /// 管の口のビット（マス → mask）から、湯船ごとにつながった源と温度を出す
    static func readings(_ p: Puzzle, masks: [Int: Int]) -> [TubReading] {
        let term = p.terminals
        func maskAt(_ c: Int) -> Int { term[c] ?? masks[c] ?? 0 }
        var tubIndex: [Int: Int] = [:]
        for (i, t) in p.tubs.enumerated() { tubIndex[t.pos] = i }
        var feeds: [[(source: Int, distance: Int)]] = Array(repeating: [], count: p.tubs.count)
        for (si, s) in p.sources.enumerated() {
            var dist: [Int: Int] = [s.pos: 0]
            var queue = [s.pos]
            var head = 0
            while head < queue.count {
                let c = queue[head]
                head += 1
                if c != s.pos && term[c] != nil { continue }
                let m = maskAt(c)
                for d in Dir.allCases where Grid.has(m, d) {
                    guard let n = Grid.neighbor(c, d), dist[n] == nil, Grid.has(maskAt(n), d.opposite) else { continue }
                    dist[n] = (dist[c] ?? 0) + (term[n] != nil ? 0 : 1)
                    if let ti = tubIndex[n] { feeds[ti].append((si, dist[n] ?? 0)) }
                    queue.append(n)
                }
            }
        }
        return feeds.map { f in
            TubReading(feeds: f, temp: f.isEmpty ? nil : Rules.mix(f.map { Rules.arrive(p.sources[$0.source], $0.distance) }))
        }
    }

    static func temps(_ p: Puzzle, masks: [Int: Int]) -> [Int?] {
        readings(p, masks: masks).map(\.temp)
    }

    /// 管のマス数（岩と源・湯船をよけた最短）
    static func gridDistance(_ p: Puzzle, _ a: Int, _ b: Int) -> Int? {
        var blocked = p.rocks
        for s in p.sources { blocked.insert(s.pos) }
        for t in p.tubs { blocked.insert(t.pos) }
        if blocked.contains(a) || blocked.contains(b) { return nil }
        var dist: [Int: Int] = [a: 0]
        var queue = [a]
        var head = 0
        while head < queue.count {
            let c = queue[head]
            head += 1
            if c == b { return dist[c] }
            for d in Dir.allCases {
                guard let n = Grid.neighbor(c, d), dist[n] == nil, !blocked.contains(n) else { continue }
                dist[n] = (dist[c] ?? 0) + 1
                queue.append(n)
            }
        }
        return nil
    }

    /// 答えと同じ源を、いちばん短い管でつないだときのずれ（湯船ごと）。「遠回りが答え」の確かめに使う
    static func naiveDeviations(_ p: Puzzle) -> [Int] {
        let r = readings(p, masks: p.solution)
        return p.tubs.enumerated().map { i, t in
            let values = r[i].feeds.map { f -> Int in
                let s = p.sources[f.source]
                return Rules.arrive(s, (gridDistance(p, s.entry, t.entry) ?? 0) + 1)
            }
            return values.isEmpty ? 99 : abs(Rules.mix(values) - t.target)
        }
    }
}

/// 面を作る
enum Generator {
    private enum Side { case top, bottom, left, right }

    private static func cells(_ side: Side, upper: Bool) -> [Int] {
        switch side {
        case .top: return (1..<(Grid.width - 1)).map { Grid.index($0, 0) }
        case .bottom: return (1..<(Grid.width - 1)).map { Grid.index($0, Grid.height - 1) }
        case .left, .right:
            let x = side == .left ? 0 : Grid.width - 1
            let ys = upper ? Array(1..<4) : Array(4..<(Grid.height - 1))
            return ys.map { Grid.index(x, $0) }
        }
    }

    private static func inward(_ side: Side) -> Dir {
        switch side {
        case .top: .s
        case .bottom: .n
        case .left: .e
        case .right: .w
        }
    }

    /// 乱れのある重みで、start から goal のどれかまでの道（マスの並び）
    static func route(_ rng: inout SeededRandom, from start: Int, to goal: Set<Int>, blocked: Set<Int>, wiggle: Double) -> [Int]? {
        let n = Grid.count
        var cost = [Double](repeating: 0, count: n)
        for i in 0..<n { cost[i] = 1 + rng.double() * wiggle }
        if goal.contains(start) { return [start] }
        var dist = [Double](repeating: .infinity, count: n)
        var prev = [Int](repeating: -1, count: n)
        var done = [Bool](repeating: false, count: n)
        dist[start] = 0
        while true {
            var u = -1
            var best = Double.infinity
            for i in 0..<n where !done[i] && dist[i] < best {
                best = dist[i]
                u = i
            }
            if u < 0 { return nil }
            done[u] = true
            if goal.contains(u) {
                var path = [u]
                while prev[path[path.count - 1]] >= 0 { path.append(prev[path[path.count - 1]]) }
                return path.reversed()
            }
            for d in Dir.allCases {
                guard let v = Grid.neighbor(u, d) else { continue }
                if blocked.contains(v) && !goal.contains(v) { continue }
                let nd = dist[u] + cost[v]
                if nd < dist[v] {
                    dist[v] = nd
                    prev[v] = u
                }
            }
        }
    }

    private struct Edge: Hashable {
        let a: Int, b: Int
        init(_ x: Int, _ y: Int) { a = min(x, y); b = max(x, y) }
    }

    /// 種と何面目か（0〜4）から 1 面を作る。mountain は練習の山（nil は毎日の雪山）
    static func make(seed: UInt64, level: Int, pro: Bool = false, mountain: Mountain? = nil) -> Puzzle? {
        var rng = SeededRandom(seed: seed)
        let layout = Rules.layouts[min(max(level, 0), Rules.layouts.count - 1)]
        for attempt in 0..<3000 {
            var used: [Int] = []
            func pick(_ cands: [Int]) -> Int? {
                let opts = cands.filter { c in
                    !used.contains(c) && used.allSatisfy { u in
                        let (cx, cy) = Grid.xy(c), (ux, uy) = Grid.xy(u)
                        return abs(cx - ux) + abs(cy - uy) > 1
                    }
                }
                guard !opts.isEmpty else { return nil }
                let c = opts[rng.int(opts.count)]
                used.append(c)
                return c
            }
            let hotTemps = rng.sample(mountain?.hotTemps ?? Rules.hotTemps, layout.hot)
            let coldTemps = rng.sample(mountain?.coldTemps ?? Rules.coldTemps, layout.cold)
            var sources: [Source] = []
            var tubs: [Tub] = []
            for i in 0..<layout.hot {
                guard let c = pick(cells(.top, upper: true)) else { continue }
                sources.append(Source(pos: c, dir: .s, hot: true, temp: hotTemps[i]))
            }
            var sides: [Side] = [.left, .right]
            if rng.int(2) == 1 { sides = [.right, .left] }
            var bad = false
            for i in 0..<layout.cold {
                let side = sides[i % 2]
                guard let c = pick(cells(side, upper: true)) else { bad = true; break }
                sources.append(Source(pos: c, dir: inward(side), hot: false, temp: coldTemps[i]))
            }
            if bad || sources.count < layout.hot + layout.cold { continue }
            for i in 0..<layout.tubs {
                let order: [Side] = i < 2 ? [.bottom, .left, .right] : rng.shuffled([.left, .right, .bottom])
                for side in order {
                    if let c = pick(cells(side, upper: false)) {
                        tubs.append(Tub(pos: c, dir: inward(side), target: 0, animal: 0))
                        break
                    }
                }
            }
            if tubs.count < layout.tubs { continue }
            var rocks: Set<Int> = [Grid.index(0, 0), Grid.index(Grid.width - 1, 0), Grid.index(0, Grid.height - 1), Grid.index(Grid.width - 1, Grid.height - 1)]
            var inner: [Int] = []
            for y in 1..<(Grid.height - 1) { for x in 1..<(Grid.width - 1) { inner.append(Grid.index(x, y)) } }
            let rockCount = 2 + rng.int(3) + (mountain?.extraTrees ?? 0)
            for c in rng.sample(inner, rockCount) { rocks.insert(c) }
            let wiggle = [0.5, 1.5, 3.0][rng.int(3)]
            let hots = sources.indices.filter { sources[$0].hot }
            let colds = sources.indices.filter { !sources[$0].hot }
            var assigned = Set<Int>()
            var edges = Set<Edge>()
            var owner: [Int: Int] = [:]
            var group: [Int: Int] = [:]
            let usedSet = Set(used)
            var ok = true
            tubLoop: for (ti, t) in tubs.enumerated() {
                let fh = hots.filter { !assigned.contains($0) }
                let fc = colds.filter { !assigned.contains($0) }
                var combos: [(Int, Int)] = []
                for a in 0...fh.count { for b in 0...fc.count where a + b > 0 { combos.append((a, b)) } }
                var join: Int?
                var chosen: [Int] = []
                if combos.isEmpty || (ti > 0 && rng.double() < 0.25) {
                    if ti == 0 { ok = false; break tubLoop }
                    join = rng.int(ti)
                } else {
                    let (a, b) = combos[rng.int(combos.count)]
                    chosen = rng.sample(fh, a) + rng.sample(fc, b)
                    assigned.formUnion(chosen)
                }
                group[ti] = ti
                let e = t.entry
                if rocks.contains(e) || owner[e] != nil { ok = false; break tubLoop }
                owner[e] = ti
                edges.insert(Edge(t.pos, e))
                var mine: Set<Int> = [e]
                for si in chosen {
                    let s = sources[si]
                    let se = s.entry
                    if rocks.contains(se) { ok = false; break tubLoop }
                    if let o = owner[se], group[o] != group[ti] { ok = false; break tubLoop }
                    var blocked = rocks.union(usedSet)
                    for (c, o) in owner where group[o] != group[ti] { blocked.insert(c) }
                    guard let path = route(&rng, from: se, to: mine, blocked: blocked, wiggle: wiggle) else { ok = false; break tubLoop }
                    edges.insert(Edge(s.pos, se))
                    for k in 0..<(path.count - 1) { edges.insert(Edge(path[k], path[k + 1])) }
                    for c in path {
                        owner[c] = ti
                        mine.insert(c)
                    }
                }
                if let join {
                    let g = group[join] ?? join
                    var target = Set<Int>()
                    for (c, o) in owner where group[o] == g { target.insert(c) }
                    target.remove(e)
                    var blocked = rocks.union(usedSet)
                    for (c, o) in owner where group[o] != g && o != ti { blocked.insert(c) }
                    guard let path = route(&rng, from: e, to: target, blocked: blocked, wiggle: wiggle) else { ok = false; break tubLoop }
                    for k in 0..<(path.count - 1) { edges.insert(Edge(path[k], path[k + 1])) }
                    group[ti] = g
                    for c in path where owner[c] == nil { owner[c] = ti }
                }
            }
            if !ok { continue }
            var masks: [Int: Int] = [:]
            for c in owner.keys.sorted() {
                var m = 0
                for d in Dir.allCases {
                    if let n = Grid.neighbor(c, d), edges.contains(Edge(c, n)) { m |= d.rawValue }
                }
                if PieceKind.of(mask: m) == nil { ok = false; break }
                masks[c] = m
            }
            if !ok { continue }
            var puzzle = Puzzle(seed: seed, level: level, sources: sources, tubs: tubs, rocks: rocks, solution: masks, fixed: [:], shelf: [], attempts: attempt)
            let temps = Flow.temps(puzzle, masks: masks)
            let values = temps.compactMap { $0 }
            if values.count < temps.count || values.contains(where: { $0 > Rules.maxTarget }) || Set(values).count < layout.tubs { continue }
            for i in puzzle.tubs.indices { puzzle.tubs[i].target = values[i] }
            if level >= 2 && !Flow.naiveDeviations(puzzle).contains(where: { (1...4).contains($0) }) { continue }
            let order = rng.shuffled(masks.keys.sorted())
            let k = order.count * 2 / 5
            for c in order.prefix(k) {
                let m = masks[c] ?? 0
                guard let kind = PieceKind.of(mask: m), let r = kind.rotation(for: m) else { continue }
                puzzle.fixed[c] = Piece(kind: kind, rotation: r + 1 + rng.int(3), fixed: true)
            }
            puzzle.shelf = order.dropFirst(k).compactMap { PieceKind.of(mask: masks[$0] ?? 0) }.sorted { $0.rawValue < $1.rawValue }
            puzzle.shelf.append(PieceKind(rawValue: rng.int(2)) ?? .straight)
            // 動物は面の形が決まったあとで、別の乱数で選ぶ（試作と同じ面になるように）
            var animalRng = SeededRandom(seed: seed ^ 0x5EED_A11)
            for i in puzzle.tubs.indices {
                puzzle.tubs[i].animal = Animals.pick(for: puzzle.tubs[i].target, pro: pro, rng: &animalRng, avoiding: puzzle.tubs.prefix(i).map(\.animal))
            }
            return puzzle
        }
        return nil
    }
}

/// 毎日の 5 面（だれでも同じ日は同じ面）
enum DayPlan {
    static func daySeed(year: Int, month: Int, day: Int) -> UInt64 {
        UInt64(year * 10000 + month * 100 + day)
    }

    static func daySeed(_ key: String) -> UInt64 {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return 1 }
        return daySeed(year: parts[0], month: parts[1], day: parts[2])
    }

    static func puzzleSeed(day: UInt64, level: Int) -> UInt64 {
        day &* 7919 &+ UInt64(level) &* 104_729 &+ 17
    }

    /// はじめての 1 面（手で作った。源泉 82° と沢 10° を T 字で合わせて、まっすぐ下の湯船へ。好み 40°）
    static let tutorial: Puzzle = {
        let solution: [Int: Int] = [
            Grid.index(2, 1): 5, Grid.index(1, 2): 10, Grid.index(2, 2): Dir.n.rawValue | Dir.w.rawValue | Dir.s.rawValue,
            Grid.index(2, 3): 5, Grid.index(2, 4): 5, Grid.index(2, 5): 5, Grid.index(2, 6): 5,
        ]
        let straight = Piece(kind: .straight, rotation: 0, fixed: true)
        let fixed: [Int: Piece] = [
            Grid.index(2, 3): straight, Grid.index(2, 4): Piece(kind: .straight, rotation: 1, fixed: true),
            Grid.index(2, 5): straight, Grid.index(2, 6): straight,
        ]
        return Puzzle(seed: 0, level: 0,
                      sources: [Source(pos: Grid.index(2, 0), dir: .s, hot: true, temp: 82), Source(pos: Grid.index(0, 2), dir: .e, hot: false, temp: 10)],
                      tubs: [Tub(pos: Grid.index(2, 7), dir: .n, target: 40, animal: 18)],
                      rocks: [0, 5, 42, 47, Grid.index(4, 2), Grid.index(4, 5), Grid.index(1, 5)],
                      solution: solution, fixed: fixed, shelf: [.straight, .straight, .tee, .elbow], attempts: 0)
    }()

    static func puzzle(day: String, level: Int, pro: Bool = false) -> Puzzle? {
        Generator.make(seed: puzzleSeed(day: daySeed(day), level: level), level: level, pro: pro)
    }
}

/// 管の中の湯（絵のため）：マスごとの、源からのいちばん近い距離と混ざった温度
struct CellWater: Equatable, Sendable {
    var distance: Int
    var temp: Int
}

extension Flow {
    static func water(_ p: Puzzle, masks: [Int: Int]) -> [Int: CellWater] {
        let term = p.terminals
        func maskAt(_ c: Int) -> Int { term[c] ?? masks[c] ?? 0 }
        var arrivals: [Int: [(Int, Int)]] = [:]
        for s in p.sources {
            var dist: [Int: Int] = [s.pos: 0]
            var queue = [s.pos]
            var head = 0
            while head < queue.count {
                let c = queue[head]
                head += 1
                if c != s.pos && term[c] != nil { continue }
                let m = maskAt(c)
                for d in Dir.allCases where Grid.has(m, d) {
                    guard let n = Grid.neighbor(c, d), dist[n] == nil, Grid.has(maskAt(n), d.opposite) else { continue }
                    let nd = (dist[c] ?? 0) + (term[n] != nil ? 0 : 1)
                    dist[n] = nd
                    arrivals[n, default: []].append((nd, Rules.arrive(s, nd)))
                    queue.append(n)
                }
            }
            arrivals[s.pos, default: []].append((0, s.temp))
        }
        return arrivals.mapValues { list in
            CellWater(distance: list.map(\.0).min() ?? 0, temp: Rules.mix(list.map(\.1)))
        }
    }
}
