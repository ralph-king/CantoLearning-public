import Foundation

public struct LessonValidationError: LocalizedError, Equatable {
    public let message: String
    public init(message: String) { self.message = message }
    public var errorDescription: String? { message }
}

public enum LessonValidator {
    private static func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw LessonValidationError(message: message) }
    }
    private static func unique(_ values: [String]) -> Bool {
        values.allSatisfy { !$0.isEmpty } && Set(values).count == values.count
    }
    public static func validate(_ library: LessonLibrary) throws {
        try require(library.schemaVersion == 1, "Unsupported library schema; original data retained.")
        try require(!library.lessons.isEmpty && library.lessons.count <= 100, "Invalid lesson count.")
        try require(unique(library.lessons.map(\.id)), "Duplicate lesson IDs.")
        for lesson in library.lessons { try validate(lesson) }
        // Shared immutable IDs must identify identical content across lessons.
        var shared: [String: Data] = [:]
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        for unit in library.lessons.flatMap(\.units) {
            let bytes = try encoder.encode(unit)
            if let existing = shared[unit.id] { try require(existing == bytes, "Conflicting shared unit: \(unit.id)") }
            shared[unit.id] = bytes
        }
    }

    public static func validate(_ lesson: Lesson) throws {
        try require(lesson.schemaVersion == 1 && lesson.revision > 0, "Unsupported lesson version.")
        try require(!lesson.title.isEmpty && !lesson.topic.isEmpty && !lesson.difficulty.isEmpty, "Missing lesson metadata.")
        try require(!lesson.units.isEmpty && lesson.units.count <= 200, "Invalid unit count.")
        try require(unique(lesson.units.map(\.id)), "Duplicate unit IDs.")
        try require(unique(lesson.stages.map(\.id)), "Duplicate stage IDs.")
        try require(unique(lesson.learningPoints.map(\.id)), "Duplicate learning point IDs.")
        let unitIDs = Set(lesson.units.map(\.id))
        let pointIDs = Set(lesson.learningPoints.map(\.id))
        try require(unitIDs.contains(lesson.seedUnitID), "Missing seed unit.")
        for point in lesson.learningPoints {
            try require(!point.expression.isEmpty && !point.meaning.isEmpty && !point.explanation.isEmpty, "Incomplete learning point.")
        }
        for unit in lesson.units { try validate(unit, pointIDs: pointIDs) }
        for stage in lesson.stages {
            try require(!stage.title.isEmpty && !stage.unitIDs.isEmpty && unique(stage.unitIDs), "Empty or duplicate stage members.")
            try require(stage.unitIDs.allSatisfy { unitIDs.contains($0) }, "Dangling stage reference.")
            try require(unique(stage.newLearningPointIDs) && stage.newLearningPointIDs.allSatisfy { pointIDs.contains($0) }, "Dangling learning point.")
        }
        let expected: [StageKind] = lesson.mode == .paragraph
            ? [.word, .phrase, .sentence, .connected, .paragraph]
            : [.word, .phrase, .dialogue, .dialogue, .dialogue, .dialogue]
        try require(lesson.stages.map(\.kind) == expected, "Invalid stage progression.")
        try require(lesson.stages[0].unitIDs == [lesson.seedUnitID], "First stage must use seed ID.")
        let seed = lesson.units.first { $0.id == lesson.seedUnitID }!
        try require(seed.kind == .word, "Seed must be a vocabulary item.")
        let phraseUnits = lesson.units(in: lesson.stages[1])
        try require(phraseUnits.first?.kind == .phrase && phraseUnits[0].text.contains(seed.text), "Phrase must retain seed.")
        if lesson.mode == .dialogue {
            let final = lesson.units(in: lesson.stages[5])
            try require(final.count == 20, "Dialogue must finish at 20 turns.")
            try require(phraseUnits.count == 2 && phraseUnits[1].id == final[0].id, "Model sentence must reuse first turn.")
            let a = final[0].speakerID, b = final[1].speakerID
            try require(a != nil && b != nil && a != b, "Exactly two distinct speakers required.")
            for (i, unit) in final.enumerated() {
                try require(unit.kind == .turn && unit.speakerID == (i.isMultiple(of: 2) ? a : b), "Dialogue speakers must alternate.")
            }
            for (stage, count) in zip(lesson.stages.dropFirst(2), [2, 6, 10, 20]) {
                try require(stage.unitIDs == Array(final.prefix(count).map(\.id)), "Dialogue stages must be exact prefixes.")
            }
        } else {
            try require(lesson.stages.allSatisfy { $0.unitIDs.count == 1 }, "Paragraph stages each display one unit.")
            let units = lesson.stages.map { lesson.units(in: $0)[0] }
            try require(units.map(\.kind) == [.word, .phrase, .sentence, .passage, .paragraph], "Invalid paragraph unit types.")
            try require(units[2].text.contains(units[1].text) && units[3].text.hasPrefix(units[2].text) && units[4].text.hasPrefix(units[3].text), "Paragraph must retain prior material.")
            try require(!units[4].text.contains(where: { $0.isNewline }) && !units[4].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "Final content must be one paragraph.")
        }
    }

    private static func validate(_ unit: ContentUnit, pointIDs: Set<String>) throws {
        try require(!unit.text.isEmpty && unit.text.count <= 10_000 && !unit.english.isEmpty && !unit.jyutping.isEmpty, "Incomplete or oversized unit: \(unit.id)")
        try require(!unit.tokens.isEmpty && unique(unit.tokens.map(\.id)) && unique(unit.spans.map(\.id)), "Invalid token/span IDs.")
        try require(unit.tokens.map(\.text).joined().utf8.elementsEqual(unit.text.utf8), "Tokens do not reproduce original text.")
        // Reject boundaries inside an extended grapheme (e.g. between e and its accent).
        let characters = unit.tokens.flatMap { Array($0.text) }
        try require(characters == Array(unit.text), "Token splits a Unicode grapheme.")
        let reading = unit.tokens.map(\.jyutping).filter { !$0.isEmpty }.joined(separator: " ")
        try require(reading == unit.jyutping, "Unit reading differs from tokens.")
        for token in unit.tokens {
            try require(!token.text.isEmpty && !token.gloss.isEmpty, "Empty token or gloss.")
            let punctuation = token.text.unicodeScalars.allSatisfy { CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines).contains($0) }
            try require(punctuation || !token.jyutping.isEmpty, "Missing lexical reading.")
            let allHan = token.text.unicodeScalars.allSatisfy { (0x4E00...0x9FFF).contains($0.value) }
            if allHan {
                try require(token.jyutping.split(separator: " ").count == token.text.count, "Han token and Jyutping syllable count differ.")
            }
            for syllable in token.jyutping.split(separator: " ") {
                try require(syllable.range(of: "^[a-z]+[1-6]$", options: .regularExpression) != nil, "Invalid Jyutping tone notation.")
            }
        }
        try validate(unit.mandarin)
        try validateHokkien(unit.hokkien)
        var ranges = Set<String>()
        for span in unit.spans {
            let selection = TokenSelection(start: span.start, end: span.end)
            try require(selection.isValid(in: unit), "Span out of bounds.")
            try require(ranges.insert("\(span.start):\(span.end)").inserted, "Ambiguous duplicate span range.")
            let exactText = (selection.surface(in: unit) ?? "").utf8.elementsEqual(span.text.utf8)
            try require(exactText && selection.reading(in: unit) == span.jyutping, "Span text/reading mismatch.")
            try require(!span.english.isEmpty && span.learningPointIDs.allSatisfy { pointIDs.contains($0) }, "Invalid span gloss/reference.")
            if let reference = span.mandarin { try validate(reference) }
            if let reference = span.hokkien { try validateHokkien(reference) }
        }
        for index in unit.tokens.indices {
            try require(unit.spans.contains { $0.start == index && $0.end == index + 1 }, "Every token needs an offline contextual span.")
        }
    }

    public static func validateHokkien(_ h: HokkienReference) throws {
        try require(!h.notes.isEmpty, "Hokkien needs a status explanation.")
        if h.status == .unavailable {
            try require(h.text == nil && h.romanization == nil && h.dialect == nil && h.orthography == nil, "Unavailable Hokkien must not claim content or labels.")
        } else {
            try require(!(h.romanization ?? "").isEmpty && !(h.dialect ?? "").isEmpty && !(h.orthography ?? "").isEmpty, "Hokkien dialect and orthography required separately.")
            try require(!["poj", "pe̍h-ōe-jī", "lannang orthography", "tailo"].contains(h.dialect!.lowercased()), "Orthography is not a Hokkien dialect.")
            if h.status == .verified { try require(!h.sources.isEmpty, "Verified Hokkien needs provenance.") }
        }
        try require(h.sources.count <= 10 && h.sources.allSatisfy { URL(string: $0)?.scheme == "https" }, "Invalid Hokkien source URL.")
    }

    private static func validate(_ reference: MandarinReference) throws {
        try require(reference.status != .unavailable && !reference.text.isEmpty && !reference.pinyin.isEmpty, "Mandarin text and Pinyin required.")
    }
}
