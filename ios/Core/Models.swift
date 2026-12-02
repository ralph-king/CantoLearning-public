import Foundation

public enum LessonMode: String, Codable, Sendable { case paragraph, dialogue }
public enum ReferenceStatus: String, Codable, Sendable { case draft, verified, unavailable }
public enum UnitKind: String, Codable, Sendable { case word, phrase, sentence, passage, paragraph, turn }
public enum StageKind: String, Codable, Sendable { case word, phrase, sentence, connected, paragraph, dialogue }

public struct MandarinReference: Codable, Equatable, Sendable {
    public var text: String
    public var pinyin: String
    public var status: ReferenceStatus
}

public struct HokkienReference: Codable, Equatable, Sendable {
    public var text: String?
    public var romanization: String?
    public var dialect: String?
    public var orthography: String?
    public var status: ReferenceStatus
    public var notes: String
    public var sources: [String]
}

public struct Token: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var text: String
    public var jyutping: String
    public var gloss: String
}

public struct ContextSpan: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var start: Int
    public var end: Int
    public var text: String
    public var jyutping: String
    public var english: String
    public var explanation: String?
    public var mandarin: MandarinReference?
    public var learningPointIDs: [String]
    public var hokkien: HokkienReference?
}

public struct ContentUnit: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var kind: UnitKind
    public var speakerID: String?
    public var text: String
    public var jyutping: String
    public var english: String
    public var mandarin: MandarinReference
    public var hokkien: HokkienReference
    public var tokens: [Token]
    public var spans: [ContextSpan]
}

public struct LearningPoint: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var category: String
    public var expression: String
    public var meaning: String
    public var explanation: String
}

public struct LessonStage: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var kind: StageKind
    public var title: String
    public var unitIDs: [String]
    public var newLearningPointIDs: [String]
}

public struct GenerationMetadata: Codable, Equatable, Sendable {
    public var source: String
    public var promptVersion: String
    public var validationStatus: ReferenceStatus
    public var modelID: String?
    public var createdAt: String?
}

public struct Lesson: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var schemaVersion: Int
    public var revision: Int
    public var mode: LessonMode
    public var title: String
    public var topic: String
    public var difficulty: String
    public var seedUnitID: String
    public var units: [ContentUnit]
    public var stages: [LessonStage]
    public var learningPoints: [LearningPoint]
    public var metadata: GenerationMetadata

    public func units(in stage: LessonStage) -> [ContentUnit] {
        stage.unitIDs.compactMap { id in units.first { $0.id == id } }
    }
}

public struct LessonLibrary: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var lessons: [Lesson]
}
