import XCTest

/// QA 시험이 같이 쓰는 도우미. 한국어로 고정해서 켠다(문구로 요소를 찾기 때문).
class QABase: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDown() {
        // 이 시험이 만든 책(QA… 로 시작)만 지운다. 사용자 원래 책은 건드리지 않는다.
        if let app, app.state == .runningForeground { cleanupQABooks() }
        super.tearDown()
    }

    func launch(_ lang: String = "ko", region: String = "ko_KR") {
        app.launchArguments = ["-AppleLanguages", "(\(lang))", "-AppleLocale", region]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        let skip = app.buttons["건너뛰기"]
        if skip.waitForExistence(timeout: 2) { skip.tap() }
        dismissSiriTip()
    }

    func relaunch() {
        app.terminate()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        dismissSiriTip()
    }

    func dismissSiriTip() {
        if app.staticTexts["Siri에게 이렇게 말해 보세요"].exists {
            let x = app.buttons.matching(identifier: "xmark").firstMatch
            if x.exists && x.isHittable { x.tap() }
        }
    }

    func unique(_ p: String = "QA") -> String {
        "\(p)\(Int(Date().timeIntervalSince1970) % 100000)"
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name; a.lifetime = .keepAlways; add(a)
    }

    func dump(_ tag: String) {
        print("=====DUMP \(tag)=====\n\(app.debugDescription)\n=====END \(tag)=====")
    }

    func closeSettings() {
        for l in ["완료", "닫기", "Done", "Close"] {
            let b = app.buttons[l]
            if b.exists && b.isHittable { b.tap(); sleep(1); return }
        }
        app.swipeDown(velocity: .fast); sleep(1)
    }

    // MARK: 서재

    func goLibrary() {
        app.tabBars.buttons.element(boundBy: 0).tap()
        // 책 안쪽에 들어가 있으면 서재로 돌아온다
        for _ in 0..<3 {
            let back = app.navigationBars.buttons["BackButton"]
            if back.exists && back.isHittable { back.tap() } else { break }
        }
    }

    func bookCell(_ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title + ",")).firstMatch
    }

    func bookCount() -> Int? {
        let t = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '지금까지 '")).firstMatch
        guard t.waitForExistence(timeout: 3) else { return nil }
        let digits = t.label.compactMap { $0.wholeNumberValue }
        return digits.isEmpty ? nil : digits.reduce(0) { $0 * 10 + $1 }
    }

    @discardableResult
    func addBook(title: String, author: String = "") -> Bool {
        goLibrary()
        app.navigationBars.buttons["책 추가"].tap()
        let t = app.textFields["제목"]
        guard t.waitForExistence(timeout: 5) else { return false }
        t.tap(); t.typeText(title)
        if !author.isEmpty {
            let a = app.textFields["저자"]; a.tap(); a.typeText(author)
        }
        let save = app.navigationBars["책 추가"].buttons["저장"]
        guard save.isEnabled else { return false }
        save.tap()
        return true
    }

    func deleteBook(_ title: String) {
        goLibrary()
        let cell = bookCell(title)
        guard cell.waitForExistence(timeout: 3) else { return }
        cell.tap()
        let trash = app.navigationBars.buttons["trash"]
        guard trash.waitForExistence(timeout: 3) else { return }
        trash.tap()
        let confirm = app.buttons.matching(NSPredicate(format: "label CONTAINS '삭제' AND identifier != 'trash'")).firstMatch
        if confirm.waitForExistence(timeout: 3) { confirm.tap() }
        sleep(1)
    }

    func cleanupQABooks() {
        goLibrary()
        for _ in 0..<15 {
            let qa = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'QA'")).firstMatch
            guard qa.waitForExistence(timeout: 1) else { break }
            let title = String(qa.label.split(separator: ",").first ?? "")
            deleteBook(title)
        }
    }
}
