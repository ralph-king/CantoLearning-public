import XCTest
@testable import CantoCore

final class GeneratedLessonTests: XCTestCase {
    func testActualGeneratedLessonDecodesAndRoundTripsThroughBackup() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests/fixtures/generated-paragraph.json"))
        let lesson = try JSONDecoder().decode(Lesson.self, from: data)
        try LessonValidator.validate(lesson)
        XCTAssertEqual(lesson.mode, .paragraph)
        XCTAssertEqual(lesson.stages.count, 5)
        XCTAssertEqual(lesson.units(in: lesson.stages[4]).count, 1)
        XCTAssertTrue(lesson.units.contains { $0.hokkien.status == .draft && $0.hokkien.romanization?.hasSuffix(".") == true })
        XCTAssertTrue(lesson.units.filter { $0.hokkien.status == .draft }.allSatisfy { $0.hokkien.dialect == "General Southern Min" })
        let exported = try LibraryBackup.export(SavedState(lessons: [lesson]))
        let preview = try LibraryBackup.inspect(exported)
        let existing = SavedState(lessons: try BundledLessonProvider().loadLibrary().lessons)
        let merged = try LibraryBackup.merge(preview, into: existing)
        XCTAssertEqual(Array(merged.lessons.prefix(2)), existing.lessons)
        XCTAssertEqual(merged.lessons.last, lesson)
        XCTAssertEqual(try LibraryBackup.merge(preview, into: merged), merged)
        // Optional CI deliverable: use the real native encoder, not a hand-built envelope.
        if let path = ProcessInfo.processInfo.environment["CANTO_EXAMPLE_BACKUP_PATH"] {
            try exported.write(to: URL(fileURLWithPath: path), options: .atomic)
        }
    }
}
