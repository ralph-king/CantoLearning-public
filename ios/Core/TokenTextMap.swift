import Foundation

/// Explicit bridge from UIKit's UTF-16 coordinates to validated token occurrences.
/// Partial word/grapheme ranges expand to whole authored tokens; text is never normalized.
public struct TokenTextMap {
    public let text: String
    public let ranges: [NSRange]
    public let characterRanges: [NSRange]

    public init?(unit: ContentUnit) {
        text = unit.text
        var cursor = text.startIndex
        var mapped: [NSRange] = []
        for token in unit.tokens {
            guard !token.text.isEmpty,
                  let end = text.index(cursor, offsetBy: token.text.count, limitedBy: text.endIndex),
                  text[cursor..<end].utf8.elementsEqual(token.text.utf8) else { return nil }
            mapped.append(NSRange(cursor..<end, in: text))
            cursor = end
        }
        guard cursor == text.endIndex, !mapped.isEmpty else { return nil }
        ranges = mapped
        characterRanges = unit.text.indices.map { NSRange($0..<unit.text.index(after: $0), in: unit.text) }
    }

    public func selection(atUTF16Offset offset: Int) -> TokenSelection? {
        guard offset >= 0, offset < text.utf16.count,
              let index = ranges.firstIndex(where: { NSLocationInRange(offset, $0) }) else { return nil }
        return TokenSelection(start: index, end: index + 1)
    }

    public func selection(covering range: NSRange, characterMode: Bool = false) -> TokenSelection? {
        guard range.location != NSNotFound, range.location >= 0, range.length > 0,
              range.location <= text.utf16.count,
              range.length <= text.utf16.count - range.location else { return nil }
        let end = range.location + range.length
        guard let first = ranges.firstIndex(where: { NSMaxRange($0) > range.location }),
              let last = ranges.lastIndex(where: { $0.location < end }) else { return nil }
        if characterMode {
            guard let a = characterRanges.firstIndex(where: { NSMaxRange($0) > range.location }),
                  let b = characterRanges.lastIndex(where: { $0.location < end }) else { return nil }
            return TokenSelection(start: first, end: last + 1, characters: a..<(b + 1))
        }
        return TokenSelection(start: first, end: last + 1)
    }

    public func range(for selection: TokenSelection) -> NSRange? {
        guard selection.start >= 0, selection.start < selection.end, selection.end <= ranges.count else { return nil }
        if let characters = selection.characters {
            guard !characters.isEmpty, characters.lowerBound >= 0, characters.upperBound <= characterRanges.count else { return nil }
            let start = characterRanges[characters.lowerBound].location
            let end = NSMaxRange(characterRanges[characters.upperBound - 1])
            guard start >= ranges[selection.start].location, end <= NSMaxRange(ranges[selection.end - 1]),
                  start < NSMaxRange(ranges[selection.start]), end > ranges[selection.end - 1].location else { return nil }
            return NSRange(location: start, length: end - start)
        }
        let start = ranges[selection.start].location
        return NSRange(location: start, length: NSMaxRange(ranges[selection.end - 1]) - start)
    }

    /// A single highlighter: whole-token ranges retain authored phrase semantics;
    /// partial-token ranges retain exact grapheme boundaries for character lookup.
    public func unifiedSelection(covering range: NSRange) -> TokenSelection? {
        guard var result = selection(covering: range, characterMode: true),
              let exact = self.range(for: result) else { return nil }
        let whole = TokenSelection(start: result.start, end: result.end)
        if self.range(for: whole) == exact { result.characters = nil }
        return result
    }
}
