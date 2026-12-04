import Foundation
import Testing
@testable import WarmPipes

/// 2026-12-01 から n 日の鍵
private func dayKeys(_ n: Int) -> [String] {
    (0..<n).map { k in
        var c = DateComponents()
        c.year = 2026
        c.month = 12
        c.day = 1 + k
        let cal = Calendar(identifier: .gregorian)
        let d = cal.date(from: c) ?? Date()
        return Days.key(d, calendar: cal)
    }
}

struct RulesTests {
    @Test func mixRoundsHalfUp() {
        #expect(Rules.mix([80, 10]) == 45)
        #expect(Rules.mix([80, 80, 10]) == 57)
        #expect(Rules.mix([41, 42]) == 42)
        #expect(Rules.mix([7]) == 7)
    }

    @Test func hotWaterCoolsTwoDegreesPerTileButStreamsDoNot() {
        let hot = Source(pos: 0, dir: .s, hot: true, temp: 80)
        let cold = Source(pos: 0, dir: .e, hot: false, temp: 8)
        #expect(Rules.arrive(hot, 5) == 70)
        #expect(Rules.arrive(hot, 60) == Rules.floor)
        #expect(Rules.arrive(cold, 9) == 8)
    }

    @Test func starsByDistance() {
        #expect(Rules.stars(0) == 3)
        #expect(Rules.stars(-1) == 3)
        #expect(Rules.stars(2) == 2)
        #expect(Rules.stars(-3) == 1)
        #expect(Rules.stars(4) == 0)
    }

    @Test func rotationCyclesClockwise() {
        #expect(Grid.rotate(Dir.n.rawValue, 1) == Dir.e.rawValue)
        #expect(Grid.rotate(PieceKind.elbow.baseMask, 2) == Dir.s.rawValue | Dir.w.rawValue)
        #expect(Grid.rotate(PieceKind.tee.baseMask, 4) == PieceKind.tee.baseMask)
        #expect(PieceKind.of(mask: 10) == .straight)
        #expect(PieceKind.of(mask: 12) == .elbow)
        #expect(PieceKind.of(mask: 1) == nil)
    }
}

struct GeneratorTests {
    /// 試作（Python）と同じ面になること（同じ乱数・同じ手順）。数字の確かめが Swift でも同じになる前提
    @Test func matchesThePrototype() throws {
        let expected: [String: [([Int], [Int])]] = [
            "2026-12-01": [([45], [94, 12]), ([40, 16], [88, 16, 4]), ([37, 35], [64, 70, 12]), ([29, 27], [70, 58, 12, 8]), ([39, 37, 36], [94, 82, 4, 12])],
            "2026-12-04": [([42], [94, 4]), ([29, 27], [82, 12, 4]), ([41, 40], [64, 94, 4]), ([38, 41], [88, 82, 16, 4]), ([33, 30, 29], [88, 58, 4, 12])],
            "2026-12-05": [([35], [76, 8]), ([36, 12], [82, 8, 12]), ([42, 38], [64, 94, 4]), ([39, 38], [94, 70, 16, 4]), ([36, 33, 32], [82, 64, 16, 12])],
        ]
        for (day, list) in expected {
            for (level, want) in list.enumerated() {
                let p = try #require(DayPlan.puzzle(day: day, level: level))
                #expect(p.tubs.map(\.target) == want.0, "\(day) \(level)")
                #expect(p.sources.map(\.temp) == want.1, "\(day) \(level)")
            }
        }
        let p = try #require(DayPlan.puzzle(day: "2026-12-04", level: 0))
        #expect(p.solution == [8: 5, 14: 7, 15: 10, 16: 10, 20: 3, 21: 12, 27: 5, 33: 5, 39: 5])
        #expect(Set(p.fixed.keys) == [15, 16, 33])
        #expect(p.shelf == [.straight, .straight, .straight, .elbow, .elbow, .tee, .elbow])
    }

    /// うれしい：作った面はすべて、答えの配管で全員が好みちょうどになる（40 日 × 5 面）
    @Test func everyPuzzleIsSolvable() throws {
        for day in dayKeys(40) {
            for level in 0..<Rules.puzzlesPerDay {
                let p = try #require(DayPlan.puzzle(day: day, level: level), "\(day) \(level)")
                let temps = Flow.temps(p, masks: p.solution)
                #expect(temps == p.tubs.map { Optional($0.target) }, "\(day) \(level)")
                #expect(p.tubs.allSatisfy { $0.target <= Rules.maxTarget })
                // 棚と置いてある管で、答えの管が全部まかなえる
                var need: [PieceKind: Int] = [:]
                for (c, m) in p.solution where p.fixed[c] == nil { need[PieceKind.of(mask: m) ?? .straight, default: 0] += 1 }
                for k in PieceKind.allCases { #expect(p.shelf.filter { $0 == k }.count >= need[k, default: 0]) }
                // はじめの向きは答えのままではない管がある（回す手がいる）
                #expect(p.fixed.count == p.solution.count * 2 / 5)
            }
        }
    }

    /// 惜しい：最短でつなぐと 1〜4° ずれる面が、1 日 5 面のうち 2 面以上（遠回りが答え）
    @Test func shortestRouteIsSlightlyOffOnAtLeastTwoPuzzlesADay() throws {
        for day in dayKeys(40) {
            var count = 0
            for level in 0..<Rules.puzzlesPerDay {
                let p = try #require(DayPlan.puzzle(day: day, level: level))
                if Flow.naiveDeviations(p).contains(where: { (1...4).contains($0) }) { count += 1 }
            }
            #expect(count >= 2, "\(day): \(count)")
        }
    }

    /// うれしい・怖い：でたらめに置くと ±3 にほぼ入らない。温度を考えずにつなぐと 3〜5 割の動物が帰る
    @Test func randomPlayRarelyFitsAndCarelessPipingSendsAnimalsHome() throws {
        var tubs = 0, within = 0, leave = 0, scattered = 0, scatteredWithin = 0
        for day in dayKeys(40) {
            for level in 0..<Rules.puzzlesPerDay {
                let p = try #require(DayPlan.puzzle(day: day, level: level))
                var rng = SeededRandom(seed: DayPlan.puzzleSeed(day: DayPlan.daySeed(day), level: level) ^ 0xABCDEF)
                for _ in 0..<10 {
                    for (v, t) in zip(Simulate.careless(p, rng: &rng), p.tubs) {
                        tubs += 1
                        guard let v else { continue }
                        let e = abs(v - t.target)
                        if e <= Rules.good { within += 1 }
                        if e > Rules.leave { leave += 1 }
                    }
                    for (v, t) in zip(Simulate.scatter(p, rng: &rng), p.tubs) {
                        scattered += 1
                        if let v, abs(v - t.target) <= Rules.good { scatteredWithin += 1 }
                    }
                }
            }
        }
        let leaveRate = Double(leave) / Double(tubs)
        let scatterRate = Double(scatteredWithin) / Double(scattered)
        let carelessWithin = Double(within) / Double(tubs)
        #expect(scatterRate <= 0.10, "でたらめに置いて ±3 に入る: \(scatterRate)")
        #expect(leaveRate >= 0.30 && leaveRate <= 0.50, "考えずにつないで帰る: \(leaveRate)")
        #expect(carelessWithin < 0.40, "考えずにつないで ±3 に入る: \(carelessWithin)")
    }

    @Test func tutorialIsShortAndSolvable() {
        let p = DayPlan.tutorial
        #expect(Flow.temps(p, masks: p.solution) == [40])
        var b = Board(p)
        var steps = 0
        while let h = b.hint(), steps < 10 {
            b.apply(h)
            steps += 1
        }
        #expect(steps == 4)
        b.flow()
        #expect(b.tubs == [.bathing(3)])
    }

    @Test func practiceMountainsAllGenerate() {
        for m in Mountain.all {
            for level in 0..<Rules.puzzlesPerDay {
                let p = Generator.make(seed: 777 + UInt64(m.id * 10 + level), level: level, pro: true, mountain: m)
                #expect(p != nil, "\(m.en) \(level)")
                if let p { #expect(Flow.temps(p, masks: p.solution) == p.tubs.map { Optional($0.target) }) }
            }
        }
    }
}

/// テストのための遊び手（試作と同じ乱数の使い方）
enum Simulate {
    /// 温度を考えずに：湯船ごとに源をでたらめに選び、いちばん短い管でつなぐ
    static func careless(_ p: Puzzle, rng: inout SeededRandom) -> [Int?] {
        p.tubs.map { t in
            let k = 1 + rng.int(p.sources.count)
            let sub = rng.sample(Array(p.sources.indices), k)
            let values = sub.compactMap { si -> Int? in
                let s = p.sources[si]
                guard let g = Flow.gridDistance(p, s.entry, t.entry) else { return nil }
                return Rules.arrive(s, g + 1)
            }
            return values.isEmpty ? nil : Rules.mix(values)
        }
    }

    /// でたらめに置く：棚の管を空いた雪のマスにばらまき、全部の管をでたらめに回して流す
    static func scatter(_ p: Puzzle, rng: inout SeededRandom) -> [Int?] {
        let empty = (0..<Grid.count).filter { p.isOpenSnow($0) && p.fixed[$0] == nil }
        var masks: [Int: Int] = [:]
        for c in p.fixed.keys.sorted() { masks[c] = Grid.rotate(p.fixed[c]?.mask ?? 0, rng.int(4)) }
        let spots = rng.sample(empty, p.shelf.count)
        for (k, c) in zip(p.shelf, spots) { masks[c] = Grid.rotate(k.baseMask, rng.int(4)) }
        return Flow.temps(p, masks: masks)
    }
}

struct BoardTests {
    func puzzle() throws -> Puzzle { try #require(DayPlan.puzzle(day: "2026-12-04", level: 0)) }

    @Test func placeUsesTheShelfAndRemoveReturnsIt() throws {
        var b = Board(try puzzle())
        let before = b.shelfLeft(.elbow)
        let ok1 = b.place(.elbow, at: 20); #expect(ok1)
        #expect(b.shelfLeft(.elbow) == before - 1)
        let ok2 = b.place(.elbow, at: 20); #expect(!ok2, "同じマスには置けない")
        let ok3 = b.place(.straight, at: 15); #expect(!ok3, "木の輪の管の上には置けない")
        let ok4 = b.place(.straight, at: 2); #expect(!ok4, "源泉の上には置けない")
        let ok5 = b.remove(20); #expect(ok5)
        #expect(b.shelfLeft(.elbow) == before)
        let ok6 = b.remove(15); #expect(!ok6, "木の輪の管は動かせない")
    }

    @Test func runningOutOfAKindStopsPlacing() throws {
        var b = Board(try puzzle())
        let tees = b.shelfLeft(.tee)
        let spots = (0..<Grid.count).filter { b.puzzle.isOpenSnow($0) && b.pieces[$0] == nil }
        for c in spots.prefix(tees) { let ok7 = b.place(.tee, at: c); #expect(ok7) }
        #expect(b.shelfLeft(.tee) == 0)
        let ok8 = b.place(.tee, at: spots[tees]); #expect(!ok8)
    }

    @Test func straightPipesHaveTwoTurns() throws {
        var b = Board(try puzzle())
        b.place(.straight, at: 9)
        let m0 = b.pieces[9]?.mask
        b.rotate(9)
        b.rotate(9)
        #expect(b.pieces[9]?.mask == m0)
    }

    @Test func hintsSolveThePuzzleAndEveryoneBathes() throws {
        var b = Board(try puzzle())
        var steps = 0
        while let h = b.hint(), steps < 40 {
            let ok9 = b.apply(h); #expect(ok9)
            steps += 1
        }
        #expect(b.masks == b.puzzle.solution)
        b.flow()
        #expect(b.tubs == [.bathing(3)])
        #expect(b.finished)
        #expect(b.flowsLeft == Rules.flows - 1)
    }

    @Test func hintRemovesStrayPipes() throws {
        var b = Board(try puzzle())
        b.place(.tee, at: 9)  // 答えにない場所
        let h = b.hint()
        // まず木の輪の管の向きを直し、そのあと迷子の管を外す
        var seen: [HintMove] = []
        var next = h
        while let m = next, seen.count < 10 {
            seen.append(m)
            b.apply(m)
            if case .remove(9) = m { break }
            next = b.hint()
        }
        #expect(seen.contains(.remove(9)))
    }

    @Test func noWaterKeepsTheAnimalWaitingUntilThePoursRunOut() throws {
        var b = Board(try puzzle())
        b.flow()
        #expect(b.tubs == [.waiting])
        #expect(b.lastTemps == [nil])
        b.flow()
        b.flow()
        #expect(b.tubs == [.left], "3 回流しても湯が来なければ帰る")
        #expect(b.flowsLeft == 0)
        let again = b.flow()
        #expect(again == [nil])
    }

    @Test func tooHotSendsTheAnimalHomeAtOnce() throws {
        let p = try puzzle()
        var b = Board(p)
        // 源泉だけを湯船につなぐ：94° からマス数ぶん冷めても好み 42° よりずっと熱い
        var masks = p.solution
        // 沢から来る管（マス 16 の右向き）を切る
        masks[16] = Grid.rotate(masks[16] ?? 0, 1)
        b.pieces = masks.mapValues { m in
            let k = PieceKind.of(mask: m) ?? .straight
            return Piece(kind: k, rotation: k.rotation(for: m) ?? 0, fixed: false)
        }
        let temps = b.flow()
        let t = try #require(temps[0])
        #expect(t - p.tubs[0].target > Rules.leave)
        #expect(b.tubs == [.left])
    }
}

struct SaveTests {
    func result(_ stars: Int) -> PuzzleResult { PuzzleResult(level: 0, stars: stars, maxStars: 3, bathed: [18], left: 0, flowsUsed: 1) }

    @Test func streakCountsDaysWithAllFiveDone() {
        var s = SaveData()
        for _ in 0..<5 { s.finishDaily(day: "2026-12-03", yesterday: "2026-12-02", result: result(3)) }
        #expect(s.streak == 1)
        for _ in 0..<4 { s.finishDaily(day: "2026-12-04", yesterday: "2026-12-03", result: result(2)) }
        #expect(s.streak == 1, "4 面ではまだ数えない")
        s.finishDaily(day: "2026-12-04", yesterday: "2026-12-03", result: result(2))
        #expect(s.streak == 2)
        #expect(s.days["2026-12-04"]?.stars == 10)
        s.finishDaily(day: "2026-12-04", yesterday: "2026-12-03", result: result(3))
        #expect(s.days["2026-12-04"]?.played == 5, "6 面目は数えない")
        s.refreshStreak(today: "2026-12-07", yesterday: "2026-12-06")
        #expect(s.streak == 0)
        #expect(s.bestStreak == 2)
    }

    @Test func pastDaysDoNotTouchTheStreak() {
        var s = SaveData()
        for _ in 0..<5 { s.finishPast(day: "2026-11-20", result: result(3)) }
        #expect(s.streak == 0)
        #expect(s.days["2026-11-20"]?.done == true)
    }

    @Test func friendshipGrowsWithVisits() {
        var s = SaveData()
        #expect(s.friendship(18) == 0)
        s.recordBaths([18], perfect: 1, left: 0)
        #expect(s.friendship(18) == 1)
        s.recordBaths([18, 18], perfect: 0, left: 1)
        #expect(s.friendship(18) == 2)
        #expect(s.discovered == 1)
        #expect(s.leftTotal == 1)
    }

    @Test func saveRoundTrips() throws {
        var s = SaveData()
        s.finishDaily(day: "2026-12-04", yesterday: "2026-12-03", result: result(3))
        s.recordBaths([1, 2], perfect: 2, left: 0)
        let data = try JSONEncoder().encode(s)
        #expect(try JSONDecoder().decode(SaveData.self, from: data) == s)
    }
}

struct AnimalTests {
    @Test func thirtyTwoAnimalsSixteenFree() {
        #expect(Animals.all.count == 32)
        #expect(Animals.freeCount == 16)
        #expect(Set(Animals.all.map(\.id)) == Set(0..<32))
        for b in 0..<Animals.bands.count {
            #expect(Animals.all.contains { $0.band == b && !$0.pro }, "帯 \(b) に無料の動物がいる")
        }
    }

    @Test func pickMatchesTheBandAndAvoidsRepeats() {
        var rng = SeededRandom(seed: 5)
        for t in [4, 12, 20, 33, 38, 44] {
            let a = Animals.pick(for: t, pro: false, rng: &rng)
            #expect(Animals.all[a].band == Animals.band(for: t))
            #expect(!Animals.all[a].pro)
        }
        let first = Animals.pick(for: 38, pro: false, rng: &rng)
        for _ in 0..<10 {
            let other = Animals.pick(for: 38, pro: false, rng: &rng, avoiding: [first])
            #expect(other != first)
        }
    }

    @Test func dailyPuzzlesUseOnlyFreeAnimals() throws {
        for day in dayKeys(10) {
            for level in 0..<Rules.puzzlesPerDay {
                let p = try #require(DayPlan.puzzle(day: day, level: level))
                #expect(p.tubs.allSatisfy { !Animals.all[$0.animal].pro })
            }
        }
    }
}
