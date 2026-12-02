import AVFoundation
import SwiftUI
import UIKit

struct VoiceDiagnosticsView: View {
    @EnvironmentObject private var listening: CantoneseListening
    var body: some View {
        Form {
            Section("Listening voice") {
                Picker("Voice", selection: Binding(get: { listening.selectedVoiceID }, set: { listening.selectVoice($0) })) {
                    Text("Automatic").tag(String?.none)
                    ForEach(listening.installedVoices, id: \.id) { voice in
                        Text("\(voice.name) · \(voice.quality) · \(voice.language)").tag(Optional(voice.id))
                    }
                    if let id = listening.selectedVoiceID, !listening.installedVoices.contains(where: { $0.id == id }) {
                        Text("Previously selected voice · currently unavailable").tag(Optional(id))
                    }
                }.disabled(listening.preparing || listening.checkingVoices).accessibilityIdentifier("voices.selection")
                Text("Your choice is saved on this iPad. Each voice keeps separate saved audio; changing speed reuses the same file. Automatic prefers higher-quality available Cantonese voices for new audio.").font(.caption)
            }
            Section("Cantonese voice detection") {
                Text("This checks which voices iPadOS makes available to CantoLearning. It does not play audio, change voices, or use API credits.")
                Button("Refresh voice list") { Task { await listening.checkVoices() } }
                    .disabled(listening.preparing || listening.checkingVoices)
                    .accessibilityIdentifier("voices.refresh")
                if listening.checkingVoices { ProgressView("Checking installed voices") }
                if let report = listening.voiceReport {
                    Text(report).font(.footnote.monospaced()).textSelection(.enabled)
                        .accessibilityIdentifier("voices.report")
                    ShareLink("Share diagnostic report", item: diagnosticHeader + report)
                }
            }
            Section("Dialogue speakers") {
                ForEach(["A", "B"], id: \.self) { speaker in
                    Picker("Speaker \(speaker)", selection: Binding(get: { listening.speakerVoices[speaker] }, set: { listening.selectSpeakerVoice($0, speaker: speaker) })) {
                        Text("Use listening voice").tag(String?.none)
                        ForEach(listening.installedVoices, id: \.id) { voice in
                            Text("\(voice.name) · \(voice.quality)").tag(Optional(voice.id))
                        }
                        if let id = listening.speakerVoices[speaker], !listening.installedVoices.contains(where: { $0.id == id }) {
                            Text("Saved voice unavailable").tag(Optional(id))
                        }
                    }.disabled(listening.preparing || listening.checkingVoices).accessibilityIdentifier("voices.speaker.\(speaker)")
                }
                Text("A is the first speaker, B is the second. Each turn and its highlighted selections use that speaker's choice. Two distinct voices require two available Cantonese voices. Siri voices not exposed by Apple's speech API cannot be selected.").font(.caption)
            }
            Section("If your downloaded voice is missing") {
                Text("If Sinji Enhanced plays in Settings but is missing here, share this report with the developer. It contains voice names and language identifiers, not lessons, recordings or account credentials. Personal Voice entries are excluded.")
                Text("You can also restart the iPad once and refresh this list. Keep your existing voice download and saved lessons.")
            }
        }.navigationTitle("Cantonese voice")
            .task { await listening.checkVoices() }
            .onReceive(NotificationCenter.default.publisher(for: AVSpeechSynthesizer.availableVoicesDidChangeNotification)) { _ in
                Task { await listening.checkVoices() }
            }
    }
    private var diagnosticHeader: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
        return "CantoLearning \(version) (\(build)); iPadOS \(UIDevice.current.systemVersion)\n"
    }
}
