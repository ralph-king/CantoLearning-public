import Foundation
import CryptoKit

/// Generation identity deliberately has no playback-rate or unit-ID field.
public struct AudioIdentity: Codable, Equatable, Sendable {
    public var text: String
    public var locale: String
    public var provider: String
    public var model: String
    public var voice: String
    public var instructionVersion: String
    public var format: String
    public var sampleRate: Int
    public var channels: Int
    public init(text: String, locale: String = "zh-HK", provider: String, model: String, voice: String,
                instructionVersion: String, format: String, sampleRate: Int, channels: Int) {
        self.text = text; self.locale = locale; self.provider = provider; self.model = model
        self.voice = voice; self.instructionVersion = instructionVersion; self.format = format
        self.sampleRate = sampleRate; self.channels = channels
    }
    public func cacheKey() throws -> String {
        guard locale == "zh-HK", !text.isEmpty, !provider.isEmpty, !model.isEmpty, !voice.isEmpty,
              !instructionVersion.isEmpty, ["wav", "m4a", "mp3"].contains(format), sampleRate > 0, (1...2).contains(channels) else {
            throw LessonValidationError(message: "Invalid Cantonese audio identity.")
        }
        var normalized = self
        normalized.text = text.precomposedStringWithCanonicalMapping
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(normalized)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

/// Serialized, persistent storage; callers validate playable audio BEFORE storing.
/// No generation, transport, credentials, or playback-speed dependency exists here.
public actor AudioFileCache {
    public let directory: URL
    public init(directory: URL) { self.directory = directory }
    public func existing(_ identity: AudioIdentity) throws -> URL? {
        let url = try location(identity)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        guard (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) > 0 else {
            throw LessonValidationError(message: "Cached audio is empty; explicit replacement required.")
        }
        return url
    }
    public func storeValidatedAudio(_ data: Data, for identity: AudioIdentity) throws -> URL {
        guard !data.isEmpty && data.count <= 50_000_000 else { throw LessonValidationError(message: "Invalid audio size.") }
        if let saved = try existing(identity) { return saved }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = try location(identity)
        try data.write(to: url, options: .atomic)
        return url
    }
    private func location(_ identity: AudioIdentity) throws -> URL {
        directory.appendingPathComponent("\(try identity.cacheKey()).\(identity.format)")
    }
}
