import XCTest

/// 주요 화면의 버튼을 하나씩 눌러, 반응 없음 · 죽음 · 막다른 화면을 잡는다.
/// 결제 확정 · 바깥 링크 · 리뷰는 누르지 않는다.
final class QAButtonsTests: QABase {

    private func openSettings() {
        app.tabBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons["설정"].tap()
        XCTAssertTrue(app.navigationBars["설정"].waitForExistence(timeout: 5), "설정이 열리지 않는다")
        dismissSiriTip()
    }

    private func scrollTo(_ el: XCUIElement) {
        for _ in 0..<6 where !(el.exists && el.isHittable) { app.swipeUp() }
    }

    /// 누르면 새 화면이 뜨고, 그 화면에서 돌아올 길이 있어야 한다.
    private func pushAndBack(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let b = app.buttons[label].firstMatch
        scrollTo(b)
        XCTAssertTrue(b.exists, "설정에 '\(label)' 가 없다", file: file, line: line)
        b.tap()
        sleep(2)
        XCTAssertEqual(app.state, .runningForeground, "'\(label)' 를 누르니 앱이 죽었다", file: file, line: line)
        let moved = !app.navigationBars["설정"].exists || app.navigationBars.count > 1 || app.sheets.count > 0
        if !moved { shot("noreact-\(label)") }
        XCTAssertTrue(moved, "'\(label)' 를 눌러도 아무 반응이 없다", file: file, line: line)
        // 돌아가기
        let back = app.navigationBars.buttons["BackButton"]
        if back.exists && back.isHittable { back.tap() }
        else {
            var closed = false
            for l in ["닫기", "완료", "취소", "Close", "Done"] {
                let c = app.buttons[l].firstMatch
                if c.exists && c.isHittable { c.tap(); closed = true; break }
            }
            if !closed { app.swipeDown(velocity: .fast) }
        }
        sleep(1)
        let home = app.navigationBars["설정"].exists || app.tabBars.firstMatch.isHittable
        if !home { shot("deadend-\(label)") }
        XCTAssertTrue(home, "'\(label)' 화면에서 돌아올 길이 없다", file: file, line: line)
        if !app.navigationBars["설정"].exists { openSettings() }
    }

    func test01_Settings_Rows() {
        launch()
        openSettings()
        pushAndBack("밑줄 Plus · Pro, 책 · 문장 무제한, iCloud 동기화")
        pushAndBack("백업 및 복원")
        pushAndBack("Siri와 단축어")
        pushAndBack("앞으로 만들 기능")
        pushAndBack("친구에게 소개하기")
        pushAndBack("텍스트로 내보내기")
        pushAndBack("CSV로 내보내기")
        pushAndBack("마크다운으로 내보내기 (노션 · 옵시디언)")
        pushAndBack("피드백 보내기")
        let tip = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '개발자 응원하기'")).firstMatch
        scrollTo(tip)
        pushAndBack(tip.label)
        // 링크 · 리뷰는 있는지만 본다
        XCTAssertTrue(app.links["개인정보 처리방침"].exists || { scrollTo(app.links["개인정보 처리방침"]); return app.links["개인정보 처리방침"].exists }())
        XCTAssertTrue(app.links["지원 페이지"].exists)
        XCTAssertTrue(app.buttons["리뷰 남기기"].exists)
    }

    /// iCloud 동기화 스위치는 Pro 가 아니면 잠겨 있다고 말하고, 누르면 안내(페이월)로 간다.
    func test02_ICloudSwitch_WhenLocked() throws {
        launch()
        openSettings()
        let sw = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'iCloud 동기화'")).firstMatch
        XCTAssertTrue(sw.waitForExistence(timeout: 3))
        try XCTSkipUnless(sw.label.contains("잠김"), "이 기기는 Pro 라 잠금 상태가 아니다")
        sw.switches.firstMatch.tap()
        sleep(2)
        shot("icloud-locked-tap")
        let reacted = app.navigationBars.count > 1 || !app.navigationBars["설정"].isHittable
            || app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Pro'")).count > 2
        XCTAssertEqual((sw.value as? String) ?? "0", "0", "잠겼는데 스위치가 켜졌다")
        XCTAssertTrue(reacted, "잠긴 iCloud 스위치를 눌러도 아무 안내가 없다")
    }

    func test03_Today_Buttons() throws {
        launch()
        app.tabBars.buttons["오늘의 문장"].tap()
        let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '다음 문장'")).firstMatch
        try XCTSkipUnless(next.waitForExistence(timeout: 5), "문장이 없다")
        next.tap(); sleep(1)
        XCTAssertEqual(app.state, .runningForeground)
        app.buttons["들려주기"].tap(); sleep(2)
        XCTAssertEqual(app.state, .runningForeground, "들려주기를 누르니 앱이 죽었다")
        // 올해의 문장
        app.navigationBars.buttons["올해의 문장"].tap(); sleep(2)
        shot("year")
        XCTAssertFalse(app.navigationBars["오늘의 문장"].isHittable && app.buttons["이미지로 공유"].isHittable, "올해의 문장을 눌러도 반응이 없다")
        var closed = false
        for l in ["닫기", "완료", "Close", "Done"] where app.buttons[l].exists && app.buttons[l].isHittable { app.buttons[l].tap(); closed = true; break }
        if !closed { app.swipeDown(velocity: .fast) }
        sleep(1)
        XCTAssertTrue(app.tabBars.firstMatch.isHittable, "올해의 문장에서 돌아올 길이 없다")
    }

    func test04_Book_ScrapSheet_OpensAndCloses() {
        launch()
        let title = unique("QA버튼")
        XCTAssertTrue(addBook(title: title))
        bookCell(title).tap()
        app.buttons["구절 스크랩"].tap()
        XCTAssertTrue(app.navigationBars["구절 스크랩"].waitForExistence(timeout: 5), "구절 스크랩이 열리지 않는다")
        XCTAssertTrue(app.buttons["카메라로 찍기"].exists)
        XCTAssertTrue(app.buttons["사진첩에서 여러 장 꺼내기"].exists)
        app.navigationBars["구절 스크랩"].buttons["닫기"].tap()
        XCTAssertTrue(app.buttons["구절 스크랩"].waitForExistence(timeout: 3), "구절 스크랩을 닫지 못한다")
        // 사진첩 고르기 창을 열고 닫기만 한다
        app.buttons["구절 스크랩"].tap()
        app.buttons["사진첩에서 여러 장 꺼내기"].tap()
        sleep(3)
        shot("photo-picker")
        XCTAssertEqual(app.state, .runningForeground)
        let cancel = app.buttons["취소"].firstMatch
        if cancel.exists { cancel.tap() } else { app.swipeDown(velocity: .fast) }
        sleep(1)
    }

    func test05_QuoteDetail_ShowsBookAndBack() throws {
        launch()
        app.tabBars.buttons["문장"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '\"'")).firstMatch
        try XCTSkipUnless(row.waitForExistence(timeout: 5), "문장이 없다")
        row.tap()
        XCTAssertTrue(app.navigationBars["스크랩"].waitForExistence(timeout: 5), "문장을 눌러도 자세히 화면이 안 열린다")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '책, '")).firstMatch.exists, "문장 자세히에 어느 책인지 없다")
        app.navigationBars.buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars["문장"].waitForExistence(timeout: 3))
    }
}
