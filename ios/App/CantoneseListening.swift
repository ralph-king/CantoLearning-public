import AVFoundation
import CryptoKit
import SwiftUI
import CantoCore

struct ListeningVoice: Equatable, Sendable {
    let id: String
    let name: String
    let language: String
    var quality: String = "Default"
    var qualityRank: Int = 0
    var discovery: String = "voice list"
    var isHongKongCantonese: Bool { CantoneseVoiceLocale.accepts(language) }
}

@MainActor protocol SpeechRendering {
    func availableVoices() async -> [ListeningVoice]
    func render(_ text: String, voiceID: String, to url: URL) async throws
    func cancel()
}

enum ListeningError: LocalizedError {
    case noVoice, selectedVoiceUnavailable, busy, empty, tooLarge, timedOut
    var errorDescription: String? {
        switch self {
        case .noVoice: return "iPadOS did not expose a compatible Hong Kong Cantonese voice to this app. If Sinji is already downloaded and its Settings preview works, use Check installed voices below; you do not need to download it again."
        case .selectedVoiceUnavailable: return "Your selected Cantonese voice is not currently available for new audio. Open Check installed voices to refresh the list or choose another voice. Previously saved audio can still play."
        case .busy: return "Another audio file is being prepared."
        case .empty: return "The Cantonese voice produced no playable audio. Try downloading a Cantonese voice in iPad Accessibility speech settings."
        case .tooLarge: return "This audio request exceeds the local size limit. Try an individual sentence."
        case .timedOut: return "The Cantonese voice did not finish. No incomplete audio was saved."
        }
    }
}

/// The callback may run on an audio queue; file writes and completion are serialized.
private final class SpeechBufferWriter: @unchecked Sendable {
    private let lock = NSLock()
    private let url: URL
    private var file: AVAudioFile?
    private var bytes = 0
    private var completion: ((Result<Void, Error>) -> Void)?
    init(url: URL, completion: @escaping (Result<Void, Error>) -> Void) {
        self.url = url; self.completion = completion
    }
    func accept(_ buffer: AVAudioBuffer) {
        lock.lock()
        guard completion != nil else { lock.unlock(); return }
        var result: Result<Void, Error>?
        do {
            guard let pcm = buffer as? AVAudioPCMBuffer else { throw ListeningError.empty }
            if pcm.frameLength == 0 {
                result = bytes > 0 ? .success(()) : .failure(ListeningError.empty)
            } else {
                bytes += Int(pcm.frameLength) * Int(pcm.format.streamDescription.pointee.mBytesPerFrame)
                    * (pcm.format.isInterleaved ? 1 : Int(pcm.format.channelCount))
                guard bytes <= 50_000_000 else { throw ListeningError.tooLarge }
                if file == nil {
                    file = try AVAudioFile(forWriting: url, settings: pcm.format.settings,
                                           commonFormat: pcm.format.commonFormat, interleaved: pcm.format.isInterleaved)
                }
                try file?.write(from: pcm)
            }
        } catch { result = .failure(error) }
        let callback = result == nil ? nil : completion
        if result != nil { completion = nil; file = nil }
        lock.unlock()
        if let result { callback?(result) }
    }
    func finish(_ error: Error) {
        lock.lock()
        let callback = completion; completion = nil; file = nil
        lock.unlock()
        callback?(.failure(error))
    }
}

@MainActor final class AppleCantoneseRenderer: SpeechRendering {
    // Speech services can be slow on a cold device/simulator. Reading the library
    // must not start them; create it only for an explicit Listen or voice-check action.
    private var synthesizer: AVSpeechSynthesizer?
    private var writer: SpeechBufferWriter?
    func availableVoices() async -> [ListeningVoice] {
        // Initialize speech only after a user asks to listen/check voices, but
        // before querying the catalog. Never initialize it during library launch.
        if synthesizer == nil { synthesizer = AVSpeechSynthesizer() }
        // Cold voice discovery took 74 seconds on CI. Keep that wait off the UI
        // thread; only immutable voice descriptions cross back to the main actor.
        return await Task.detached(priority: .userInitiated) {
            var voices = AVSpeechSynthesisVoice.speechVoices()
                .filter { !$0.voiceTraits.contains(.isPersonalVoice) }
                .sorted { $0.quality.rawValue == $1.quality.rawValue ? $0.identifier < $1.identifier : $0.quality.rawValue > $1.quality.rawValue }
                .map { Self.describe($0) }
            // Keep the unfiltered catalog for diagnostics. If enumeration missed
            // Cantonese, try Apple's locale resolver, validating its actual answer.
            if !voices.contains(where: \.isHongKongCantonese) {
                for code in CantoneseVoiceLocale.lookupCodes {
                    if let voice = AVSpeechSynthesisVoice(language: code),
                       !voice.voiceTraits.contains(.isPersonalVoice),
                       CantoneseVoiceLocale.accepts(voice.language),
                       !voices.contains(where: { $0.id == voice.identifier }) {
                        var description = Self.describe(voice)
                        description.discovery = "language lookup: " + code
                        voices.append(description)
                    }
                }
            }
            return voices.sorted { $0.qualityRank == $1.qualityRank ? $0.id < $1.id : $0.qualityRank > $1.qualityRank }
        }.value
    }
    private nonisolated static func describe(_ voice: AVSpeechSynthesisVoice) -> ListeningVoice {
        let quality: String
        switch voice.quality {
        case .default: quality = "Default"
        case .enhanced: quality = "Enhanced"
        case .premium: quality = "Premium"
        @unknown default: quality = "Other"
        }
        return ListeningVoice(id: voice.identifier, name: voice.name, language: voice.language,
                              quality: quality, qualityRank: voice.quality.rawValue)
    }
    func render(_ text: String, voiceID: String, to url: URL) async throws {
        guard writer == nil else { throw ListeningError.busy }
        guard let voice = AVSpeechSynthesisVoice(identifier: voiceID), CantoneseVoiceLocale.accepts(voice.language),
              !voice.voiceTraits.contains(.isPersonalVoice) else { throw ListeningError.noVoice }
        guard !text.isEmpty, text.count <= 10_000 else { throw ListeningError.tooLarge }
        try Task.checkCancellation()
        let synthesizer = self.synthesizer ?? AVSpeechSynthesizer()
        self.synthesizer = synthesizer
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.usesApplicationAudioSession = false
        let timeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(90)); self?.writer?.finish(ListeningError.timedOut); self?.synthesizer?.stopSpeaking(at: .immediate) }
            catch { }
        }
        defer { timeout.cancel(); synthesizer.stopSpeaking(at: .immediate); writer = nil }
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                let next = SpeechBufferWriter(url: url) { continuation.resume(with: $0) }
                writer = next
                synthesizer.write(utterance) { next.accept($0) }
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.cancel() }
        }
    }
    func cancel() {
        writer?.finish(CancellationError())
        synthesizer?.stopSpeaking(at: .immediate)
    }
}

/// One controller prevents overlapping players. Files live in Application Support, not purgeable Caches.
@MainActor final class CantoneseListening: ObservableObject {
    @Published private(set) var preparing = false
    @Published private(set) var activeText: String?
    @Published private(set) var message: String?
    @Published private(set) var voiceName: String?
    @Published private(set) var ready = false
    @Published private(set) var checkingVoices = false
    @Published private(set) var voiceReport: String?
    @Published private(set) var installedVoices: [ListeningVoice] = []
    @Published private(set) var selectedVoiceID: String?
    @Published private(set) var speakerVoices: [String: String] = [:]
    @Published private(set) var activeIdentifier: String?
    private var playlist: [URL] = []
    private var playlistIndex = 0
    private var rate: Double = 1
    private let renderer: any SpeechRendering
    private let directory: URL
    let player: LocalAudioPlayer
    private var task: Task<Void, Never>?
    private let defaults: UserDefaults

    init(renderer: (any SpeechRendering)? = nil, directory: URL? = nil, defaults: UserDefaults = .standard) {
        self.renderer = renderer ?? AppleCantoneseRenderer()
        self.directory = directory ?? URL.applicationSupportDirectory.appendingPathComponent("CantoLearning/Audio", isDirectory: true)
        self.defaults = defaults
        selectedVoiceID = defaults.string(forKey: "canto.listening.selectedVoice")
        speakerVoices = defaults.dictionary(forKey: "canto.listening.speakers") as? [String: String] ?? [:]
        player = LocalAudioPlayer()
        player.onFinish = { [weak self] success in self?.advance(success: success) }
    }
    nonisolated static func key(text: String, voiceID: String) -> String {
        // Fixed synthesis rate; playback speed is deliberately excluded.
        let value = "apple-zh-HK-native-wav-v1\u{0}" + voiceID + "\u{0}" + text.precomposedStringWithCanonicalMapping
        return SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
    func file(for text: String, speaker: String? = nil) async throws -> URL {
        guard !text.isEmpty, text.count <= 10_000 else { throw ListeningError.tooLarge }
        // Try the last exact voice's saved audio even if that voice was later removed.
        let requestedVoice = speaker.flatMap { speakerVoices[$0] } ?? selectedVoiceID
        if let previous = requestedVoice ?? defaults.string(forKey: "canto.listening.voice") {
            let url = directory.appendingPathComponent(Self.key(text: text, voiceID: previous) + ".wav")
            if FileManager.default.fileExists(atPath: url.path) { try validate(url); return url }
        }
        let voices = await renderer.availableVoices()
        try Task.checkCancellation()
        voiceReport = Self.report(voices)
        installedVoices = voices.filter(\.isHongKongCantonese)
        let voice: ListeningVoice
        if let requestedVoice {
            guard let selected = installedVoices.first(where: { $0.id == requestedVoice }) else { throw ListeningError.selectedVoiceUnavailable }
            voice = selected
        } else {
            guard let automatic = installedVoices.first else { throw ListeningError.noVoice }
            voice = automatic
        }
        voiceName = voice.name
        let url = directory.appendingPathComponent(Self.key(text: text, voiceID: voice.id) + ".wav")
        if FileManager.default.fileExists(atPath: url.path) { try validate(url); return url }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let temporary = directory.appendingPathComponent(UUID().uuidString + ".pending.wav")
        defer { try? FileManager.default.removeItem(at: temporary) }
        try await renderer.render(text, voiceID: voice.id, to: temporary)
        try Task.checkCancellation()
        try validate(temporary)
        try FileManager.default.moveItem(at: temporary, to: url)
        defaults.set(voice.id, forKey: "canto.listening.voice")
        return url
    }
    private func validate(_ url: URL) throws {
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size > 44, size <= 50_000_000 else { throw ListeningError.empty }
        let audio = try AVAudioPlayer(contentsOf: url)
        guard audio.duration > 0 else { throw ListeningError.empty }
    }
    func play(_ text: String, rate: Double, speaker: String? = nil, identifier: String? = nil) {
        playSegments([(text, speaker)], rate: rate, identifier: identifier)
    }
    func playSegments(_ segments: [(String, String?)], rate: Double, identifier: String? = nil) {
        guard !preparing, !checkingVoices else { return }
        guard !segments.isEmpty, segments.count <= 20 else { return }
        player.pause(); playlist = []; self.rate = rate
        message = nil; preparing = true; ready = false
        activeText = segments.map { $0.0 }.joined(separator: "\n"); activeIdentifier = identifier
        task = Task {
            defer { preparing = false; task = nil }
            do {
                var files: [URL] = []
                for (text, speaker) in segments {
                    files.append(try await file(for: text, speaker: speaker))
                    try Task.checkCancellation()
                }
                try Task.checkCancellation()
                playlist = files; playlistIndex = 0
                try playCurrent()
                ready = true
                message = "Playing saved Cantonese audio. Replay and speed changes use no API calls."
            } catch is CancellationError { message = "Audio preparation cancelled." }
            catch { message = error.localizedDescription }
        }
    }
    private func playCurrent() throws {
        guard playlist.indices.contains(playlistIndex) else { return }
        try player.load(fileURL: playlist[playlistIndex], rate: rate)
        try player.play()
    }
    private func advance(success: Bool) {
        guard ready, !playlist.isEmpty else { return }
        guard success else { message = "Playback stopped. Replay to try again."; return }
        if playlistIndex + 1 < playlist.count {
            playlistIndex += 1
            do { try playCurrent() } catch { message = error.localizedDescription }
        } else { player.pause(); message = "Finished. Replay uses the same saved audio." }
    }
    func pause() { player.pause() }
    func resume() { do { try player.play() } catch { message = error.localizedDescription } }
    func replay() { do { playlistIndex = 0; try playCurrent() } catch { message = error.localizedDescription } }
    func setRate(_ rate: Double) {
        self.rate = rate
        guard player.loadedFileURL != nil else { return }
        do { try player.setRate(rate) } catch { message = error.localizedDescription }
    }
    func cancel() { task?.cancel(); renderer.cancel(); player.pause(); playlist = []; ready = false }

    func selectSpeakerVoice(_ id: String?, speaker: String) {
        guard ["A", "B"].contains(speaker), !preparing, !checkingVoices,
              id == nil || installedVoices.contains(where: { $0.id == id }) else { return }
        speakerVoices[speaker] = id
        defaults.set(speakerVoices, forKey: "canto.listening.speakers")
        cancel(); activeText = nil; activeIdentifier = nil
    }

    func checkVoices() async {
        guard !preparing, !checkingVoices else { return }
        checkingVoices = true
        defer { checkingVoices = false }
        let voices = await renderer.availableVoices()
        installedVoices = voices.filter(\.isHongKongCantonese)
        voiceReport = Self.report(voices)
    }
    func selectVoice(_ id: String?) {
        guard !preparing, !checkingVoices, id == nil || installedVoices.contains(where: { $0.id == id }) else { return }
        selectedVoiceID = id
        if let id { defaults.set(id, forKey: "canto.listening.selectedVoice") }
        else { defaults.removeObject(forKey: "canto.listening.selectedVoice") }
        cancel(); activeText = nil; activeIdentifier = nil; voiceName = nil; message = nil
    }
    nonisolated static func report(_ voices: [ListeningVoice]) -> String {
        let compatible = voices.filter(\.isHongKongCantonese)
        let lines = voices.sorted { $0.language == $1.language ? $0.id < $1.id : $0.language < $1.language }.map {
            "\($0.isHongKongCantonese ? "Cantonese" : "Not selected"): \($0.name) | \($0.quality) | \($0.language) | \($0.id) | \($0.discovery)"
        }
        return "Voices exposed to this app: \(voices.count)\nCompatible Hong Kong Cantonese voices: \(compatible.count)\n" + lines.joined(separator: "\n")
    }
}

struct ListeningControls: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var listening: CantoneseListening
    let text: String
    let identifier: String
    var title = "Listen in Cantonese"
    var speaker: String? = nil
    var segments: [(String, String?)]? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(title, systemImage: "speaker.wave.2") {
                listening.playSegments(segments ?? [(text, speaker)], rate: model.settings.playbackRate, identifier: identifier)
            }
                .disabled(listening.preparing || listening.checkingVoices).accessibilityIdentifier("listen." + identifier)
            if listening.activeIdentifier == identifier {
                if listening.preparing {
                    HStack { ProgressView("Preparing local audio"); Button("Cancel") { listening.cancel() } }
                } else if listening.ready {
                    ViewThatFits {
                        HStack { transport }
                        VStack(alignment: .leading) { transport }
                    }
                }
                if let message = listening.message {
                    Text(message).font(.caption)
                    if !listening.ready, !listening.preparing {
                        NavigationLink("Check installed voices") { VoiceDiagnosticsView() }
                    }
                }
            }
        }.buttonStyle(.bordered).font(.callout)
    }
    @ViewBuilder private var transport: some View {
        Button("Pause", systemImage: "pause") { listening.pause() }
        Button("Resume", systemImage: "play") { listening.resume() }
        Button("Replay", systemImage: "arrow.counterclockwise") { listening.replay() }
        Picker("Speed", selection: Binding(get: { model.settings.playbackRate }, set: { rate in
            model.updateSettings { $0.playbackRate = rate }; listening.setRate(rate)
        })) {
            ForEach([0.5, 0.75, 1.0, 1.25, 1.5], id: \.self) { Text("\($0.formatted())×").tag($0) }
        }.pickerStyle(.menu)
    }
}
