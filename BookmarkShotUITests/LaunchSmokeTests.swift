import XCTest

/// 앱이 켜지는지만 본다. 꼼꼼한 검사는 분리된 QA 세션이 QA/ 아래에 쓴다.
final class LaunchSmokeTests: XCTestCase {
    func testAppLaunches() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
    }

    /// 오늘의 문장에서 고른 '만나는 빈도' 는 앱이 바로 꺼져도 남는다. 사용자 서재 대신 시험용 파일에 데모 서재를 둔다.
    func testReviewFrequencySurvivesRelaunch() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let seed = dir.appendingPathComponent("seed.json")
        try Data(#"{"books":[{"title":"책","author":"저자"}],"quotes":[{"book":0,"text":"첫 문장","days_ago":1}]}"#.utf8).write(to: seed)

        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-ScreenshotSeed", seed.path,
                               "-ScreenshotStore", dir.appendingPathComponent("test.store").path, "-ScreenshotScene", "daily"]
        app.launch()
        let frequency = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '만나는 빈도'")).firstMatch
        XCTAssertTrue(frequency.waitForExistence(timeout: 20))
        XCTAssertTrue(frequency.label.hasSuffix("보통"))
        frequency.tap()
        app.buttons["더 자주"].firstMatch.tap()
        XCTAssertTrue(frequency.wait(for: \.label, toEqual: "만나는 빈도, 더 자주", timeout: 5))

        app.terminate()
        app.launch()
        XCTAssertTrue(frequency.waitForExistence(timeout: 20))
        XCTAssertTrue(frequency.label.hasSuffix("더 자주"), "다시 켜니 '\(frequency.label)' 로 돌아갔다")
    }
}
