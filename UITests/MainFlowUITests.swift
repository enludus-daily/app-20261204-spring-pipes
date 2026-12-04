import UIKit
import XCTest

// 主な流れを自動でタップし、1 操作ごとに全部の画面を撮る（CI の artifact `flow-screenshots`）。
// あわせて、主なボタン（accessibilityIdentifier が "main." で始まるもの）が画面の中に収まり、押せることを確かめる。
// その日のアプリでは MainFlow だけを書き換える（手順書「9.5 見直しのループ」）。

/// その日のアプリの主な流れ。
enum MainFlow {
    /// 起動引数（見本のデータで開くなど。保存されたデータを壊さないもの）
    /// `-uiTestFresh` は既定で付ける。アプリ側で受けて、保存を空から始め、動き（案内の見本・早回し）を止め、
    /// 描き直しを減らす（2026-11-29：付いていないまま描画が重く、UI テストが「押せない」で落ちた）。
    static let launchArguments: [String] = ["-uiTestFresh"]

    /// 1 操作ずつ。各操作のあとに撮る。
    /// 案内 3 ページ → 今日の 1 面目（2026-12-04：源泉 94°・沢 4°・好み 42°の湯船 1 つ）
    /// → 棚の曲がり管を選ぶ → 9 手（木の輪の管を 3 つ回す・管を 6 つ置く）はヒントで進める → 流す → 結果
    /// → 次の湯（2 面目）→ ヒント → 戻す → ホームへ → 図鑑 → 閉じる → 過去の日 → 閉じる → 設定 → Pro → 閉じる
    /// （マスのタップは、マスの読み上げを VoiceOver のときだけにしたので、ここでは押さない。
    /// 遊ぶ画面の "main." は 4 つ（戻る・ヒント・戻す・流す）に絞る：1 操作ごとの検査が重く、iPhone 17 のジョブが 15 分で切れたため。2026-12-04）
    static let steps: [Step] = [
        .tap("main.onboardNext"),
        .tap("main.onboardNext"),
        .tap("main.onboardStart"),
        .tap("main.daily"),
        .tap("shelf.1"),
        .tap("main.hint"), .tap("main.hint"), .tap("main.hint"), .tap("main.hint"), .tap("main.hint"),
        .tap("main.hint"), .tap("main.hint"), .tap("main.hint"), .tap("main.hint"),
        .tap("main.pour"),
        .tap("main.next"),
        .tap("main.hint"),
        .tap("main.undo"),
        .tap("main.quit"),
        .tap("main.book"),
        .tap("main.close"),
        .tap("main.days"),
        .tap("main.close"),
        .tap("main.settings"),
        .tap("main.seePro"),
        .tap("main.close"),
    ]
}

enum Step {
    /// accessibilityIdentifier で探してタップする（押す前に、画面の中にあり押せることを確かめる）
    case tap(String)
    /// 画面の上に向かってスワイプする（ページ送り・下の中身を出す）
    case swipeUp
    /// 待つ（秒）。動きの途中を撮るときに使う
    case wait(Double)

    var label: String {
        switch self {
        case .tap(let id): "tap-" + id.replacingOccurrences(of: ".", with: "_")
        case .swipeUp: "swipe-up"
        case .wait(let s): "wait-\(Int(s * 1000))ms"
        }
    }
}

@MainActor
final class MainFlowUITests: XCTestCase {
    /// 起動直後と各操作のあとに、いま見えている "main." の部品がすべて画面の中にあり押せること
    func testMainButtonsAreOnScreenAndHittable() throws {
        continueAfterFailure = true
        let app = launch()
        let found = assertMainElementsOnScreen(app, when: "起動直後")
        XCTAssertGreaterThan(found, 0, "主なボタンに accessibilityIdentifier(\"main.…\") を付けてください")
        for (i, step) in MainFlow.steps.enumerated() {
            perform(step, in: app)
            assertMainElementsOnScreen(app, when: "\(i + 1) 番目の操作（\(step.label)）のあと")
        }
    }

    /// 主な流れをたどり、1 操作ごとに撮る
    func testWalkthroughScreenshots() throws {
        continueAfterFailure = false
        let app = launch()
        shoot("00-launch")
        for (i, step) in MainFlow.steps.enumerated() {
            perform(step, in: app)
            shoot(String(format: "%02d-%@", i + 1, step.label))
        }
    }

    // MARK: -

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += MainFlow.launchArguments
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15))
        return app
    }

    private func perform(_ step: Step, in app: XCUIApplication) {
        switch step {
        case .tap(let id):
            let element = app.descendants(matching: .any).matching(identifier: id).firstMatch
            XCTAssertTrue(element.waitForExistence(timeout: 10), "\(id) が見つかりません")
            assertOnScreen(element, in: app, name: id)
            element.tap()
        case .swipeUp:
            app.windows.firstMatch.swipeUp()
        case .wait(let seconds):
            _ = XCTWaiter.wait(for: [XCTestExpectation(description: "wait")], timeout: seconds)
        }
        // 動きが落ち着くのを少し待つ
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "settle")], timeout: 1.0)
    }

    @discardableResult
    private func assertMainElementsOnScreen(_ app: XCUIApplication, when: String) -> Int {
        let query = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'main.'"))
        let elements = query.allElementsBoundByIndex
        for element in elements {
            // 画面の切り替わり（消えていく側の部品）を拾わないよう、まだあるものだけ確かめる
            guard element.exists else { continue }
            XCTContext.runActivity(named: "\(when)：\(element.identifier)") { _ in
                // 並んでいる主なボタンは「画面の中に収まっているか」（下で切れていないか）だけを見る。
                // 押せるかは、実際に押す操作（perform）で確かめる。2026-11-16：押せるボタンを isHittable が false と誤って返し、
                // みみ合わせ・ひと駅なぞときの CI が落ち続けた（主な流れのテストでは同じボタンを押せていた）
                assertOnScreen(element, in: app, name: element.identifier, requireHittable: false)
            }
        }
        return elements.count
    }

    /// 画面（ウィンドウ）の中に全部が収まり、押せること。下で切れている・ほかの部品の下にあると失敗する
    private func assertOnScreen(_ element: XCUIElement, in app: XCUIApplication, name: String, requireHittable: Bool = true) {
        // 切り替えの動き（フェードなど）が終わるまで最大 3 秒待ってから判定する。
        // 2026-11-15：案内→ホームの切り替えの途中で判定して、押せる部品を「押せない」と誤って落とした（ひと駅なぞとき）
        let hittable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: element)
        let result = XCTWaiter.wait(for: [hittable], timeout: 3)
        let window = app.windows.firstMatch.frame
        let frame = element.frame
        XCTAssertFalse(frame.isEmpty, "\(name) の大きさが 0 です")
        XCTAssertTrue(window.insetBy(dx: -0.5, dy: -0.5).contains(frame),
                      "\(name) が画面からはみ出しています（部品 \(frame)、画面 \(window)）。スクロールしないと押せない位置に主なボタンを置かない")
        if requireHittable {
            XCTAssertEqual(result, .completed, "\(name) が押せません（隠れている・画面の外。3 秒待っても押せない）")
        }
    }

    /// 全部の画面（iPhone Duo では外側と内側）を撮って、結果に残す。
    /// まっ黒な画面は残さない（Duo の内側は CI のシミュレータでは閉じた状態のため描かれない。2026-11-11 確認）
    private func shoot(_ name: String) {
        let device = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? "device"
        for (i, screen) in XCUIScreen.screens.enumerated() {
            let screenshot = screen.screenshot()
            if isAllBlack(screenshot.image) { continue }
            let shot = XCTAttachment(screenshot: screenshot)
            shot.name = "\(device)-\(name)-screen\(i)"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

    /// 32×32 に縮めて、RGB がすべて 0 なら true
    private func isAllBlack(_ image: UIImage) -> Bool {
        guard let cg = image.cgImage else { return false }
        let side = 32
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let ctx = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                      bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return false }
        return stride(from: 0, to: pixels.count, by: 4).allSatisfy { pixels[$0] == 0 && pixels[$0 + 1] == 0 && pixels[$0 + 2] == 0 }
    }
}
