import Foundation
import XCTest
@testable import CantoCore

final class LearningContextTests: XCTestCase {
    func testUnifiedSelectionPreservesWordAndPhraseButAllowsSingleCharacter() throws {
        let unit = try XCTUnwrap(BundledLessonProvider().loadLibrary().lessons[0].units.first { $0.id == "p.paragraph.v1" })
        let map = try XCTUnwrap(TokenTextMap(unit: unit))
        let index = try XCTUnwrap(unit.tokens.firstIndex { $0.text == "六點" })
        let word = try XCTUnwrap(map.unifiedSelection(covering: map.ranges[index]))
        XCTAssertNil(word.characters)
        XCTAssertEqual(word.surface(in: unit), "六點")
        let character = try XCTUnwrap(map.unifiedSelection(covering: NSRange(location: map.ranges[index].location, length: 1)))
        XCTAssertEqual(character.surface(in: unit), "六")
        XCTAssertEqual(LocalCharacterLookup.meaning(for: character, in: unit)?.english, "six")
        XCTAssertNil(map.unifiedSelection(covering: NSRange(location: NSNotFound, length: 1)))
        XCTAssertNil(map.unifiedSelection(covering: NSRange(location: 0, length: Int.max)))
    }
    func testDialogueVoiceSlotsStayStableAcrossStagesAndCustomSpeakerIDs() throws {
        var lesson = try BundledLessonProvider().loadLibrary().lessons[1]
        let first = try XCTUnwrap(lesson.units.compactMap(\.speakerID).first)
        for i in lesson.units.indices where lesson.units[i].speakerID != nil { lesson.units[i].speakerID = lesson.units[i].speakerID == first ? "friend" : "learner" }
        for stage in lesson.stages {
            let turns = lesson.units(in: stage).filter { $0.speakerID != nil }
            for (index, unit) in turns.enumerated() { XCTAssertEqual(lesson.voiceSlot(for: unit), index % 2 == 0 ? "A" : "B") }
        }
    }
    func testExposureUsesLinkedOccurrenceNotFirstMatchingString() throws {
        var lesson = try BundledLessonProvider().loadLibrary().lessons[0]
        let point = try XCTUnwrap(lesson.learningPoints.first { lesson.context(for: $0) != nil })
        let original = try XCTUnwrap(lesson.context(for: point))
        var decoy = original.0
        decoy.id = "unrelated"
        for i in decoy.spans.indices { decoy.spans[i].learningPointIDs = []; decoy.spans[i].english = "wrong context" }
        lesson.units.insert(decoy, at: 0)
        let found = try XCTUnwrap(lesson.context(for: point))
        XCTAssertEqual(found.0.id, original.0.id)
        XCTAssertEqual(found.1.surface(in: found.0), point.expression)
    }
    func testTranscriptComparisonIgnoresPunctuationButNeverClaimsToneAccuracy() {
        XCTAssertEqual(TranscriptComparison.normalized("我哋，食飯。\n"), "我哋食飯")
        XCTAssertTrue(TranscriptComparison.message(target: "食飯。", transcript: "食飯").contains("does not verify pronunciation or tones"))
        XCTAssertTrue(TranscriptComparison.message(target: "食飯", transcript: "飲茶").contains("differs"))
        XCTAssertTrue(TranscriptComparison.message(target: "食飯", transcript: " 。 ").contains("No words"))
    }
}
