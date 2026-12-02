import Foundation
import XCTest
@testable import CantoCore

final class CoreTests: XCTestCase {
    private func library() throws -> LessonLibrary { try BundledLessonProvider().loadLibrary() }
    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: url) }
        return url
    }
    func testBundledLibraryLoadsOffline() throws {
        let value = try library()
        XCTAssertEqual(value.lessons.count, 2)
        XCTAssertEqual(value.lessons.map(\.units.count), [9, 22])
        try LessonValidator.validate(value)
    }
    func testDialoguePrefixesAndExactReferences() throws {
        let lesson = try library().lessons[1]
        let final = lesson.units(in: lesson.stages[5])
        XCTAssertEqual(final.count, 20)
        XCTAssertEqual(final.filter { $0.speakerID == "A" }.count, 10)
        XCTAssertEqual(final.filter { $0.speakerID == "B" }.count, 10)
        for (stage, count) in zip(lesson.stages.dropFirst(2), [2, 6, 10, 20]) {
            XCTAssertEqual(lesson.units(in: stage), Array(final.prefix(count)))
        }
        XCTAssertEqual(final.last?.text, "好，一陣見！")
    }
    func testOneParagraphAndCumulativeText() throws {
        let lesson = try library().lessons[0]
        let units = lesson.stages.map { lesson.units(in: $0)[0] }
        XCTAssertTrue(units[3].text.hasPrefix(units[2].text))
        XCTAssertTrue(units[4].text.hasPrefix(units[3].text))
        XCTAssertFalse(units[4].text.contains(where: \.isNewline))
        XCTAssertEqual(units[4].text.filter { $0 == "。" }.count, 5)
    }
    func testNestedSelectionAndOfflineFallback() throws {
        let unit = try XCTUnwrap(library().lessons[0].units.first { $0.id == "p.s2.v1" })
        let phrase = TokenSelection(start: 1, end: 3)
        XCTAssertEqual(phrase.surface(in: unit), "好耐冇見")
        XCTAssertEqual(phrase.cachedSpan(in: unit)?.english, "haven't seen each other for a long time")
        XCTAssertEqual(phrase.reading(in: unit), "hou2 noi6 mou5 gin3")
        XCTAssertEqual(phrase.cachedSpan(in: unit)?.mandarin?.text, "好久没见")
        XCTAssertEqual(TokenSelection(start: 1, end: 2).cachedSpan(in: unit)?.text, "好耐")
        XCTAssertEqual(TokenSelection(start: 2, end: 3).cachedSpan(in: unit)?.text, "冇見")
        XCTAssertNil(TokenSelection(start: 1, end: 6).cachedSpan(in: unit))
        XCTAssertEqual(TokenSelection(start: 1, end: 6).surface(in: unit), "好耐冇見喇，所以")
        XCTAssertNil(TokenSelection(start: -1, end: 2).range(in: unit))
        XCTAssertNil(TokenSelection(start: 1, end: 99).surface(in: unit))
    }
    func testRepeatedOccurrencesUseDifferentStringRanges() throws {
        let unit = try XCTUnwrap(library().lessons[0].units.first { $0.kind == .paragraph })
        let spans = unit.spans.filter { $0.text == "我哋" }
        XCTAssertEqual(spans.count, 3)
        var starts = Set<String.Index>()
        for span in spans {
            let range = try XCTUnwrap(TokenSelection(start: span.start, end: span.end).range(in: unit))
            XCTAssertEqual(String(unit.text[range]), "我哋")
            starts.insert(range.lowerBound)
        }
        XCTAssertEqual(starts.count, 3)
    }
    func testUnicodeExtendedGraphemeRanges() throws {
        var unit = try library().lessons[0].units[0]
        let values = ["👩🏽‍💻", "e\u{301}", "食飯", "，", "食飯"]
        unit.tokens = values.enumerated().map { Token(id: "t\($0.offset)", text: $0.element, jyutping: "", gloss: "test-only") }
        unit.text = values.joined()
        for index in values.indices {
            let range = try XCTUnwrap(TokenSelection(start: index, end: index + 1).range(in: unit))
            XCTAssertEqual(String(unit.text[range]), values[index])
        }
        // String equality treats canonical equivalents as equal; lesson storage must
        // retain the original bytes rather than silently normalizing its display text.
        unit.text = values.joined().precomposedStringWithCanonicalMapping
        XCTAssertNil(TokenSelection(start: 0, end: 1).range(in: unit))
    }
    func testValidationRejectsMalformedInputs() throws {
        let source = try library()
        let mutations: [(inout LessonLibrary) -> Void] = [
            { $0.schemaVersion = 2 },
            { $0.lessons[0].stages[0].unitIDs = ["missing"] },
            { $0.lessons[0].stages[0].newLearningPointIDs = ["missing"] },
            { $0.lessons[1].stages[5].unitIDs.removeLast() },
            { $0.lessons[1].units[3].speakerID = "A" },
            { $0.lessons[1].stages[3].unitIDs.reverse() },
            { $0.lessons[0].units[2].spans[0].start = -1 },
            { $0.lessons[0].units[2].spans[0].end = 999 },
            { $0.lessons[0].units[2].spans[0].end = 0 },
            { $0.lessons[0].units[2].spans[0].text = "wrong" },
            { $0.lessons[0].units[2].spans[0].jyutping = "gam1" },
            { $0.lessons[0].units[2].mandarin.pinyin = "" },
            { $0.lessons[0].units[2].hokkien.dialect = "POJ" },
            { $0.lessons[1].units[0].mandarin.pinyin = "wrong" },
            { $0.lessons[0].units[2].spans.removeFirst() }
        ]
        for (index, mutation) in mutations.enumerated() {
            var altered = source
            mutation(&altered)
            XCTAssertThrowsError(try LessonValidator.validate(altered), "Mutation \(index)")
        }
        for raw in ["{", "{}", "{\"refusal\":\"no\"}", "{\"error\":{\"code\":\"rate_limit\"}}"] {
            XCTAssertThrowsError(try BundledLessonProvider.decode(Data(raw.utf8)))
        }
    }
    func testValidatorRejectsGraphemeSplits() throws {
        var data = try library()
        var unit = data.lessons[0].units[2]
        unit.tokens[0].text = "e"
        unit.tokens[1].text = "\u{301}"
        unit.text = unit.tokens.map(\.text).joined()
        data.lessons[0].units[2] = unit
        XCTAssertThrowsError(try LessonValidator.validate(data)) { error in
            XCTAssertEqual(error.localizedDescription, "Token splits a Unicode grapheme.")
        }
    }
    func testValidatorRejectsSecondParagraphAfterValidTokenization() throws {
        var lesson = try library().lessons[0]
        let index = try XCTUnwrap(lesson.units.firstIndex { $0.kind == .paragraph })
        var unit = lesson.units[index]
        unit.tokens.append(Token(id: "newline", text: "\n", jyutping: "", gloss: "test paragraph break"))
        let start = unit.tokens.count - 1
        unit.spans.append(ContextSpan(id: "newline-span", start: start, end: start + 1, text: "\n", jyutping: "", english: "test paragraph break", learningPointIDs: []))
        unit.text += "\n"
        lesson.units[index] = unit
        XCTAssertThrowsError(try LessonValidator.validate(lesson)) { error in
            XCTAssertEqual(error.localizedDescription, "Final content must be one paragraph.")
        }
    }
    func testStateSurvivesFreshStoreAndTracksExposureWithoutGate() throws {
        let directory = try temporaryDirectory()
        let store = FileStateStore(directory: directory)
        XCTAssertNil(try store.load())
        var state = SavedState(lessons: try library().lessons)
        try state.visit(lessonID: state.lessons[0].id, stageIndex: 4, at: Date(timeIntervalSince1970: 123))
        state.settings.playbackRate = 0.75
        state.settings.showPinyin = false
        try store.save(state)
        XCTAssertEqual(try FileStateStore(directory: directory).load(), state)
        XCTAssertEqual(state.exposures["condition"]?.encounters, 1)
        XCTAssertThrowsError(try state.visit(lessonID: state.lessons[0].id, stageIndex: 99))
    }
    func testCorruptAndFutureStoreAreRetainedWithoutOverwrite() throws {
        let directory = try temporaryDirectory()
        let store = FileStateStore(directory: directory)
        let state = SavedState(lessons: try library().lessons)
        for bytes in [Data("{broken".utf8), try JSONEncoder().encode(futureState(state))] {
            try bytes.write(to: store.url)
            XCTAssertThrowsError(try store.load())
            XCTAssertThrowsError(try store.save(state))
            XCTAssertEqual(try Data(contentsOf: store.url), bytes)
        }
    }
    private func futureState(_ state: SavedState) -> SavedState { var copy = state; copy.schemaVersion = 99; return copy }
    func testInvalidSaveRetainsPreviousState() throws {
        let store = FileStateStore(directory: try temporaryDirectory())
        var state = SavedState(lessons: try library().lessons)
        try store.save(state)
        let original = try Data(contentsOf: store.url)
        state.settings.playbackRate = 2
        XCTAssertThrowsError(try store.save(state))
        XCTAssertEqual(try Data(contentsOf: store.url), original)
        state.settings.playbackRate = 1
        state.stageByLesson[state.lessons[0].id] = -1
        XCTAssertThrowsError(try store.save(state))
    }
    func testUnavailableProvidersNeverInventFeedback() {
        if case .unavailable(let reason) = UnavailableCantoneseAudioProvider().availability { XCTAssertFalse(reason.isEmpty) }
        if case .unavailable(let reason) = UnavailableAssessmentProvider().availability { XCTAssertTrue(reason.contains("not implemented")) }
    }
}
