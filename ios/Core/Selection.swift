import Foundation

/// Token indices identify this occurrence, never a global substring match.
public struct TokenSelection: Equatable, Sendable {
    public var start: Int
    public var end: Int
    /// Optional absolute extended-grapheme offsets for explicit character mode.
    public var characters: Range<Int>?
    public init(start: Int, end: Int, characters: Range<Int>? = nil) { self.start = start; self.end = end; self.characters = characters }

    public func isValid(in unit: ContentUnit) -> Bool {
        guard start >= 0 && start < end && end <= unit.tokens.count else { return false }
        if let characters {
            let lower = unit.tokens.prefix(start).reduce(0) { $0 + $1.text.count }
            let upper = unit.tokens.prefix(end).reduce(0) { $0 + $1.text.count }
            let firstEnd = lower + unit.tokens[start].text.count
            let lastStart = upper - unit.tokens[end - 1].text.count
            return !characters.isEmpty && characters.lowerBound >= lower && characters.upperBound <= upper
                && characters.lowerBound < firstEnd && characters.upperBound > lastStart
        }
        return true
    }

    public func surface(in unit: ContentUnit) -> String? {
        guard isValid(in: unit) else { return nil }
        guard let range = range(in: unit) else { return nil }
        return String(unit.text[range])
    }

    public func cachedSpan(in unit: ContentUnit) -> ContextSpan? {
        guard isValid(in: unit) else { return nil }
        return unit.spans.first { $0.start == start && $0.end == end && $0.text == surface(in: unit) }
    }

    public func reading(in unit: ContentUnit) -> String {
        guard isValid(in: unit) else { return "" }
        if let characters {
            var offset = 0
            var readings: [String] = []
            for token in unit.tokens {
                let next = offset + token.text.count
                defer { offset = next }
                guard offset < characters.upperBound && next > characters.lowerBound else { continue }
                let syllables = token.jyutping.split(separator: " ").map(String.init)
                if syllables.count == token.text.count {
                    let a = max(0, characters.lowerBound - offset), b = min(token.text.count, characters.upperBound - offset)
                    readings.append(contentsOf: syllables[a..<b])
                } else if characters.lowerBound <= offset && characters.upperBound >= next, !token.jyutping.isEmpty {
                    readings.append(token.jyutping)
                }
            }
            return readings.joined(separator: " ")
        }
        return unit.tokens[start..<end].map(\.jyutping).filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Uses Character boundaries and exact token prefixes, including emoji/combining marks.
    public func range(in unit: ContentUnit) -> Range<String.Index>? {
        guard isValid(in: unit), unit.tokens.map(\.text).joined().utf8.elementsEqual(unit.text.utf8) else { return nil }
        let lower = characters?.lowerBound ?? unit.tokens.prefix(start).reduce(0) { $0 + $1.text.count }
        let count = characters?.count ?? unit.tokens[start..<end].reduce(0) { $0 + $1.text.count }
        guard let a = unit.text.index(unit.text.startIndex, offsetBy: lower, limitedBy: unit.text.endIndex),
              let b = unit.text.index(a, offsetBy: count, limitedBy: unit.text.endIndex) else { return nil }
        return a..<b
    }
}
