import AVFoundation
import CantoCore
import CryptoKit
import Speech
import SwiftUI
import UIKit

/// Local-only speech recognition. Never constructs a request when on-device support is absent.
@MainActor final class LocalTranscriptCheck: ObservableObject {
    @Published private(set) var busy = false
    @Published private(set) var transcript: String?
    @Published private(set) var message: String?
    private var recognition: SFSpeechRecognitionTask?
    private var timeout: Task<Void, Never>?
    private var requestID = UUID()
    private var recognizer: SFSpeechRecognizer?
    private let authorize: () async -> Bool
    private let makeRecognizer: () -> SFSpeechRecognizer?
    init(authorize: @escaping () async -> Bool = {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
    }, makeRecognizer: @escaping () -> SFSpeechRecognizer? = { SFSpeechRecognizer(locale: Locale(identifier: "zh-HK")) }) {
        self.authorize = authorize; self.makeRecognizer = makeRecognizer
    }
    func check(file: URL, target: String) {
        cancel(); transcript = nil; message = nil; busy = true
        guard file.isFileURL else { finish("Only a local practice recording can be checked."); return }
        let id = UUID(); requestID = id
        Task {
            let authorized = await authorize()
            guard requestID == id else { return }
            guard authorized else { finish("Speech permission is off. You can still record and compare by listening."); return }
            guard let recognizer = makeRecognizer(), CantoneseVoiceLocale.accepts(recognizer.locale.identifier),
                  recognizer.supportsOnDeviceRecognition, recognizer.isAvailable else {
                finish("On-device Cantonese recognition is unavailable on this iPad. Nothing was uploaded. You can still compare your recording with the reference."); return
            }
            let request = SFSpeechURLRecognitionRequest(url: file)
            self.recognizer = recognizer
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = false
            // Do not prime recognition with the expected answer: this is a text comparison.
            recognition = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let final = result?.isFinal == true
                let failed = error != nil
                Task { @MainActor in
                    guard let self, self.requestID == id, self.busy else { return }
                    if final, let text {
                        self.transcript = text
                        self.finish(TranscriptComparison.message(target: target, transcript: text))
                    } else if failed { self.finish("The local transcript check failed. No cloud fallback was used. Listen to your recording or retry.") }
                }
            }
            timeout = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(45)) } catch { return }
                guard let self, self.requestID == id, self.busy else { return }
                self.finish("The local transcript check timed out. Your recording is still available for replay.")
            }
        }
    }
    private func finish(_ message: String) {
        requestID = UUID(); recognition?.cancel(); recognition = nil
        timeout?.cancel(); timeout = nil; recognizer = nil; busy = false; self.message = message
    }
    func cancel() {
        requestID = UUID(); recognition?.cancel(); recognition = nil
        timeout?.cancel(); timeout = nil; recognizer = nil; busy = false
        transcript = nil; message = nil
    }
}

/// One optional retained attempt per exact target. Temporary attempts are deleted on close.
@MainActor final class PracticeRecording: NSObject, ObservableObject, AVAudioRecorderDelegate {
    @Published private(set) var recording = false
    @Published private(set) var requesting = false
    @Published private(set) var file: URL?
    @Published private(set) var kept = false
    @Published private(set) var message: String?
    private var recorder: AVAudioRecorder?
    private let player = LocalAudioPlayer()
    private let saved: URL
    private var temporary: URL?
    private var generation = UUID()
    private var observers: [NSObjectProtocol] = []
    private let permission: () async -> Bool
    init(identifier: String, text: String, directory: URL? = nil, permission: @escaping () async -> Bool = { await AVAudioApplication.requestRecordPermission() }) {
        self.permission = permission
        let root = directory ?? URL.applicationSupportDirectory.appendingPathComponent("CantoLearning/Practice", isDirectory: true)
        let key = SHA256.hash(data: Data((identifier + "\u{0}" + text).utf8)).map { String(format: "%02x", $0) }.joined()
        saved = root.appendingPathComponent(key + ".m4a")
        super.init()
        if FileManager.default.fileExists(atPath: saved.path) { file = saved; kept = true }
        for name in [AVAudioSession.interruptionNotification, AVAudioSession.routeChangeNotification, UIApplication.didEnterBackgroundNotification] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard note.name == UIApplication.didEnterBackgroundNotification || LocalAudioPlayer.shouldPause(for: note) else { return }
                Task { @MainActor in self?.stop(); self?.player.pause() }
            })
        }
    }
    deinit { observers.forEach { NotificationCenter.default.removeObserver($0) } }
    func start() {
        guard !recording, !requesting else { return }
        requesting = true; message = nil
        let id = UUID(); generation = id
        Task {
            let allowed = await permission()
            guard generation == id else { return }
            requesting = false
            guard allowed else { message = "Microphone access is off. Enable it in Settings → Privacy & Security → Microphone → CantoLearning."; return }
            do {
                player.pause()
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
                try session.setActive(true)
                guard session.isInputAvailable else { throw PracticeError.noInput }
                let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
                let next = try AVAudioRecorder(url: url, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1, AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue])
                next.delegate = self
                guard next.record(forDuration: 60) else { throw PracticeError.captureFailed }
                if let temporary { try? FileManager.default.removeItem(at: temporary) }
                temporary = url; recorder = next; recording = true; file = nil; kept = false
                message = "Recording on this iPad · stops after 60 seconds."
            } catch { message = "Could not record: \(error.localizedDescription)"; try? AVAudioSession.sharedInstance().setActive(false) }
        }
    }
    func stop() {
        generation = UUID(); requesting = false
        guard recording else { return }
        recorder?.stop(); recording = false
        finishCapture()
    }
    private func finishCapture() {
        guard let temporary else { return }
        do {
            let audio = try AVAudioPlayer(contentsOf: temporary)
            guard audio.duration > 0.1 else { throw PracticeError.captureFailed }
            file = temporary; message = "Ready to replay. Choose Keep to retain this attempt after closing."
        } catch { file = nil; message = "No usable recording was captured. Please retry." }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self, self.recording, self.recorder === recorder else { return }
            self.recording = false
            if flag { self.finishCapture() } else {
                self.message = "Recording was interrupted. Please retry."
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }
    func replay() {
        guard let file, !recording else { return }
        do { try player.load(fileURL: file, rate: 1); try player.play() }
        catch { message = "Could not replay this recording. Please retry." }
    }
    func pausePlayback() { player.pause() }
    func keep() {
        guard let file, file != saved, !recording else { return }
        do {
            var directory = saved.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var values = URLResourceValues(); values.isExcludedFromBackup = true
            try directory.setResourceValues(values)
            let data = try Data(contentsOf: file)
            guard data.count <= 10_000_000 else { throw PracticeError.captureFailed }
            try data.write(to: saved, options: [.atomic, .completeFileProtection])
            self.file = saved; kept = true; message = "Kept on this iPad. Replaces your previous kept attempt for this passage."
        } catch { message = "Could not keep the recording. It remains available until you close this screen." }
    }
    func delete() {
        stop(); player.pause()
        do {
            for url in [temporary, FileManager.default.fileExists(atPath: saved.path) ? saved : nil].compactMap({ $0 }) where FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
            temporary = nil; file = nil; kept = false; message = "Recording deleted."
        } catch { message = "Could not delete the recording. Please retry." }
    }
    func close() {
        stop(); player.pause()
        if let temporary { try? FileManager.default.removeItem(at: temporary) }
        temporary = nil
        if !kept { file = nil }
    }
    enum PracticeError: LocalizedError {
        case noInput, captureFailed
        var errorDescription: String? { self == .noInput ? "No microphone input is available." : "No usable audio was captured." }
    }
}

struct PracticeView: View {
    @EnvironmentObject private var listening: CantoneseListening
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @StateObject private var recording: PracticeRecording
    @StateObject private var check = LocalTranscriptCheck()
    let text: String
    let reading: String
    let identifier: String
    let speaker: String?
    init(text: String, reading: String, identifier: String, speaker: String?) {
        self.text = text; self.reading = reading; self.identifier = identifier; self.speaker = speaker
        _recording = StateObject(wrappedValue: PracticeRecording(identifier: identifier, text: text))
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Cantonese target") {
                    Text(text).font(.title2)
                    ReferenceText(value: reading)
                    ListeningControls(text: text, identifier: "practice.reference." + identifier, speaker: speaker)
                        .disabled(recording.recording || recording.requesting || check.busy)
                        .simultaneousGesture(TapGesture().onEnded { recording.pausePlayback() })
                }
                Section("Your recording") {
                    Text("Record up to 60 seconds. Nothing is uploaded. Closing discards this attempt unless you choose Keep; one kept attempt per passage is stored on this iPad.").font(.caption)
                    if recording.recording {
                        Button("Stop recording", systemImage: "stop.circle") { recording.stop() }.accessibilityIdentifier("practice.stop")
                    } else {
                        Button("Record / retry", systemImage: "mic.circle") { listening.cancel(); check.cancel(); recording.start() }
                            .disabled(recording.requesting || listening.preparing).accessibilityIdentifier("practice.record")
                    }
                    if recording.requesting { ProgressView("Requesting microphone access") }
                    if recording.file != nil {
                        Button("Play my recording", systemImage: "play.circle") { listening.cancel(); recording.replay() }.disabled(check.busy)
                        Button(recording.kept ? "Kept on this iPad" : "Keep this attempt") { recording.keep() }.disabled(recording.kept || check.busy)
                        Button("Delete recording", role: .destructive) { check.cancel(); recording.delete() }
                    }
                    if let message = recording.message { Text(message).font(.callout).accessibilityIdentifier("practice.status") }
                }
                Section("Experimental feedback · text only") {
                    Text("Compare recognized Cantonese with your target using Apple's on-device recognition, if available. Recognition can be wrong. This does not assess tones, fluency or pronunciation accuracy. No cloud fallback or paid calls.").font(.caption)
                    Button("Check recognized words") {
                        guard let file = recording.file else { return }
                        listening.cancel(); recording.pausePlayback(); check.check(file: file, target: text)
                    }.disabled(recording.file == nil || recording.recording || check.busy).accessibilityIdentifier("practice.check")
                    if check.busy { ProgressView("Checking on this iPad"); Button("Cancel check") { check.cancel() } }
                    if let transcript = check.transcript { Text("Recognized: \(transcript)").font(.title3) }
                    if let message = check.message { Text(message).accessibilityIdentifier("practice.feedback") }
                }
            }.navigationTitle("Speaking practice").toolbar { Button("Done") { dismiss() } }
        }.onAppear { listening.cancel() }
            .onDisappear { check.cancel(); recording.close(); listening.cancel() }
            .onChange(of: phase) { _, value in if value == .background { check.cancel(); recording.stop(); recording.pausePlayback(); listening.cancel() } }
    }
}
