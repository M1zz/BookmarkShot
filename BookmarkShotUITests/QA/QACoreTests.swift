import XCTest

/// 스토어가 약속한 일을 끝까지 따라간다 + 강제 종료 뒤에도 남는지.
final class QACoreTests: QABase {

    /// 표지 없이 제목 · 저자만 적어 책을 꽂으면 서재에 보이고, 앱을 껐다 켜도 남는다.
    func test01_AddBook_ShowsInLibrary_AndSurvivesRelaunch() {
        launch()
        let title = unique("QA책")
        let before = bookCount() ?? 0
        XCTAssertTrue(addBook(title: title, author: "큐에이 저자"), "저장 버튼이 눌리지 않음")
        XCTAssertTrue(bookCell(title).waitForExistence(timeout: 5), "저장한 책이 서재에 없다")
        XCTAssertEqual(bookCount(), before + 1, "서재 권수가 늘지 않았다")
        relaunch()
        goLibrary()
        XCTAssertTrue(bookCell(title).waitForExistence(timeout: 5), "다시 켠 서재에 책이 없다")
        bookCell(title).tap()
        XCTAssertTrue(app.staticTexts["큐에이 저자"].waitForExistence(timeout: 3)
                      || app.staticTexts.matching(NSPredicate(format: "label CONTAINS '큐에이 저자'")).firstMatch.exists,
                      "다시 켠 뒤 책의 저자가 사라졌다")
    }

    /// 책을 지우면 서재에서 빠지고, 다시 켜도 돌아오지 않는다.
    func test02_DeleteBook_StaysDeletedAfterRelaunch() {
        launch()
        let title = unique("QA삭제")
        XCTAssertTrue(addBook(title: title))
        XCTAssertTrue(bookCell(title).waitForExistence(timeout: 5))
        let before = bookCount() ?? 0
        deleteBook(title)
        goLibrary()
        XCTAssertFalse(bookCell(title).waitForExistence(timeout: 2), "지운 책이 서재에 남아 있다")
        XCTAssertEqual(bookCount() ?? 0, before - 1)
        relaunch()
        goLibrary()
        sleep(2)
        XCTAssertFalse(bookCell(title).exists, "지운 책이 다시 켠 뒤 돌아왔다")
    }

    /// 책 지우기를 누르면 바로 지우지 않고 한 번 묻는다. 취소하면 그대로 남는다.
    func test03_DeleteBook_AsksFirst_CancelKeepsIt() {
        launch()
        let title = unique("QA취소")
        XCTAssertTrue(addBook(title: title))
        bookCell(title).tap()
        app.navigationBars.buttons["trash"].tap()
        let ask = app.sheets.firstMatch
        XCTAssertTrue(ask.waitForExistence(timeout: 3), "지우기 전에 묻는 창이 없다")
        XCTAssertTrue(ask.buttons["삭제"].exists, "묻는 창에 삭제 버튼이 없다")
        // 묻는 창 바깥을 눌러 닫는다(취소)
        let outside = app.otherElements["PopoverDismissRegion"]
        if outside.exists { outside.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap() }
        else if app.buttons["취소"].exists { app.buttons["취소"].tap() }
        sleep(1)
        goLibrary()
        XCTAssertTrue(bookCell(title).waitForExistence(timeout: 3), "취소했는데 책이 사라졌다")
    }

    /// 책 추가에서 취소하면 아무것도 생기지 않는다. 제목 없이는 저장할 수 없다.
    func test04_AddBook_CancelAndEmptyTitle() {
        launch()
        let before = bookCount() ?? 0
        app.navigationBars.buttons["책 추가"].tap()
        let save = app.navigationBars["책 추가"].buttons["저장"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled, "제목이 비었는데 저장이 눌린다")
        let t = app.textFields["제목"]; t.tap(); t.typeText("QA버림")
        app.navigationBars["책 추가"].buttons["취소"].tap()
        sleep(1)
        XCTAssertFalse(bookCell("QA버림").exists, "취소했는데 책이 생겼다")
        XCTAssertEqual(bookCount() ?? 0, before)
    }

    /// 스토어: "책 10권까지는 무료". 무료 상태라면 11번째 책은 그냥 꽂히지 않아야 한다(페이월 등).
    func test05_FreeTier_BookLimit() throws {
        launch()
        // 무료인지 확인: 설정의 iCloud 스위치가 'Pro 필요'로 잠겨 있으면 무료(또는 Plus)
        app.navigationBars.buttons["설정"].tap()
        let upsell = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '밑줄 Plus'")).firstMatch
        let isFree = upsell.waitForExistence(timeout: 3)
        closeSettings()
        try XCTSkipUnless(isFree, "이 기기는 유료 상태라 한도를 볼 수 없다")
        goLibrary()
        var count = bookCount() ?? 0
        try XCTSkipIf(count > 10, "이미 10권이 넘게 있다")
        var i = 0
        while count < 10 {
            i += 1
            XCTAssertTrue(addBook(title: "QA한도\(i)"), "\(count + 1)번째 책을 꽂지 못했다(한도 10권 전)")
            count = bookCount() ?? count
        }
        // 11번째
        app.navigationBars.buttons["책 추가"].tap()
        sleep(2)
        shot("book-11th")
        let t = app.textFields["제목"]
        if t.waitForExistence(timeout: 3) {
            t.tap(); t.typeText("QA한도초과")
            let save = app.navigationBars["책 추가"].buttons["저장"]
            if save.isEnabled { save.tap() }
            sleep(2)
            shot("book-11th-after-save")
            // 페이월이 떴으면 닫는다
            if app.buttons["닫기"].exists { app.buttons["닫기"].firstMatch.tap() }
            if app.navigationBars["책 추가"].exists { app.navigationBars["책 추가"].buttons["취소"].tap() }
            goLibrary()
            XCTAssertFalse(bookCell("QA한도초과").exists, "무료 상태에서 11번째 책이 그대로 꽂혔다(스토어: 10권까지 무료)")
        }
    }

    /// 문장 탭: 저장된 문장이 보이고, 즐겨찾기 거르기와 검색이 결과를 바꾼다.
    func test06_Quotes_FavoritesFilterAndSearch() throws {
        launch()
        app.tabBars.buttons["문장"].tap()
        let rows = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '\"'"))
        try XCTSkipUnless(rows.firstMatch.waitForExistence(timeout: 5), "저장된 문장이 없어 확인할 수 없다")
        let total = rows.count
        let first = rows.firstMatch.label
        // 검색: 첫 문장의 한 단어로 찾으면 남고, 없는 말로 찾으면 빈다
        let word = first.dropFirst().split(separator: " ").first.map(String.init) ?? ""
        app.swipeDown()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 3), "문장 검색칸이 없다(스토어: 문장 · 메모 · 책 제목으로 검색)")
        search.tap(); search.typeText(word)
        sleep(1)
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 3), "있는 단어('\(word)')로 찾았는데 결과가 없다")
        search.buttons.firstMatch.tap() // 지우기
        search.typeText("ㅋㅋ없는말QA")
        sleep(1)
        XCTAssertEqual(rows.count, 0, "없는 말로 찾았는데 문장이 나온다")
        for l in ["닫기", "취소"] where app.buttons[l].exists { app.buttons[l].tap(); break }
        sleep(1)
        // 즐겨찾기만 보기
        app.navigationBars.buttons["즐겨찾기"].tap()
        sleep(1)
        let favRows = rows.allElementsBoundByIndex.filter { $0.exists }
        for r in favRows { XCTAssertTrue(r.label.contains("즐겨찾기"), "즐겨찾기 거르기에 즐겨찾기 아닌 문장이 섞임: \(r.label)") }
        app.navigationBars.buttons["즐겨찾기"].tap()
        sleep(1)
        XCTAssertEqual(rows.count, total, "즐겨찾기 거르기를 끄니 문장 수가 돌아오지 않는다")
    }

    /// 오늘의 문장: 저장한 문장 하나를 보여 주고, 카드 이미지로 공유할 수 있다.
    func test07_TodayQuote_ShowsSavedQuote_AndShareCard() throws {
        launch()
        app.tabBars.buttons["문장"].tap()
        let rows = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '\"'"))
        try XCTSkipUnless(rows.firstMatch.waitForExistence(timeout: 5), "저장된 문장이 없다")
        let saved = rows.allElementsBoundByIndex.map { $0.label }
        app.tabBars.buttons["오늘의 문장"].tap()
        let share = app.buttons["이미지로 공유"]
        XCTAssertTrue(share.waitForExistence(timeout: 5), "오늘의 문장 화면에 공유 버튼이 없다")
        let shown = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '\"'")).firstMatch
        XCTAssertTrue(shown.exists, "오늘의 문장이 비어 있다")
        XCTAssertTrue(saved.contains { $0.hasPrefix(shown.label) }, "오늘의 문장('\(shown.label)')이 저장한 문장 목록에 없다")
        share.tap()
        let sheet = app.otherElements["ActivityListView"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 8), "이미지로 공유를 눌렀는데 공유 창이 안 뜬다")
        shot("share-card")
        let close = app.buttons.matching(NSPredicate(format: "label IN {'닫기','Close'}")).firstMatch
        if close.exists { close.tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap() }
    }

    /// 오늘의 문장 '만나는 빈도' 를 바꾸면 다시 켠 뒤에도 남는다(끝나면 원래대로 돌린다).
    func test08_Frequency_SettingPersists() throws {
        launch()
        app.tabBars.buttons["오늘의 문장"].tap()
        let freq = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '만나는 빈도'")).firstMatch
        try XCTSkipUnless(freq.waitForExistence(timeout: 5), "빈도 버튼이 없다(문장이 없음)")
        let original = freq.label
        freq.tap()
        sleep(1)
        shot("freq-menu")
        let options = app.buttons.allElementsBoundByIndex.filter {
            $0.exists && $0.isHittable && !$0.label.isEmpty && !$0.label.hasPrefix("만나는 빈도") &&
            !["이미지로 공유", "들려주기", "올해의 문장", "서재", "문장", "오늘의 문장"].contains($0.label) && !$0.label.hasPrefix("다음 문장")
        }
        guard let pick = options.first(where: { !original.hasSuffix($0.label) }) else {
            XCTFail("빈도 메뉴에 고를 것이 없다: \(options.map { $0.label })"); return
        }
        let picked = pick.label
        pick.tap()
        sleep(1)
        XCTAssertTrue(freq.label.hasSuffix(picked), "빈도를 '\(picked)'로 골랐는데 버튼이 '\(freq.label)'")
        sleep(5) // 저장할 틈을 넉넉히 준다
        app.tabBars.buttons["서재"].tap(); sleep(1)
        relaunch()
        app.tabBars.buttons["오늘의 문장"].tap()
        XCTAssertTrue(freq.waitForExistence(timeout: 5))
        let after = freq.label
        shot("freq-after-relaunch")
        // 원래대로
        freq.tap(); sleep(1)
        let origValue = original.components(separatedBy: ", ").last ?? ""
        let back = app.buttons[origValue]
        if back.exists { back.tap() }
        XCTAssertTrue(after.hasSuffix(picked), "다시 켜니 빈도가 '\(after)'로 돌아갔다(고른 것: \(picked))")
    }

    /// 매일 문장 알림을 켜면 다시 켠 뒤에도 켜져 있다(끝나면 끈다).
    func test09_DailyReminder_TogglePersists() {
        launch()
        addUIInterruptionMonitor(withDescription: "알림 권한") { alert in
            for l in ["허용", "Allow"] where alert.buttons[l].exists { alert.buttons[l].tap(); return true }
            return false
        }
        app.navigationBars.buttons["설정"].tap()
        let sw = app.switches["매일 문장 알림"]
        XCTAssertTrue(sw.waitForExistence(timeout: 5))
        let wasOn = (sw.value as? String) == "1"
        sw.switches.firstMatch.tap()
        sleep(2)
        // 시스템 알림 권한 창은 스프링보드에 뜬다
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for l in ["허용", "Allow"] where sb.buttons[l].waitForExistence(timeout: 2) { sb.buttons[l].tap() }
        sleep(1)
        let nowOn = (sw.value as? String) == "1"
        XCTAssertNotEqual(nowOn, wasOn, "알림 스위치를 눌러도 바뀌지 않는다")
        shot("reminder-on")
        relaunch()
        app.navigationBars.buttons["설정"].tap()
        XCTAssertTrue(sw.waitForExistence(timeout: 5))
        let afterOn = (sw.value as? String) == "1"
        if afterOn != wasOn { sw.switches.firstMatch.tap(); sleep(1) } // 원래대로
        XCTAssertEqual(afterOn, nowOn, "다시 켜니 알림 설정이 돌아갔다")
    }
}
