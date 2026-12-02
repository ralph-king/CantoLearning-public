import AVFoundation
import XCTest
@testable import CantoLearning

final class ListeningTests: XCTestCase {
    @MainActor func testDialogueUsesSpeakerVoicesInOrderAndReplaysWithoutNewRendering() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = "DialogueTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let renderer = TestSpeechRenderer()
        renderer.voices = [ListeningVoice(id: "hk-a", name: "A", language: "zh-HK"), ListeningVoice(id: "hk-b", name: "B", language: "yue-HK")]
        let listening = CantoneseListening(renderer: renderer, directory: directory, defaults: defaults)
        await listening.checkVoices()
        listening.selectSpeakerVoice("hk-a", speaker: "A")
        listening.selectSpeakerVoice("hk-b", speaker: "B")
        listening.playSegments([("你好", "A"), ("你好", "B"), ("食飯", "A")], rate: 0.75, identifier: "dialogue")
        for _ in 0..<100 {
            if listening.message?.hasPrefix("Finished") == true { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertTrue(listening.message?.hasPrefix("Finished") == true, listening.message ?? "No playback result")
        XCTAssertEqual(renderer.renderedVoices, ["hk-a", "hk-b", "hk-a"])
        XCTAssertEqual(listening.player.loadedFileURL?.lastPathComponent, CantoneseListening.key(text: "食飯", voiceID: "hk-a") + ".wav")
        listening.replay()
        XCTAssertEqual(listening.player.loadedFileURL?.lastPathComponent, CantoneseListening.key(text: "你好", voiceID: "hk-a") + ".wav")
        XCTAssertEqual(renderer.calls, 3)
        listening.cancel()
        let reopened = CantoneseListening(renderer: renderer, directory: directory, defaults: defaults)
        XCTAssertEqual(reopened.speakerVoices, ["A": "hk-a", "B": "hk-b"])
        renderer.voices = []
        _ = try await reopened.file(for: "你好", speaker: "B")
        XCTAssertEqual(renderer.calls, 3)
        do { _ = try await reopened.file(for: "飲茶", speaker: "B"); XCTFail("No silent fallback") }
        catch ListeningError.selectedVoiceUnavailable { }
    }
    @MainActor func testCantoneseAliasIsPlayableAndDiagnosticsDoNotRenderOrSelectMandarin() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = "ListeningTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let renderer = TestSpeechRenderer()
        renderer.voices = [ListeningVoice(id: "mandarin", name: "Mandarin", language: "zh-CN"),
                           ListeningVoice(id: "hk-alias", name: "Cantonese", language: "yue-Hant-HK", quality: "Enhanced")]
        let listening = CantoneseListening(renderer: renderer, directory: directory, defaults: defaults)
        await listening.checkVoices()
        XCTAssertEqual(renderer.calls, 0)
        XCTAssertEqual(listening.installedVoices.map(\.id), ["hk-alias"])
        XCTAssertTrue(listening.voiceReport?.contains("Compatible Hong Kong Cantonese voices: 1") == true)
        XCTAssertTrue(listening.voiceReport?.contains("yue-Hant-HK") == true)
        listening.selectVoice("mandarin")
        XCTAssertNil(listening.selectedVoiceID)
        let file = try await listening.file(for: "食飯")
        XCTAssertEqual(file.lastPathComponent, CantoneseListening.key(text: "食飯", voiceID: "hk-alias") + ".wav")
        XCTAssertEqual(renderer.calls, 1)
    }

    @MainActor func testSelectedVoicePersistsUsesSeparateCacheAndNeverSilentlyFallsBack() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = "ListeningTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let renderer = TestSpeechRenderer()
        renderer.voices = [ListeningVoice(id: "hk-a", name: "A", language: "zh-HK"),
                           ListeningVoice(id: "hk-b", name: "B", language: "yue-HK")]
        let listening = CantoneseListening(renderer: renderer, directory: directory, defaults: defaults)
        await listening.checkVoices()
        listening.selectVoice("hk-a")
        let a = try await listening.file(for: "食飯")
        listening.selectVoice("hk-b")
        let b = try await listening.file(for: "食飯")
        XCTAssertNotEqual(a, b)
        listening.selectVoice("hk-a")
        let repeated = try await listening.file(for: "食飯")
        XCTAssertEqual(repeated, a)
        XCTAssertEqual(renderer.calls, 2)
        renderer.voices = []
        let reopened = CantoneseListening(renderer: renderer, directory: directory, defaults: defaults)
        XCTAssertEqual(reopened.selectedVoiceID, "hk-a")
        let offline = try await reopened.file(for: "食飯")
        XCTAssertEqual(offline, a)
        renderer.voices = [ListeningVoice(id: "hk-b", name: "B", language: "zh-HK")]
        do { _ = try await reopened.file(for: "飲茶"); XCTFail("Must not replace the selected voice") }
        catch ListeningError.selectedVoiceUnavailable { }
        catch { XCTFail("Unexpected error: \(error)") }
        XCTAssertEqual(renderer.calls, 2)
        reopened.selectVoice(nil)
        XCTAssertNil(defaults.string(forKey: "canto.listening.selectedVoice"))
    }

    func testInterruptionAndHeadphoneRemovalPauseButSessionActivationDoesNot() {
        let route = AVAudioSession.routeChangeNotification
        let key = AVAudioSessionRouteChangeReasonKey
        XCTAssertFalse(LocalAudioPlayer.shouldPause(for: Notification(name: route, userInfo: [key: AVAudioSession.RouteChangeReason.categoryChange.rawValue])))
        XCTAssertTrue(LocalAudioPlayer.shouldPause(for: Notification(name: route, userInfo: [key: AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue])))
        XCTAssertTrue(LocalAudioPlayer.shouldPause(for: Notification(name: AVAudioSession.interruptionNotification, userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])))
        XCTAssertFalse(LocalAudioPlayer.shouldPause(for: Notification(name: AVAudioSession.interruptionNotification, userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.ended.rawValue])))
    }
    @MainActor func testCachedAudioSurvivesReopenAndRateChangesWithoutRenderingAgain() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = "ListeningTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let renderer = TestSpeechRenderer()
        let listening = CantoneseListening(renderer: renderer, directory: directory, defaults: defaults)
        let first = try await listening.file(for: "食飯")
        let bytes = try Data(contentsOf: first)
        for rate in [0.5, 0.75, 1.0, 1.25, 1.5] {
            try listening.player.load(fileURL: first, rate: rate)
            listening.setRate(rate)
            XCTAssertEqual(listening.player.playbackRate, rate, accuracy: 0.001)
            let again = try await listening.file(for: "食飯")
            XCTAssertEqual(first, again)
        }
        renderer.voices = [] // Saved sound remains usable without its installed voice.
        let reopened = CantoneseListening(renderer: renderer, directory: directory, defaults: defaults)
        let restored = try await reopened.file(for: "食飯")
        XCTAssertEqual(restored, first)
        XCTAssertEqual(try Data(contentsOf: restored), bytes)
        XCTAssertEqual(renderer.calls, 1)
    }
    @MainActor func testMandarinVoiceIsNeverUsedAsFallback() async throws {
        let renderer = TestSpeechRenderer()
        renderer.voices = [ListeningVoice(id: "mandarin", name: "Test Mandarin", language: "zh-CN")]
        let listening = CantoneseListening(renderer: renderer, directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        do { _ = try await listening.file(for: UUID().uuidString); XCTFail("Should reject non-Cantonese voice") }
        catch { XCTAssertTrue(error is ListeningError) }
        XCTAssertEqual(renderer.calls, 0)
    }
    @MainActor func testFailedRenderDoesNotLeavePlayableCacheOrTemporaryFile() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let renderer = TestSpeechRenderer(); renderer.fail = true
        let listening = CantoneseListening(renderer: renderer, directory: directory)
        do { _ = try await listening.file(for: "失敗"); XCTFail("Must fail") } catch { }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), [])
        renderer.fail = false
        _ = try await listening.file(for: "失敗")
        XCTAssertEqual(renderer.calls, 2)
    }
    func testSpeechKeyUsesTextAndVoiceButNotUnitOrPlaybackSpeed() {
        XCTAssertEqual(CantoneseListening.key(text: "食飯", voiceID: "hk"), CantoneseListening.key(text: "食飯", voiceID: "hk"))
        XCTAssertNotEqual(CantoneseListening.key(text: "食飯", voiceID: "hk"), CantoneseListening.key(text: "食飯", voiceID: "other-hk"))
        XCTAssertNotEqual(CantoneseListening.key(text: "食飯", voiceID: "hk"), CantoneseListening.key(text: "飲茶", voiceID: "hk"))
    }
    @MainActor func testInstalledHongKongVoiceCanRenderRealAudioWhenAvailable() async throws {
        let renderer = AppleCantoneseRenderer()
        let voices = await renderer.availableVoices()
        print(CantoneseListening.report(voices))
        guard let voice = voices.first(where: \.isHongKongCantonese) else { throw XCTSkip("Simulator exposes no compatible Hong Kong Cantonese voice; physical listening acceptance remains required.") }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: url) }
        try await renderer.render("食飯。我哋一齊食飯。", voiceID: voice.id, to: url)
        let audio = try AVAudioPlayer(contentsOf: url)
        XCTAssertGreaterThan(audio.duration, 0.2)
        let evidence = XCTAttachment(contentsOfFile: url)
        evidence.name = "Apple zh-HK rendered speech - requires human review"; evidence.lifetime = .keepAlways; add(evidence)
        print("Real zh-HK render: \(voice.id), \(audio.duration) seconds. No pronunciation-quality claim.")
    }
}

@MainActor private final class TestSpeechRenderer: SpeechRendering {
    var voices = [ListeningVoice(id: "test-hk", name: "Test only", language: "zh-HK")]
    var calls = 0
    var renderedVoices: [String] = []
    var fail = false
    func availableVoices() async -> [ListeningVoice] { voices }
    func cancel() {}
    func render(_ text: String, voiceID: String, to url: URL) async throws {
        calls += 1
        renderedVoices.append(voiceID)
        if fail { try Data("partial".utf8).write(to: url); throw ListeningError.empty }
        // Neutral test tone, never a claimed Cantonese voice or app asset.
        let format = AVAudioFormat(standardFormatWithSampleRate: 22050, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 2205)!
        buffer.frameLength = 2205
        for i in 0..<2205 { buffer.floatChannelData![0][i] = Float(sin(Double(i) * 2 * .pi * 440 / 22050) * 0.01) }
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
    }
}
