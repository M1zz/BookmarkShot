import XCTest

/// 맨 마지막에 돈다: QA 시험이 남긴 책이 없게 치우고, 남은 것이 없는지 본다.
final class QAZCleanupTests: QABase {
    func testNoQABooksLeft() {
        launch()
        cleanupQABooks()
        goLibrary()
        sleep(1)
        let left = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'QA'")).count
        print("LIBRARY:", app.scrollViews.buttons.allElementsBoundByIndex.map { $0.label })
        XCTAssertEqual(left, 0, "QA 책이 남아 있다")
    }
}
