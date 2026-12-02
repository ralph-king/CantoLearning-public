import XCTest
@testable import CantoCore

final class BackupReadingTests: XCTestCase {
    func testEveryBundledLexicalSpanHasContextualMandarin() throws {
        let library = try BundledLessonProvider().loadLibrary()
        for unit in library.lessons.flatMap(\.units) {
            for span in unit.spans where !span.jyutping.isEmpty {
                let selection = TokenSelection(start: span.start, end: span.end)
                let reference = try XCTUnwrap(MandarinLookup.reference(for: selection, in: unit), span.text)
                XCTAssertFalse(reference.pinyin.isEmpty)
                if span.text == "我哋" { XCTAssertEqual(reference.text, "我们"); XCTAssertEqual(reference.pinyin, "wǒmen") }
            }
        }
        var changed = library.lessons[0].units.last!
        changed.id = "different-context"
        let index = try XCTUnwrap(changed.tokens.firstIndex { $0.text == "我哋" })
        XCTAssertNil(MandarinLookup.reference(for: TokenSelection(start: index, end: index + 1), in: changed))
    }
    func testTaiwaneseFallbackLabelsAndUnavailableSpanFallback() throws {
        let reference = HokkienLookup.effective(nil, for: "一齊")
        XCTAssertEqual(reference.text, "做伙")
        XCTAssertEqual(reference.dialect, "Taiwanese Hokkien")
        XCTAssertTrue(reference.notes.contains("Not verified Philippine Hokkien"))
        try LessonValidator.validateHokkien(reference)
        let missing = HokkienLookup.reference(for: "unknown")
        XCTAssertEqual(HokkienLookup.effective(missing, for: "一齊"), reference)
        XCTAssertEqual(HokkienLookup.reference(for: "一齊朋友").status, .unavailable)
    }
    func testPunctuationWithoutChangingCanonicalReadings() throws {
        let library = try BundledLessonProvider().loadLibrary()
        let unit = try XCTUnwrap(library.lessons[0].units.first { $0.id == "p.connected.v1" })
        let text = ReadingFormatter.jyutping(unit.tokens)
        XCTAssertTrue(text.contains("faan6。"))
        XCTAssertTrue(text.contains("laa3，"))
        XCTAssertTrue(text.hasSuffix("gai2。"))
        XCTAssertFalse(unit.jyutping.contains("."))
        let turn = library.lessons[1].units(in: library.lessons[1].stages[5])[0]
        XCTAssertTrue(ReadingFormatter.jyutping(turn.tokens).hasSuffix("？"))
        XCTAssertTrue(TokenSelection(start: 0, end: turn.tokens.count).displayReading(in: turn).hasSuffix("？"))
        try LessonValidator.validate(library)
    }
    func testRestoreOriginalNameRemovesLaterRenameButKeepsUnrelatedNames() throws {
        let lessons = try BundledLessonProvider().loadLibrary().lessons
        let original = SavedState(lessons: [lessons[0]]) // Legacy nil lessonNames is intentional.
        let backup = try LibraryBackup.inspect(LibraryBackup.export(original))
        var current = SavedState(lessons: lessons)
        try current.rename(lessonID: lessons[0].id, title: "Dinner with Friend")
        try current.rename(lessonID: lessons[1].id, title: "Keep my dialogue name")
        let restored = try LibraryBackup.merge(backup, into: current)
        XCTAssertEqual(restored.title(for: lessons[0]), lessons[0].title)
        XCTAssertEqual(restored.title(for: lessons[1]), "Keep my dialogue name")
        XCTAssertEqual(restored.lessons, current.lessons)
        XCTAssertEqual(try LibraryBackup.merge(backup, into: restored), restored)
    }
    func testChinesePunctuationPreservesToneMarksApostrophesAndDecimals() {
        XCTAssertEqual(ReadingFormatter.chinesePunctuation("Nǐ hǎo, Xi'an! 3.5 fēn."), "Nǐ hǎo， Xi'an！ 3.5 fēn。")
        XCTAssertEqual(ReadingFormatter.chinesePunctuation("你好，朋友。"), "你好，朋友。")
    }
    func testBackupRoundTripMergeAndRenamePreserveIdentity() throws {
        let library = try BundledLessonProvider().loadLibrary()
        var original = SavedState(lessons: library.lessons)
        try original.visit(lessonID: library.lessons[0].id, stageIndex: 4)
        try original.rename(lessonID: library.lessons[0].id, title: "Dinner with friends")
        original.settings.showPinyin = false
        let data = try LibraryBackup.export(original, at: Date(timeIntervalSince1970: 1000))
        let preview = try LibraryBackup.inspect(data)
        XCTAssertEqual(preview.state, original)
        let restored = try LibraryBackup.merge(preview, into: SavedState(lessons: library.lessons))
        XCTAssertEqual(restored, original)
        XCTAssertEqual(restored.lessons, library.lessons)
        XCTAssertEqual(restored.title(for: library.lessons[0]), "Dinner with friends")
        XCTAssertEqual(try LibraryBackup.merge(preview, into: restored), restored, "Restoring twice must not duplicate lessons or encounters")
    }
    func testBackupDamageFutureVersionsAndConflictsAreRejected() throws {
        let original = SavedState(lessons: try BundledLessonProvider().loadLibrary().lessons)
        let data = try LibraryBackup.export(original)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["sha256"] = "wrong"
        XCTAssertThrowsError(try LibraryBackup.inspect(JSONSerialization.data(withJSONObject: object)))
        object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["version"] = 99
        XCTAssertThrowsError(try LibraryBackup.inspect(JSONSerialization.data(withJSONObject: object)))
        XCTAssertThrowsError(try LibraryBackup.inspect(Data("not JSON".utf8)))
        var conflicting = original
        conflicting.lessons[0].title = "Changed content under the same ID"
        let preview = try LibraryBackup.inspect(LibraryBackup.export(conflicting))
        XCTAssertThrowsError(try LibraryBackup.merge(preview, into: original))
        XCTAssertNotEqual(original.lessons[0].title, conflicting.lessons[0].title)
    }
    func testOldSavedStateDecodesWithNoNamesAndCanAddWithoutDuplicates() throws {
        var state = SavedState(lessons: try BundledLessonProvider().loadLibrary().lessons)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
        object.removeValue(forKey: "lessonNames")
        let legacy = try JSONDecoder().decode(SavedState.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertNil(legacy.lessonNames)
        try legacy.validate()
        try state.add(state.lessons[0])
        XCTAssertEqual(state.lessons.count, 2)
        var new = state.lessons[0]; new.id = "new-local-id"
        try state.add(new)
        XCTAssertEqual(state.lessons.count, 3)
        XCTAssertThrowsError(try state.rename(lessonID: new.id, title: "  "))
    }
    func testHokkienLookupIsExactAndDoesNotTranslateByConcatenation() throws {
        let reference = HokkienLookup.reference(for: "食飯")
        XCTAssertEqual(reference.orthography, "POJ")
        XCTAssertEqual(reference.dialect, "Philippine Hokkien")
        XCTAssertEqual(reference.status, .draft)
        XCTAssertFalse(reference.sources.isEmpty)
        XCTAssertEqual(HokkienLookup.reference(for: "朋友食飯").status, .unavailable)
        try LessonValidator.validateHokkien(reference)
        var bad = reference; bad.dialect = "POJ"
        XCTAssertThrowsError(try LessonValidator.validateHokkien(bad))
    }
    func testRequestsAndConnectionsRejectUnsafeInputs() throws {
        let request = LessonRequest(mode: .dialogue, topic: "Breakfast", difficulty: "Beginner", seed: "", includeHokkien: true)
        try request.validate()
        var invalid = request; invalid.requestID = "../another-job"
        XCTAssertThrowsError(try invalid.validate())
        let token = String(repeating: "a", count: 40)
        let good = ServiceConnection(version: 1, url: "https://example.com", siteToken: token, appToken: token)
        XCTAssertEqual(try good.validatedURL().host, "example.com")
        for url in ["http://example.com", "https://user:pass@example.com", "https://example.com/path", "https://example.com?secret=1"] {
            var bad = good; bad.url = url; XCTAssertThrowsError(try bad.validatedURL())
        }
        var bad = good; bad.appToken = "sk-" + token; XCTAssertThrowsError(try bad.validatedURL())
    }
}
