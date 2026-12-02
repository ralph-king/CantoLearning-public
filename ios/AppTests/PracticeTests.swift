import AVFoundation
import CryptoKit
import XCTest
@testable import CantoLearning

final class PracticeTests: XCTestCase {
    @MainActor func testSpeechDenialAndUnavailableRecognizerRetainFileWithoutStartingRecognition() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
        try Data([1, 2, 3]).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        var factories = 0
        let denied = LocalTranscriptCheck(authorize: { false }, makeRecognizer: { factories += 1; return nil })
        denied.check(file: file, target: "食飯")
        for _ in 0..<20 { if !denied.busy { break }; try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(factories, 0)
        XCTAssertTrue(denied.message?.contains("permission is off") == true)
        let unavailable = LocalTranscriptCheck(authorize: { true }, makeRecognizer: { factories += 1; return nil })
        unavailable.check(file: file, target: "食飯")
        for _ in 0..<20 { if !unavailable.busy { break }; try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(factories, 1)
        XCTAssertTrue(unavailable.message?.contains("Nothing was uploaded") == true)
        XCTAssertNil(unavailable.transcript)
        XCTAssertEqual(try Data(contentsOf: file), Data([1, 2, 3]))
    }
    @MainActor func testSpeechCancellationInvalidatesLatePermissionAndRejectsRemoteFiles() async throws {
        var factories = 0
        let check = LocalTranscriptCheck(authorize: {
            try? await Task.sleep(for: .milliseconds(80)); return true
        }, makeRecognizer: { factories += 1; return nil })
        check.check(file: URL(fileURLWithPath: "/unused-local-test.m4a"), target: "食飯")
        check.cancel()
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertFalse(check.busy); XCTAssertNil(check.transcript); XCTAssertNil(check.message)
        XCTAssertEqual(factories, 0)
        check.check(file: URL(string: "https://example.invalid/recording.m4a")!, target: "食飯")
        XCTAssertFalse(check.busy)
        XCTAssertTrue(check.message?.contains("Only a local") == true)
        XCTAssertEqual(factories, 0)
    }
    @MainActor func testDeniedPermissionNeverCreatesARecordingAndCanRetry() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let recording = PracticeRecording(identifier: "test", text: "食飯", directory: directory, permission: { false })
        for _ in 0..<2 {
            recording.start()
            for _ in 0..<20 { if !recording.requesting { break }; try await Task.sleep(for: .milliseconds(10)) }
            XCTAssertFalse(recording.recording)
            XCTAssertNil(recording.file)
            XCTAssertTrue(recording.message?.contains("Microphone access is off") == true)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }
    @MainActor func testClosingDuringPermissionRequestCannotStartLateCapture() async throws {
        let recording = PracticeRecording(identifier: "test", text: "食飯", permission: {
            try? await Task.sleep(for: .milliseconds(80)); return true
        })
        recording.start(); recording.close()
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertFalse(recording.requesting)
        XCTAssertFalse(recording.recording)
        XCTAssertNil(recording.file)
    }
    @MainActor func testKeptAttemptReopensByExactTargetAndDeletesOnlyItsOwnFile() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let key = SHA256.hash(data: Data("unit\u{0}食飯".utf8)).map { String(format: "%02x", $0) }.joined()
        let saved = directory.appendingPathComponent(key + ".m4a")
        // Synthetic bytes test retention/deletion only, never claimed to be playable speech.
        try Data([1, 2, 3]).write(to: saved)
        let unrelated = directory.appendingPathComponent("unrelated.m4a")
        try Data([4]).write(to: unrelated)
        let recording = PracticeRecording(identifier: "unit", text: "食飯", directory: directory)
        XCTAssertEqual(recording.file, saved); XCTAssertTrue(recording.kept)
        recording.close()
        XCTAssertTrue(FileManager.default.fileExists(atPath: saved.path))
        let changed = PracticeRecording(identifier: "unit", text: "飲茶", directory: directory)
        XCTAssertNil(changed.file)
        recording.delete()
        XCTAssertNil(recording.file); XCTAssertFalse(recording.kept)
        XCTAssertFalse(FileManager.default.fileExists(atPath: saved.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: unrelated.path))
    }
}
