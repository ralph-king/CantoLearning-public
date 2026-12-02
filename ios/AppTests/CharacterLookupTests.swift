import XCTest
import CantoCore
@testable import CantoLearning

final class CharacterLookupTests: XCTestCase {
    @MainActor func testSavedCharacterMeaningReopensOfflineAndRejectsAnotherOccurrence() throws {
        let unit = try XCTUnwrap(BundledLessonProvider().loadLibrary().lessons[0].units.last)
        let map = try XCTUnwrap(TokenTextMap(unit: unit))
        let index = try XCTUnwrap(unit.tokens.firstIndex { $0.text == "六點" })
        let selected = try XCTUnwrap(map.selection(covering: NSRange(location: map.ranges[index].location, length: 1), characterMode: true))
        let request = try XCTUnwrap(CharacterLookupRequest(selection: selected, unit: unit))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let requestJSON = try JSONSerialization.jsonObject(with: JSONEncoder().encode(request))
        let meaning: [String: Any] = ["character": "六", "english": "six", "explanation": "Numeral in six o'clock.", "source": "AI contextual draft"]
        let record: [String: Any] = ["request": requestJSON, "origin": "https://example.test", "meaning": meaning]
        let path = directory.appendingPathComponent(try request.cacheKey() + ".json")
        try JSONSerialization.data(withJSONObject: record).write(to: path)
        for _ in 0..<2 {
            let model = CharacterLookupModel(directory: directory)
            model.load(request)
            XCTAssertEqual(model.meaning?.english, "six")
            XCTAssertFalse(model.busy)
        }
        var other = request; other.occurrenceID += "different"
        try JSONSerialization.data(withJSONObject: record).write(to: directory.appendingPathComponent(try other.cacheKey() + ".json"))
        let rejected = CharacterLookupModel(directory: directory)
        rejected.load(other)
        XCTAssertNil(rejected.meaning)
        XCTAssertTrue(rejected.message?.contains("another occurrence") == true)
    }
}
