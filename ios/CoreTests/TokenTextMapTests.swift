import Foundation
import XCTest
@testable import CantoCore

final class TokenTextMapTests: XCTestCase {
    func testCharacterModeSelectsSixInsideSixOClockWithoutSplittingWordsByDefault() throws {
        let unit = try unit("p.paragraph.v1")
        let map = try XCTUnwrap(TokenTextMap(unit: unit))
        let index = try XCTUnwrap(unit.tokens.firstIndex { $0.text == "六點" })
        let native = NSRange(location: map.ranges[index].location, length: 1)
        let word = try XCTUnwrap(map.selection(covering: native))
        let character = try XCTUnwrap(map.selection(covering: native, characterMode: true))
        XCTAssertEqual(word.surface(in: unit), "六點")
        XCTAssertEqual(character.surface(in: unit), "六")
        XCTAssertEqual(character.reading(in: unit), "luk6")
        XCTAssertNil(character.cachedSpan(in: unit))
        XCTAssertEqual(LocalCharacterLookup.meaning(for: character, in: unit)?.english, "six")
        XCTAssertEqual(LocalCharacterLookup.meaning(for: character, in: unit)?.mandarin?.pinyin, "liù")
        XCTAssertEqual(map.range(for: character), native)
        let request = try XCTUnwrap(CharacterLookupRequest(selection: character, unit: unit))
        XCTAssertEqual(request.character, "六")
        XCTAssertEqual(request.word, "六點")
        var duplicate = request; duplicate.requestID = UUID().uuidString
        XCTAssertEqual(try request.cacheKey(), try duplicate.cacheKey())
        duplicate.occurrenceID += "different"
        XCTAssertNotEqual(try request.cacheKey(), try duplicate.cacheKey())
    }
    func testCharacterModePreservesWholeGraphemesAndRepeatedOccurrenceIdentity() throws {
        var unit = try unit("p.connected.v1")
        unit.tokens = [Token(id: "a", text: "👩🏽‍💻e\u{301}", jyutping: "", gloss: "test"),
                       Token(id: "b", text: "六六", jyutping: "luk6 luk6", gloss: "test")]
        unit.text = unit.tokens.map(\.text).joined()
        let map = try XCTUnwrap(TokenTextMap(unit: unit))
        for index in map.characterRanges.indices {
            for offset in map.characterRanges[index].location..<NSMaxRange(map.characterRanges[index]) {
                let selection = try XCTUnwrap(map.selection(covering: NSRange(location: offset, length: 1), characterMode: true))
                XCTAssertEqual(selection.surface(in: unit), String(Array(unit.text)[index]))
                XCTAssertEqual(map.range(for: selection), map.characterRanges[index])
            }
        }
        let first = try XCTUnwrap(map.selection(covering: map.characterRanges[2], characterMode: true))
        let second = try XCTUnwrap(map.selection(covering: map.characterRanges[3], characterMode: true))
        XCTAssertNotEqual(first, second)
        let invalid = TokenSelection(start: 0, end: 2, characters: 3..<4)
        XCTAssertFalse(invalid.isValid(in: unit)); XCTAssertNil(map.range(for: invalid))
    }
    func testCharacterLookupDoesNotInventNumberSenseInsideAnUnrelatedWord() throws {
        let unit = try unit("p.connected.v1")
        let map = try XCTUnwrap(TokenTextMap(unit: unit))
        let index = try XCTUnwrap(unit.tokens.firstIndex { $0.text == "一齊" })
        let selection = try XCTUnwrap(map.selection(covering: NSRange(location: map.ranges[index].location, length: 1), characterMode: true))
        XCTAssertNil(LocalCharacterLookup.meaning(for: selection, in: unit))
        XCTAssertNotNil(CharacterLookupRequest(selection: selection, unit: unit))
    }
    private func unit(_ id: String) throws -> ContentUnit {
        try XCTUnwrap(BundledLessonProvider().loadLibrary().lessons[0].units.first { $0.id == id })
    }

    func testDraggedPartialWordsCoverWholeContextualPhrase() throws {
        let unit = try unit("p.connected.v1")
        let map = try XCTUnwrap(TokenTextMap(unit: unit))
        let start = try XCTUnwrap(unit.tokens.firstIndex { $0.text == "好耐" })
        let phrase = TokenSelection(start: start, end: start + 2)
        let range = try XCTUnwrap(map.range(for: phrase))
        // Native handles can be between characters inside the authored words.
        let selected = try XCTUnwrap(map.selection(covering: NSRange(location: range.location + 1, length: range.length - 2)))
        XCTAssertEqual(selected, phrase)
        XCTAssertEqual(selected.surface(in: unit), "好耐冇見")
        XCTAssertEqual(selected.cachedSpan(in: unit)?.english, "haven't seen each other for a long time")
        XCTAssertEqual(map.selection(covering: map.ranges[start]), TokenSelection(start: start, end: start + 1))
        XCTAssertEqual(map.selection(atUTF16Offset: range.location + 2), TokenSelection(start: start + 1, end: start + 2))
    }

    func testGraphemesRepeatedOccurrencesAndInvalidNativeRanges() throws {
        var unit = try unit("p.connected.v1")
        let words = ["👩🏽‍💻", "e\u{301}", "食飯", "，", "食飯"]
        unit.tokens = words.enumerated().map { Token(id: "t\($0.offset)", text: $0.element, jyutping: "", gloss: "test") }
        unit.text = words.joined()
        let map = try XCTUnwrap(TokenTextMap(unit: unit))
        for index in words.indices {
            let native = map.ranges[index]
            let selected = TokenSelection(start: index, end: index + 1)
            for offset in native.location..<NSMaxRange(native) {
                XCTAssertEqual(map.selection(covering: NSRange(location: offset, length: 1)), selected)
                XCTAssertEqual(map.selection(atUTF16Offset: offset), selected)
            }
            let swiftRange = try XCTUnwrap(Range(native, in: unit.text))
            XCTAssertEqual(String(unit.text[swiftRange]), words[index])
        }
        XCTAssertNotEqual(map.ranges[2], map.ranges[4])
        for bad in [NSRange(location: NSNotFound, length: 1), NSRange(location: 0, length: 0),
                    NSRange(location: 1, length: Int.max), NSRange(location: unit.text.utf16.count, length: 1)] {
            XCTAssertNil(map.selection(covering: bad))
        }
        XCTAssertNil(map.selection(atUTF16Offset: -1))
        XCTAssertNil(map.selection(atUTF16Offset: unit.text.utf16.count))
        XCTAssertNil(map.range(for: TokenSelection(start: -1, end: 2)))
        XCTAssertNil(map.range(for: TokenSelection(start: 0, end: words.count + 1)))
    }

    func testMapRejectsGraphemeSplitAndCanonicalButDifferentBytes() throws {
        var unit = try unit("p.connected.v1")
        unit.text = "e\u{301}"
        unit.tokens = [Token(id: "a", text: "e", jyutping: "", gloss: "test"),
                       Token(id: "b", text: "\u{301}", jyutping: "", gloss: "test")]
        XCTAssertNil(TokenTextMap(unit: unit))
        unit.tokens = [Token(id: "a", text: "é", jyutping: "", gloss: "test")]
        XCTAssertNil(TokenTextMap(unit: unit))
    }
}
