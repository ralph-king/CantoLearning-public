import SwiftUI
import CantoCore

@MainActor final class CharacterLookupModel: ObservableObject {
    @Published private(set) var meaning: CharacterMeaning?
    @Published private(set) var message: String?
    @Published private(set) var busy = false
    private var task: Task<Void, Never>?
    private var pending: Record?
    private var cacheError = false
    private struct Record: Codable { var request: CharacterLookupRequest; var origin: String; var meaning: CharacterMeaning? }
    private let directory: URL
    init(directory: URL = URL.applicationSupportDirectory.appendingPathComponent("CantoLearning/CharacterLookups", isDirectory: true)) {
        self.directory = directory
    }
    private func url(_ request: CharacterLookupRequest) throws -> URL { directory.appendingPathComponent(try request.cacheKey() + ".json") }
    private func save(_ record: Record) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(record).write(to: url(record.request), options: .atomic)
    }
    func load(_ request: CharacterLookupRequest?) {
        guard let request else { return }
        do {
            let file = try url(request)
            guard FileManager.default.fileExists(atPath: file.path) else { return }
            guard (try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) <= 32_000 else { throw LessonValidationError(message: "Saved character lookup is too large.") }
            let record = try JSONDecoder().decode(Record.self, from: Data(contentsOf: file))
            guard try record.request.cacheKey() == request.cacheKey() else { throw LessonValidationError(message: "Saved lookup belongs to another occurrence.") }
            if let result = record.meaning { try result.validate(character: request.character); meaning = result }
            pending = record
        } catch { cacheError = true; message = "Saved lookup could not be opened. \(error.localizedDescription)" }
    }
    func run(_ request: CharacterLookupRequest) {
        guard !busy else { return }
        if pending == nil { load(request) }
        guard meaning == nil, !cacheError else { return }
        busy = true
        task = Task {
            defer { busy = false; task = nil }
            do {
                guard let connection = try ConnectionStore.load() else { throw LessonValidationError(message: "Import the private service connection in Settings first.") }
                if let pending, pending.origin != connection.url { throw LessonValidationError(message: "Reconnect to the original service to resume this lookup.") }
                var record = pending ?? Record(request: request, origin: connection.url, meaning: nil)
                try save(record); pending = record // Persist before the paid POST; resume uses the same UUID.
                let service = LessonService(connection: connection)
                message = "Looking up this character in context…"
                var reply = try await service.request("api/lookups", method: "POST", body: JSONEncoder().encode(record.request))
                for _ in 0..<80 {
                    try Task.checkCancellation()
                    if let result = reply.lookup {
                        try result.validate(character: request.character)
                        record.meaning = result; try save(record); pending = record; meaning = result
                        message = "Saved for offline use. Reopening this occurrence makes no API call."; return
                    }
                    if ["failed", "cancelled"].contains(reply.status) { throw LessonValidationError(message: reply.message ?? "Lookup failed. No automatic paid retry.") }
                    try await Task.sleep(for: .seconds(2))
                    reply = try await service.request("api/lessons/\(record.request.requestID)")
                }
                message = "Still pending. Tap the lookup button to resume the same request."
            } catch is CancellationError { message = "Observation paused. Return to this character to resume the same request." }
            catch { message = error.localizedDescription }
        }
    }
    func pause() { task?.cancel() }
}

struct CharacterLookupView: View {
    @EnvironmentObject private var model: AppModel
    @StateObject private var lookup = CharacterLookupModel()
    let selection: TokenSelection
    let unit: ContentUnit
    private var request: CharacterLookupRequest? { CharacterLookupRequest(selection: selection, unit: unit) }
    private var meaning: CharacterMeaning? { LocalCharacterLookup.meaning(for: selection, in: unit) ?? lookup.meaning }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let meaning {
                Text(meaning.english).accessibilityIdentifier("selection.gloss")
                Text(meaning.explanation).font(.callout)
                Text(meaning.source).font(.caption).foregroundStyle(.secondary)
                if model.settings.showMandarin, let mandarin = meaning.mandarin {
                    Text("Mandarin equivalent · draft").font(.caption.bold())
                    if model.settings.showMandarinText { ReferenceText(value: mandarin.text).accessibilityIdentifier("selection.mandarin") }
                    if model.settings.showPinyin { ReferenceText(value: mandarin.pinyin).accessibilityIdentifier("selection.pinyin") }
                }
            } else if let request {
                Text("No saved meaning for this character in this occurrence. A character may be part of a word without an independent translation.")
                Button("Get contextual meaning (uses API credits)") { lookup.run(request) }
                    .disabled(lookup.busy).accessibilityIdentifier("character.lookup")
                Text("Sends nearby lesson text to your private service and OpenAI. Reserves at most US$0.04 within your total cap. Saved results are free to reopen. Dragging makes no paid calls.").font(.caption)
                if lookup.busy { HStack { ProgressView(); Button("Pause") { lookup.pause() } } }
            } else {
                Text("No saved character meaning or usable Cantonese reading for this selection.")
            }
            if let message = lookup.message { Text(message).font(.caption) }
        }
        .task { if meaning == nil { lookup.load(request) } }
        .onDisappear { lookup.pause() }
    }
}
