import XCTest

/// 언어마다 주요 화면을 돌며 번역 안 된 글 · 키 노출 · 죽음을 잡는다.
/// 문구가 아니라 자리(탭 순서 · 식별자 · 종류)로 찾는다.
final class QALocaleTests: QABase {

    private var userText: [String] = []
    private var problems: [String] = []
    private var lang = ""

    private func isHangul(_ s: String) -> Bool { s.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) || (0x3131...0x318E).contains($0.value) } }
    private func looksLikeKey(_ s: String) -> Bool { s.range(of: #"^[a-z0-9_]+(\.[a-zA-Z0-9_]+)+$"#, options: .regularExpression) != nil }

    /// 지금 화면의 글을 훑는다.
    private func scan(_ screen: String) {
        shot("\(lang)-\(screen)")
        XCTAssertEqual(app.state, .runningForeground, "[\(lang)] \(screen) 에서 앱이 죽었다")
        let q = app.descendants(matching: .any).matching(NSPredicate(format: "elementType IN {%d,%d,%d,%d,%d}",
            XCUIElement.ElementType.staticText.rawValue, XCUIElement.ElementType.button.rawValue,
            XCUIElement.ElementType.switch.rawValue, XCUIElement.ElementType.textField.rawValue,
            XCUIElement.ElementType.navigationBar.rawValue))
        let snap = (try? q.allElementsBoundByIndex.map { ($0.label, $0.placeholderValue ?? "") }) ?? q.allElementsBoundByIndex.map { ($0.label, $0.placeholderValue ?? "") }
        for (label, ph) in snap {
            for s in [label, ph] where !s.isEmpty {
                if userText.contains(where: { !$0.isEmpty && s.contains($0) }) || s.hasPrefix("QA") { continue }
                if lang != "ko" && isHangul(s) { problems.append("[\(lang)] \(screen): 한글이 보임 → \(s)") }
                if looksLikeKey(s) { problems.append("[\(lang)] \(screen): 키가 그대로 보임 → \(s)") }
            }
        }
    }

    private func collectUserText() {
        app.tabBars.buttons.element(boundBy: 0).tap(); sleep(1)
        // 책 칸: "제목, …" — 버튼 중 표지 칸(높이 큰 것)
        for b in app.scrollViews.buttons.allElementsBoundByIndex where b.frame.height > 150 {
            if let t = b.label.split(separator: ",").first { userText.append(String(t)) }
            for s in b.staticTexts.allElementsBoundByIndex { userText.append(s.label) }
        }
        app.tabBars.buttons.element(boundBy: 1).tap(); sleep(1)
        for b in app.buttons.allElementsBoundByIndex where b.label.hasPrefix("\"") || b.label.hasPrefix("“") {
            for s in b.staticTexts.allElementsBoundByIndex where s.label.count > 1 { userText.append(s.label) }
        }
        app.tabBars.buttons.element(boundBy: 2).tap(); sleep(1)
        // 오늘의 문장 위쪽 글(문장 · 책 · 저자)은 사용자 자료
        for s in app.staticTexts.allElementsBoundByIndex where s.frame.minY < 470 && s.frame.minY > 200 { userText.append(s.label) }
        userText = userText.filter { $0.count >= 2 && !$0.allSatisfy(\.isNumber) }
    }

    private func back() {
        let b = app.navigationBars.buttons["BackButton"]
        if b.exists && b.isHittable { b.tap(); sleep(1); return }
        app.swipeDown(velocity: .fast); sleep(1)
    }

    private func closeSheet() {
        // 시트의 왼쪽 위 버튼(닫기/취소)
        let bars = app.navigationBars.allElementsBoundByIndex
        if let top = bars.last, top.buttons.count > 0, top.buttons.element(boundBy: 0).isHittable {
            top.buttons.element(boundBy: 0).tap()
        } else { app.swipeDown(velocity: .fast) }
        sleep(1)
    }

    private func tour(_ l: String, region: String) {
        lang = l
        launch(l, region: region)
        // 건너뛰기(다른 언어 이름)도 처리
        if app.buttons.count > 0, !app.tabBars.firstMatch.isHittable {
            app.buttons.element(boundBy: 0).tap(); sleep(1)
        }
        collectUserText()
        // 서재
        app.tabBars.buttons.element(boundBy: 0).tap(); sleep(1)
        scan("library")
        // 책 추가
        app.buttons.matching(identifier: "plus").firstMatch.tap(); sleep(2)
        scan("add-book")
        let tf = app.textFields.firstMatch
        tf.tap(); tf.typeText("QA\(l)책")
        let save = app.navigationBars.allElementsBoundByIndex.last!.buttons.allElementsBoundByIndex.last!
        save.tap(); sleep(2)
        let cell = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "QA\(l)책,")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 5), "[\(l)] 책 저장이 안 된다")
        scan("library-with-book")
        cell.tap(); sleep(2)
        scan("book-detail")
        // 구절 스크랩(화면 아래 큰 버튼)
        let scrap = app.buttons.allElementsBoundByIndex.filter { $0.isHittable && $0.frame.minY > 700 && $0.frame.width > 300 }.first
        scrap?.tap(); sleep(2)
        scan("scrap-sheet")
        closeSheet()
        back()
        // 문장
        app.tabBars.buttons.element(boundBy: 1).tap(); sleep(1)
        scan("quotes")
        let row = app.buttons.allElementsBoundByIndex.first { $0.label.hasPrefix("\"") || $0.label.hasPrefix("“") }
        if let row { row.tap(); sleep(2); scan("quote-detail"); back() }
        // 오늘의 문장
        app.tabBars.buttons.element(boundBy: 2).tap(); sleep(2)
        scan("today")
        // 설정
        app.tabBars.buttons.element(boundBy: 0).tap(); sleep(1)
        app.navigationBars.firstMatch.buttons.element(boundBy: 0).tap(); sleep(2)
        dismissSiriTipAny()
        scan("settings-1")
        app.swipeUp(); sleep(1); scan("settings-2")
        app.swipeUp(); sleep(1); scan("settings-3")
        app.swipeDown(); app.swipeDown(); app.swipeDown(); sleep(1)
        // 페이월(설정 맨 위 큰 칸)
        let upsell = app.buttons.allElementsBoundByIndex.first { $0.isHittable && $0.frame.height > 70 && $0.frame.minY < 300 }
        if let upsell { upsell.tap(); sleep(3); scan("paywall"); app.swipeUp(); sleep(1); scan("paywall-2"); closeSheet() }
        cleanupAny("QA\(l)책")
    }

    private func dismissSiriTipAny() {
        let x = app.buttons.matching(identifier: "xmark").firstMatch
        if x.exists && x.isHittable { x.tap() }
    }

    private func cleanupAny(_ title: String) {
        // 설정 시트가 남아 있으면 닫는다
        for _ in 0..<2 where !app.tabBars.firstMatch.isHittable { app.swipeDown(velocity: .fast); sleep(1) }
        let cell = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title + ",")).firstMatch
        app.tabBars.buttons.element(boundBy: 0).tap()
        if cell.waitForExistence(timeout: 3) {
            cell.tap(); sleep(1)
            app.navigationBars.buttons["trash"].tap(); sleep(1)
            app.sheets.firstMatch.buttons.firstMatch.tap(); sleep(1)
        }
    }

    private func finish() {
        let unique = Array(Set(problems)).sorted()
        for p in unique { print("LOCALE-PROBLEM \(p)") }
        XCTAssertTrue(unique.isEmpty, "번역 문제 \(unique.count)건:\n" + unique.joined(separator: "\n"))
    }

    func test_en_US() { tour("en", region: "en_US"); finish() }
    func test_ko() { tour("ko", region: "ko_KR"); finish() }
}
