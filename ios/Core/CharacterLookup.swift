import Foundation
import CryptoKit

public struct CharacterMeaning: Codable, Equatable, Sendable {
    public var character: String
    public var english: String
    public var explanation: String
    public var mandarin: MandarinReference?
    public var source: String
    public func validate(character expected: String) throws {
        guard character == expected, character.count == 1, !english.isEmpty, english.count <= 1200,
              !explanation.isEmpty, explanation.count <= 1200, !source.isEmpty, source.count <= 200 else {
            throw LessonValidationError(message: "Invalid contextual character result.")
        }
        if let mandarin {
            guard mandarin.status == .draft, !mandarin.text.isEmpty, mandarin.text.count <= 500,
                  !mandarin.pinyin.isEmpty, mandarin.pinyin.count <= 500 else {
                throw LessonValidationError(message: "Invalid character reference.")
            }
        }
    }
}

public struct CharacterLookupRequest: Codable, Equatable, Sendable {
    public var requestID: String
    public var kind = "character"
    public var character: String
    public var jyutping: String
    public var prefix: String
    public var suffix: String
    public var word: String
    public var wordEnglish: String
    public var occurrenceID: String

    public init?(selection: TokenSelection, unit: ContentUnit) {
        guard let range = selection.range(in: unit), let character = selection.surface(in: unit), character.count == 1,
              character.unicodeScalars.count == 1,
              character.range(of: "^\\p{Han}$", options: .regularExpression) != nil,
              selection.reading(in: unit).range(of: "^[a-z]+[1-6]$", options: .regularExpression) != nil else { return nil }
        self.requestID = UUID().uuidString.lowercased()
        self.character = character; self.jyutping = selection.reading(in: unit)
        prefix = String(unit.text[..<range.lowerBound].suffix(300))
        suffix = String(unit.text[range.upperBound...].prefix(300))
        word = unit.tokens[selection.start].text; wordEnglish = unit.tokens[selection.start].gloss
        occurrenceID = unit.id + "#" + String(unit.text.distance(from: unit.text.startIndex, to: range.lowerBound))
    }
    public func cacheKey() throws -> String {
        var identity = self
        identity.requestID = "character-lookup-v1"
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return SHA256.hash(data: try encoder.encode(identity)).map { String(format: "%02x", $0) }.joined()
    }
}

public enum LocalCharacterLookup {
    public static func meaning(for selection: TokenSelection, in unit: ContentUnit) -> CharacterMeaning? {
        guard let text = selection.surface(in: unit), text.count == 1 else { return nil }
        if let span = selection.cachedSpan(in: unit) {
            return CharacterMeaning(character: text, english: span.english,
                explanation: span.explanation ?? "Saved meaning for this occurrence.",
                mandarin: MandarinLookup.reference(for: selection, in: unit), source: "Saved lesson reference · no API call")
        }
        // Numerals in clock expressions have a clear local contextual interpretation.
        // Do not pretend 一 inside 一齊 has an independent numerical meaning here.
        let digits: [Character: (String, String)] = ["零": ("zero", "líng"), "一": ("one", "yī"), "二": ("two", "èr"), "三": ("three", "sān"), "四": ("four", "sì"), "五": ("five", "wǔ"), "六": ("six", "liù"), "七": ("seven", "qī"), "八": ("eight", "bā"), "九": ("nine", "jiǔ"), "十": ("ten", "shí")]
        let word = unit.tokens[selection.start].text
        guard word.hasSuffix("點"), !word.dropLast().isEmpty, word.dropLast().allSatisfy({ digits[$0] != nil }),
              let c = text.first, let digit = digits[c] else { return nil }
        return CharacterMeaning(character: text, english: digit.0,
            explanation: "Numeral inside \(word) (\(unit.tokens[selection.start].gloss)). The complete word keeps its own meaning.",
            mandarin: MandarinReference(text: text, pinyin: digit.1, status: .draft), source: "Local number reference · no API call")
    }
}
