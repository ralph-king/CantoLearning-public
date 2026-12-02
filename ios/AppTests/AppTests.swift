import AVFoundation
import CantoCore
import XCTest
@testable import CantoLearning

final class AppTests: XCTestCase {
    @MainActor func testAddRenameBackupAndRestorePersistAcrossReopen() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = AppModel(store: FileStateStore(directory: directory))
        model.loadIfNeeded()
        var lesson = try XCTUnwrap(model.state?.lessons.first)
        lesson.id = "test-generated-unique-id"
        try model.add(lesson)
        try model.rename(lesson, to: "My saved lesson")
        model.visit(lesson, stage: 3)
        let preview = try LibraryBackup.inspect(model.backupData())
        model.updateSettings { $0.showJyutping = false }
        try model.restore(preview)
        let reopened = AppModel(store: FileStateStore(directory: directory))
        reopened.loadIfNeeded()
        XCTAssertEqual(reopened.state?.title(for: lesson), "My saved lesson")
        XCTAssertEqual(reopened.state?.stageByLesson[lesson.id], 3)
        XCTAssertTrue(reopened.settings.showJyutping)
        XCTAssertEqual(reopened.state?.lessons.count, 3)
    }
    @MainActor func testRestoreOriginalNameSurvivesReopen() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = AppModel(store: FileStateStore(directory: directory))
        model.loadIfNeeded()
        let lesson = try XCTUnwrap(model.state?.lessons.first)
        let preview = try LibraryBackup.inspect(model.backupData())
        try model.rename(lesson, to: "Dinner with Friend")
        try model.restore(preview)
        let reopened = AppModel(store: FileStateStore(directory: directory))
        reopened.loadIfNeeded()
        XCTAssertEqual(reopened.state?.title(for: lesson), lesson.title)
    }
    @MainActor func testFailedRestoreAndAddDoNotReplaceMemoryOrDisk() throws {
        let store = RetryStore()
        let model = AppModel(store: store)
        model.loadIfNeeded()
        let original = try XCTUnwrap(model.state)
        let preview = try LibraryBackup.inspect(model.backupData())
        store.shouldFail = true
        XCTAssertThrowsError(try model.restore(preview))
        var lesson = original.lessons[0]; lesson.id = "new-id"
        XCTAssertThrowsError(try model.add(lesson))
        XCTAssertEqual(model.state, original)
        XCTAssertEqual(store.state, original)
    }
    @MainActor func testFailedLoadNeverOverwritesStore() {
        let store = FailingStore()
        let model = AppModel(store: store)
        model.loadIfNeeded()
        XCTAssertNil(model.state)
        XCTAssertNotNil(model.loadError)
        XCTAssertEqual(store.saveCount, 0)
    }
    @MainActor func testSettingsAndStageResumeAcrossModels() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = AppModel(store: FileStateStore(directory: directory))
        model.loadIfNeeded()
        let lesson = try XCTUnwrap(model.state?.lessons.first)
        model.visit(lesson, stage: 4)
        model.updateSettings { $0.showJyutping = false; $0.playbackRate = 0.75 }
        let reopened = AppModel(store: FileStateStore(directory: directory))
        reopened.loadIfNeeded()
        XCTAssertEqual(reopened.state, model.state)
        XCTAssertEqual(reopened.state?.stageByLesson[lesson.id], 4)
        XCTAssertNil(reopened.saveError)
    }
    @MainActor func testSaveFailureCanRetryWithoutDiscardingMemory() throws {
        let store = RetryStore()
        let model = AppModel(store: store)
        model.loadIfNeeded()
        store.shouldFail = true
        model.updateSettings { $0.showPinyin = false }
        XCTAssertNotNil(model.saveError)
        XCTAssertFalse(model.settings.showPinyin)
        store.shouldFail = false
        model.retrySave()
        XCTAssertNil(model.saveError)
        XCTAssertEqual(store.state, model.state)
    }
    @MainActor func testLocalPlayerRejectsRemoteMissingAndInvalidRates() {
        let player = LocalAudioPlayer()
        XCTAssertThrowsError(try player.play())
        XCTAssertThrowsError(try player.replay())
        XCTAssertThrowsError(try player.load(fileURL: URL(string: "https://example.invalid/audio.wav")!, rate: 1))
        XCTAssertThrowsError(try player.setRate(0.1))
        XCTAssertThrowsError(try player.setRate(.nan))
    }
    @MainActor func testNeutralToneLoadsAndRateChangesReuseSameFile() throws {
        // Test-only generated 440 Hz PCM tone. Never a Cantonese reference or app asset.
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: url) }
        let samples = 8000, rate = 8000
        var data = Data()
        func word(_ value: UInt16) { var v = value.littleEndian; withUnsafeBytes(of: &v) { data.append(contentsOf: $0) } }
        func dword(_ value: UInt32) { var v = value.littleEndian; withUnsafeBytes(of: &v) { data.append(contentsOf: $0) } }
        data.append(contentsOf: "RIFF".utf8); dword(UInt32(36 + samples * 2)); data.append(contentsOf: "WAVEfmt ".utf8)
        dword(16); word(1); word(1); dword(UInt32(rate)); dword(UInt32(rate * 2)); word(2); word(16)
        data.append(contentsOf: "data".utf8); dword(UInt32(samples * 2))
        for i in 0..<samples { word(UInt16(bitPattern: Int16(sin(Double(i) * 2 * .pi * 440 / Double(rate)) * 1000))) }
        try data.write(to: url)
        let player = LocalAudioPlayer()
        try player.load(fileURL: url, rate: 1)
        for rate in [0.5, 0.75, 1, 1.25, 1.5] {
            try player.setRate(rate)
            XCTAssertEqual(player.playbackRate, rate, accuracy: 0.001)
            XCTAssertEqual(player.loadedFileURL, url)
        }
        XCTAssertEqual(try Data(contentsOf: url), data)
        // Playback/pitch/route behavior needs physical iPad listening; this test does not certify it.
    }
}

private final class FailingStore: StateStoring {
    var saveCount = 0
    func load() throws -> SavedState? { throw CocoaError(.fileReadCorruptFile) }
    func save(_ state: SavedState) throws { saveCount += 1 }
}
private final class RetryStore: StateStoring {
    var state: SavedState?
    var shouldFail = false
    func load() throws -> SavedState? { state }
    func save(_ state: SavedState) throws {
        if shouldFail { throw CocoaError(.fileWriteOutOfSpace) }
        self.state = state
    }
}
