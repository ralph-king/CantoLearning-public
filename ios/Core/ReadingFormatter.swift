import Foundation

/// Display-only punctuation: canonical token readings and immutable lesson IDs stay unchanged.
public enum ReadingFormatter {
    /// Presentation only: retain apostrophes, tone marks and decimal points.
    public static func chinesePunctuation(_ text: String) -> String {
        let characters = Array(text)
        let marks: [Character: Character] = [".": "。", ",": "，", "?": "？", "!": "！", ";": "；", ":": "：", "(": "（", ")": "）"]
        return String(characters.enumerated().map { index, c in
            if c == ".", index > 0, index + 1 < characters.count,
               characters[index - 1].isNumber, characters[index + 1].isNumber { return c }
            return marks[c] ?? c
        })
    }
    public static func jyutping<S: Sequence>(_ tokens: S) -> String where S.Element == Token {
        let opening = Set("(（「『“‘[")
        var result = ""
        for token in tokens {
            if !token.jyutping.isEmpty {
                if let last = result.last, !last.isWhitespace, !opening.contains(last) { result += " " }
                result += token.jyutping
            } else {
                for c in token.text {
                    if c.isWhitespace {
                        if !result.isEmpty, result.last?.isWhitespace != true { result += " " }
                    } else if c.unicodeScalars.allSatisfy({ CharacterSet.punctuationCharacters.contains($0) }) {
                        let mark = chinesePunctuation(String(c))
                        if let first = mark.first, opening.contains(first), !result.isEmpty, result.last?.isWhitespace != true { result += " " }
                        result += mark
                    }
                }
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public extension TokenSelection {
    func displayReading(in unit: ContentUnit) -> String {
        guard isValid(in: unit) else { return "" }
        if characters != nil { return reading(in: unit) }
        return ReadingFormatter.jyutping(unit.tokens[start..<end])
    }
}
