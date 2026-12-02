import Foundation

public struct DisplaySettings: Codable, Equatable, Sendable {
    public var showJyutping = true
    public var showMandarin = true
    public var showMandarinText = true
    public var showPinyin = true
    public var showHokkien = true
    public var showHokkienText = true
    public var showHokkienRomanization = true
    public var playbackRate: Double = 1
    public init() {}
}
public struct Exposure: Codable, Equatable, Sendable {
    public var encounters: Int
    public var lastSeen: Date
    // Encounters are exposure only. No mastery or pronunciation score is inferred.
}
public struct SavedState: Codable, Equatable, Sendable {
    public var schemaVersion = 1
    public var lessons: [Lesson]
    public var stageByLesson: [String: Int] = [:]
    public var exposures: [String: Exposure] = [:]
    public var settings = DisplaySettings()
    public var lessonNames: [String: String]?
    public init(lessons: [Lesson]) { self.lessons = lessons }

    public func title(for lesson: Lesson) -> String { lessonNames?[lesson.id] ?? lesson.title }

    public mutating func rename(lessonID: String, title: String) throws {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard lessons.contains(where: { $0.id == lessonID }), !trimmed.isEmpty, trimmed.count <= 100 else {
            throw LessonValidationError(message: "Choose a lesson name between 1 and 100 characters.")
        }
        if lessonNames == nil { lessonNames = [:] }
        lessonNames?[lessonID] = trimmed
    }

    public mutating func add(_ lesson: Lesson) throws {
        if let existing = lessons.first(where: { $0.id == lesson.id }) {
            guard existing == lesson else { throw LessonValidationError(message: "This lesson ID already has different content. Existing lesson retained.") }
            return
        }
        var candidate = self
        candidate.lessons.append(lesson)
        try candidate.validate()
        self = candidate
    }

    public mutating func visit(lessonID: String, stageIndex: Int, at date: Date = Date()) throws {
        guard let lesson = lessons.first(where: { $0.id == lessonID }), lesson.stages.indices.contains(stageIndex) else {
            throw LessonValidationError(message: "Invalid saved stage.")
        }
        stageByLesson[lessonID] = stageIndex
        for id in lesson.stages[stageIndex].newLearningPointIDs {
            exposures[id] = Exposure(encounters: (exposures[id]?.encounters ?? 0) + 1, lastSeen: date)
        }
    }
    public func validate() throws {
        guard schemaVersion == 1 else { throw LessonValidationError(message: "Unsupported saved-data version. Nothing has been overwritten.") }
        try LessonValidator.validate(LessonLibrary(schemaVersion: 1, lessons: lessons))
        for (id, title) in lessonNames ?? [:] {
            guard lessons.contains(where: { $0.id == id }), !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, title.count <= 100 else {
                throw LessonValidationError(message: "Invalid saved lesson name.")
            }
        }
        guard settings.playbackRate.isFinite, (0.5...1.5).contains(settings.playbackRate) else { throw LessonValidationError(message: "Invalid playback rate in saved settings.") }
        for (id, index) in stageByLesson {
            guard let lesson = lessons.first(where: { $0.id == id }), lesson.stages.indices.contains(index) else {
                throw LessonValidationError(message: "Saved progress refers to a missing lesson/stage.")
            }
        }
        let pointIDs = Set(lessons.flatMap { $0.learningPoints.map(\.id) })
        guard exposures.allSatisfy({ pointIDs.contains($0.key) && $0.value.encounters >= 0 }) else {
            throw LessonValidationError(message: "Invalid exposure history.")
        }
    }
}

public protocol StateStoring {
    func load() throws -> SavedState?
    func save(_ state: SavedState) throws
}

/// One atomic, versioned snapshot in Application Support. Never resets corrupt data.
public final class FileStateStore: StateStoring {
    public let url: URL
    public init(directory: URL) { url = directory.appendingPathComponent("library-v1.json") }
    public func load() throws -> SavedState? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= 20_000_000 else { throw LessonValidationError(message: "Saved data is too large; original retained.") }
        let state = try JSONDecoder().decode(SavedState.self, from: Data(contentsOf: url))
        try state.validate()
        return state
    }
    public func save(_ state: SavedState) throws {
        try state.validate()
        // A corrupt/future-version store cannot be silently replaced by a fresh session.
        _ = try load()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(state)
        guard data.count <= 20_000_000 else { throw LessonValidationError(message: "Saved data exceeds size limit.") }
        try data.write(to: url, options: .atomic)
    }
}
