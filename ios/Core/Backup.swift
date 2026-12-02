import Foundation
import CryptoKit

public struct BackupPreview: Sendable {
    public let createdAt: Date
    public let state: SavedState
}

/// Portable, checksummed data only. Service credentials and audio are never exported.
public enum LibraryBackup {
    public static let maximumBytes = 28_000_000
    private struct Envelope: Codable {
        var format: String
        var version: Int
        var createdAt: Date
        var sha256: String
        var payload: Data
    }
    private static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    public static func export(_ state: SavedState, at date: Date = Date()) throws -> Data {
        try state.validate()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let payload = try encoder.encode(state)
        guard payload.count <= 20_000_000 else { throw LessonValidationError(message: "Library exceeds backup size limit.") }
        return try encoder.encode(Envelope(format: "CantoLearningBackup", version: 1, createdAt: date, sha256: digest(payload), payload: payload))
    }
    public static func inspect(_ data: Data) throws -> BackupPreview {
        guard data.count <= maximumBytes else { throw LessonValidationError(message: "Backup is too large. Library unchanged.") }
        let envelope = try JSONDecoder().decode(Envelope.self, from: data)
        guard envelope.format == "CantoLearningBackup", envelope.version == 1, envelope.payload.count <= 20_000_000,
              envelope.sha256 == digest(envelope.payload), envelope.createdAt.timeIntervalSince1970.isFinite else {
            throw LessonValidationError(message: "Unsupported or damaged backup. Library unchanged.")
        }
        let state = try JSONDecoder().decode(SavedState.self, from: envelope.payload)
        try state.validate()
        return BackupPreview(createdAt: envelope.createdAt, state: state)
    }
    public static func merge(_ backup: BackupPreview, into current: SavedState) throws -> SavedState {
        var merged = current
        for lesson in backup.state.lessons { try merged.add(lesson) }
        for (id, stage) in backup.state.stageByLesson { merged.stageByLesson[id] = stage }
        for (id, exposure) in backup.state.exposures {
            if let existing = merged.exposures[id] {
                merged.exposures[id] = Exposure(encounters: max(existing.encounters, exposure.encounters), lastSeen: max(existing.lastSeen, exposure.lastSeen))
            } else { merged.exposures[id] = exposure }
        }
        merged.settings = backup.state.settings
        // Absence of an override means the original title, not "keep today's rename".
        // Only lessons present in this backup are restored; unrelated names survive.
        for lesson in backup.state.lessons { merged.lessonNames?.removeValue(forKey: lesson.id) }
        for (id, title) in backup.state.lessonNames ?? [:] { try merged.rename(lessonID: id, title: title) }
        if merged.lessonNames?.isEmpty == true { merged.lessonNames = nil }
        try merged.validate()
        return merged
    }
}
