import XCTest

/// 처음 켤 때의 안내: 예시 문장에 손가락으로 밑줄을 그으면 그 문장이 카드가 된다.
/// 새로 설치한 직후에만 뜨므로, 돌리기 전에 앱을 지우고 한 언어씩 돌린다.
final class QAOnboardingTests: XCTestCase {

    private func run(_ lang: String, _ region: String) throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(lang))", "-AppleLocale", region]
        app.launch()
        sleep(2)
        // 예시 문장 줄(위쪽 넓은 버튼)
        let lines = app.buttons.allElementsBoundByIndex.filter { $0.frame.minY > 200 && $0.frame.minY < 500 && $0.frame.width > 120 }
        try XCTSkipIf(lines.isEmpty, "안내 화면이 안 떴다(새로 설치한 상태가 아님)")
        let shotA = XCTAttachment(screenshot: app.screenshot()); shotA.name = "\(lang)-onboarding-1"; shotA.lifetime = .keepAlways; add(shotA)
        let line = lines[0]
        let lineText = line.label
        let next = app.buttons.allElementsBoundByIndex.filter { $0.frame.minY > 800 && $0.frame.width > 300 }.first!
        XCTAssertFalse(next.isEnabled, "밑줄을 긋기 전인데 다음 버튼이 눌린다")
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: line.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)))
        sleep(1)
        XCTAssertTrue(line.isSelected, "문장 위를 그었는데 골라지지 않았다")
        XCTAssertTrue(next.isEnabled, "밑줄을 그었는데 다음으로 갈 수 없다")
        next.tap(); sleep(2)
        let card = app.staticTexts.matching(NSPredicate(format: "label == %@", lineText)).firstMatch
        XCTAssertTrue(card.exists, "그은 문장('\(lineText)')이 카드에 없다")
        let shotB = XCTAttachment(screenshot: app.screenshot()); shotB.name = "\(lang)-onboarding-2"; shotB.lifetime = .keepAlways; add(shotB)
        app.buttons.allElementsBoundByIndex.filter { $0.frame.minY > 750 && $0.frame.width > 300 }.first!.tap()
        sleep(2)
        let shotC = XCTAttachment(screenshot: app.screenshot()); shotC.name = "\(lang)-onboarding-3"; shotC.lifetime = .keepAlways; add(shotC)
        if lang != "ko" {
            for t in app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex where t.label.unicodeScalars.contains(where: { (0xAC00...0xD7A3).contains($0.value) }) {
                if t.frame.minY > 100 && t.frame.minY < 849 && t.isHittable { XCTFail("[\(lang)] 안내 화면에 한글: \(t.label)") }
            }
        }
        // '나중에'(맨 아래 작은 버튼)
        let later = app.buttons.allElementsBoundByIndex.filter { $0.frame.minY > 840 && $0.frame.width < 200 && $0.isHittable && $0.frame.minY < 900 }.last
        XCTAssertNotNil(later, "마지막 안내에 나중에 버튼이 없다")
        later?.tap(); sleep(2)
        XCTAssertTrue(app.tabBars.firstMatch.isHittable, "안내를 닫았는데 서재로 가지 않는다")
        app.terminate(); app.launch(); sleep(3)
        XCTAssertTrue(app.tabBars.firstMatch.isHittable, "다시 켜니 안내가 또 뜬다")
    }

    func test_ko() throws { try run("ko", "ko_KR") }
    func test_en_US() throws { try run("en", "en_US") }
}
