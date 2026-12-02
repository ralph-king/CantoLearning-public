import XCTest
import UIKit

final class LessonUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }
    /// SwiftUI can report controls below the viewport or behind the stage footer
    /// as hittable. Require the entire control inside the visible content area.
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 {
            if element.exists {
                let frame = element.frame
                let top = app.navigationBars.firstMatch.frame.maxY + 12
                let footer = app.buttons["stage.next"]
                let bottom = footer.exists ? footer.frame.minY - 30 : app.frame.maxY - 80
                if frame.minY >= top, frame.maxY <= bottom, element.isHittable { return }
                if frame.minY < top { app.swipeDown() } else { app.swipeUp() }
            } else { app.swipeUp() }
        }
        XCTFail("Could not reveal \(element)")
    }
    func testSelectionSeedsLessonAndPracticeScreenStartsWithoutRecording() throws {
        let app = XCUIApplication(); app.launch()
        XCTAssertTrue(app.buttons["lesson.paragraph"].waitForExistence(timeout: 15))
        app.buttons["lesson.paragraph"].tap()
        app.buttons["Jump to stage"].tap()
        app.buttons["4. Add a reason"].tap()
        app.buttons["phrases.p.connected.v1"].tap(); app.buttons["好耐冇見"].tap()
        let create = app.buttons["selection.create"]
        reveal(create, in: app)
        XCTAssertTrue(app.buttons["Listen to selection"].exists)
        create.tap()
        XCTAssertTrue(app.textFields["create.seed"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["create.seed"].value as? String, "好耐冇見")
        XCTAssertTrue(app.buttons["create.generate"].isEnabled)
        app.buttons["Close"].tap() // Do not make a paid generation call.
        let practice = app.buttons["practice.p.connected.v1"]
        reveal(practice, in: app)
        practice.tap()
        XCTAssertTrue(app.buttons["practice.record"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["practice.check"].isEnabled)
        XCTAssertFalse(app.buttons["practice.stop"].exists)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Local recording and honest transcript feedback controls"; shot.lifetime = .keepAlways; add(shot)
        app.buttons["Done"].tap()
    }
    func testExposureRowsExpandIntoContextWithReadingAndEnglish() throws {
        let app = XCUIApplication(); app.launch()
        XCTAssertTrue(app.buttons["lesson.paragraph"].waitForExistence(timeout: 15))
        app.buttons["lesson.paragraph"].tap()
        app.buttons["Jump to stage"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "1.")).firstMatch.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let row = app.descendants(matching: .any)["exposure.meal"].firstMatch
        for _ in 0..<12 { if row.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(row.exists)
        row.tap()
        for _ in 0..<8 { if app.staticTexts["selection.surface"].isHittable { break }; app.swipeUp() }
        XCTAssertEqual(app.staticTexts["selection.surface"].label, "Selected · 食飯")
        XCTAssertTrue(app.staticTexts["selection.gloss"].exists)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Expanded exposure with contextual meaning"; shot.lifetime = .keepAlways; add(shot)
    }
    func testVoiceSettingsExposePickerAndLocalDiagnosticReport() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 15))
        app.buttons["Settings"].tap()
        let voices = app.buttons["settings.voices"]
        for _ in 0..<6 {
            if voices.isHittable { break }
            app.swipeUp()
        }
        voices.tap()
        XCTAssertTrue(app.buttons["voices.refresh"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["voices.report"].waitForExistence(timeout: 90))
        XCTAssertTrue(app.staticTexts["voices.report"].label.contains("Compatible Hong Kong Cantonese voices:"))
        XCTAssertTrue(app.descendants(matching: .any)["voices.selection"].exists)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Cantonese voice picker and diagnostic report"; shot.lifetime = .keepAlways; add(shot)
    }
    @MainActor func testUnifiedHighlighterOffersExplicitCharacterLookupWithoutPaidCall() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["lesson.paragraph"].waitForExistence(timeout: 15))
        app.buttons["lesson.paragraph"].tap()
        app.buttons["Jump to stage"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "1.")).firstMatch.tap()
        let text = app.textViews["text.meal.v1"]
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        let font = UIFont.preferredFont(forTextStyle: .title2)
        text.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: font.pointSize / 2, dy: 8 + font.lineHeight / 2)).tap()
        XCTAssertEqual(app.staticTexts["selection.surface"].label, "Selected · 食飯")
        reveal(app.buttons["Adjust characters"], in: app)
        app.buttons["Adjust characters"].tap()
        app.buttons["Remove last character"].tap()
        XCTAssertEqual(app.staticTexts["selection.surface"].label, "Selected · 食")
        XCTAssertTrue(app.buttons["character.lookup"].exists)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Unified highlighter offers explicit contextual lookup"; shot.lifetime = .keepAlways; add(shot)
        // Deliberately do not tap the paid lookup button in CI.
    }
    @MainActor func testSelectedCantoneseShowsNaturalMandarinEquivalent() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["lesson.paragraph"].waitForExistence(timeout: 15))
        app.buttons["lesson.paragraph"].tap()
        app.buttons["Jump to stage"].tap()
        app.buttons["4. Add a reason"].tap()
        let text = app.textViews["text.p.connected.v1"]
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        let font = UIFont.preferredFont(forTextStyle: .title2)
        func width(_ s: String) -> CGFloat { (s as NSString).size(withAttributes: [.font: font]).width }
        text.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: width("今晚我想同朋友一齊食飯。") + width("我") / 2, dy: 8 + font.lineHeight / 2)).tap()
        XCTAssertEqual(app.staticTexts["selection.surface"].label, "Selected · 我哋")
        XCTAssertEqual(app.staticTexts["selection.mandarin"].label, "我们")
        XCTAssertEqual(app.staticTexts["selection.pinyin"].label, "wǒmen")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Larger readings and selected Mandarin equivalent"; shot.lifetime = .keepAlways; add(shot)
    }
    func testBothModesShowTheirCompleteFinalStage() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["lesson.paragraph"].waitForExistence(timeout: 15))
        app.buttons["lesson.paragraph"].tap()
        app.buttons["Jump to stage"].tap()
        app.buttons["5. One complete paragraph"].tap()
        XCTAssertTrue(app.textViews["text.p.paragraph.v1"].waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Paragraph final stage"; screenshot.lifetime = .keepAlways; add(screenshot)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["lesson.dialogue"].tap()
        app.buttons["Jump to stage"].tap()
        app.buttons["6. 20 turns · 10 per speaker"].tap()
        XCTAssertTrue(app.textViews["text.d.a1.v1"].exists)
        for _ in 0..<30 {
            if app.textViews["text.d.b10.v1"].isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(app.textViews["text.d.b10.v1"].exists)
        let dialogue = XCTAttachment(screenshot: app.screenshot())
        dialogue.name = "Dialogue final turns"; dialogue.lifetime = .keepAlways; add(dialogue)
    }
    func testContextualPhraseSelectionAndExpansion() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["lesson.paragraph"].waitForExistence(timeout: 15))
        app.buttons["lesson.paragraph"].tap()
        app.buttons["Jump to stage"].tap()
        app.buttons["4. Add a reason"].tap()
        app.buttons["phrases.p.connected.v1"].tap()
        app.buttons["好耐冇見"].tap()
        XCTAssertEqual(app.staticTexts["selection.gloss"].label, "haven't seen each other for a long time")
        reveal(app.buttons["Add next"], in: app)
        app.buttons["Add next"].tap()
        XCTAssertEqual(app.staticTexts["selection.surface"].label, "Selected · 好耐冇見喇")
        app.buttons["Remove last"].tap()
        XCTAssertEqual(app.staticTexts["selection.surface"].label, "Selected · 好耐冇見")
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(app.staticTexts["selection.surface"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["selection.surface"].label, "Selected · 好耐冇見")
        let landscape = XCTAttachment(screenshot: app.screenshot())
        landscape.name = "Selection after landscape reflow"; landscape.lifetime = .keepAlways; add(landscape)
    }

    @MainActor func testNativeHandleDragsAcrossTwoCantoneseWords() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["lesson.paragraph"].waitForExistence(timeout: 15))
        app.buttons["lesson.paragraph"].tap()
        app.buttons["Jump to stage"].tap()
        app.buttons["4. Add a reason"].tap()
        let text = app.textViews["text.p.connected.v1"]
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        // These CJK fixtures fit on one line at the runner's default iPad text size.
        // Measure glyph advances rather than hardcode screen coordinates.
        let font = UIFont.preferredFont(forTextStyle: .title2)
        func width(_ string: String) -> CGFloat { (string as NSString).size(withAttributes: [.font: font]).width }
        let prefix = "今晚我想同朋友一齊食飯。我哋"
        let origin = text.coordinate(withNormalizedOffset: .zero)
        let word = origin.withOffset(CGVector(dx: width(prefix) + width("好") / 2, dy: 8 + font.lineHeight / 2))
        word.tap()
        let tapped = XCTAttachment(screenshot: app.screenshot())
        tapped.name = "After tapping native Cantonese text"; tapped.lifetime = .keepAlways; add(tapped)
        XCTAssertTrue(app.staticTexts["selection.surface"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["selection.surface"].label, "Selected · 好耐")
        let before = XCTAttachment(screenshot: app.screenshot())
        before.name = "Native word selection handles"; before.lifetime = .keepAlways; add(before)
        let handle = origin.withOffset(CGVector(dx: width(prefix + "好耐"), dy: 8 + font.lineHeight + 5))
        let end = origin.withOffset(CGVector(dx: width(prefix + "好耐冇見") - 2, dy: 8 + font.lineHeight / 2))
        handle.press(forDuration: 0.3, thenDragTo: end)
        XCTAssertEqual(app.staticTexts["selection.surface"].label, "Selected · 好耐冇見")
        XCTAssertEqual(app.staticTexts["selection.gloss"].label, "haven't seen each other for a long time")
        let after = XCTAttachment(screenshot: app.screenshot())
        after.name = "Native handle drag selects complete phrase"; after.lifetime = .keepAlways; add(after)
        app.buttons["clear.p.connected.v1"].tap()
        let cleared = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.staticTexts["selection.surface"])
        XCTAssertEqual(XCTWaiter.wait(for: [cleared], timeout: 5), .completed)
        XCTAssertFalse(app.buttons["clear.p.connected.v1"].isEnabled)
        let clearShot = XCTAttachment(screenshot: app.screenshot())
        clearShot.name = "Cleared native selection"; clearShot.lifetime = .keepAlways; add(clearShot)
    }

    func testCreationAndBackupScreensAreAvailableOffline() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["library.create"].waitForExistence(timeout: 15))
        app.buttons["library.create"].tap()
        XCTAssertTrue(app.textFields["create.topic"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["create.generate"].isEnabled)
        app.buttons["Close"].tap()
        app.buttons["Settings"].tap()
        let backup = app.buttons["settings.backup"]
        for _ in 0..<6 {
            if backup.isHittable { break }
            app.swipeUp()
        }
        backup.tap()
        XCTAssertTrue(app.buttons["backup.export"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["backup.import"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Backup and restore"; screenshot.lifetime = .keepAlways; add(screenshot)
    }
}
