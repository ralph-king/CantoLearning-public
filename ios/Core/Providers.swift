import Foundation

public protocol LessonProviding {
    func loadLibrary() throws -> LessonLibrary
}

/// Fixture-only provider. Deliberately has no networking dependency.
public struct BundledLessonProvider: LessonProviding {
    public init() {}
    public func loadLibrary() throws -> LessonLibrary {
        guard let url = Bundle.module.url(forResource: "lessons", withExtension: "json") else {
            throw LessonValidationError(message: "Bundled lessons are missing. Reinstall a corrected build; saved data is retained.")
        }
        return try Self.decode(Data(contentsOf: url))
    }
    public static func decode(_ data: Data) throws -> LessonLibrary {
        guard data.count <= 10_000_000 else { throw LessonValidationError(message: "Lesson response exceeds size limit.") }
        let library = try JSONDecoder().decode(LessonLibrary.self, from: data)
        try LessonValidator.validate(library)
        return library
    }
}

public enum ServiceAvailability: Equatable, Sendable {
    case unavailable(String)
}
public protocol CantoneseAudioProviding { var availability: ServiceAvailability { get } }
public protocol PronunciationAssessing { var availability: ServiceAvailability { get } }
public struct UnavailableCantoneseAudioProvider: CantoneseAudioProviding {
    public init() {}
    public let availability = ServiceAvailability.unavailable("Cantonese audio unavailable: no approved recording is bundled. Voice evaluation is Phase 2.")
}
public struct UnavailableAssessmentProvider: PronunciationAssessing {
    public init() {}
    public let availability = ServiceAvailability.unavailable("Recording and assessment are not implemented in Phase 0. No microphone access or uploads occur.")
}
