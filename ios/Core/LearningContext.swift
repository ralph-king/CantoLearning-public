import Foundation

extension Lesson {
    /// Speaker slots follow first appearance, regardless of provider-specific IDs.
    public func voiceSlot(for unit: ContentUnit) -> String? {
        guard let id = unit.speakerID, let first = units.compactMap(\.speakerID).first else { return nil }
        return id == first ? "A" : "B"
    }
    /// Resolve authored IDs before text; identical strings can have different meanings.
    public func context(for point: LearningPoint) -> (ContentUnit, TokenSelection)? {
        for unit in units {
            if let span = unit.spans.first(where: { $0.learningPointIDs.contains(point.id) && $0.text == point.expression }) {
                return (unit, TokenSelection(start: span.start, end: span.end))
            }
        }
        // Grammar patterns such as 如果…就… link to a concrete example span.
        for unit in units {
            if let span = unit.spans.first(where: { $0.learningPointIDs.contains(point.id) }) {
                return (unit, TokenSelection(start: span.start, end: span.end))
            }
        }
        return nil
    }
}

public enum TranscriptComparison {
    public static func normalized(_ text: String) -> String {
        String(text.precomposedStringWithCanonicalMapping.unicodeScalars.filter {
            !CharacterSet.punctuationCharacters.contains($0) && !CharacterSet.whitespacesAndNewlines.contains($0)
        }).lowercased()
    }
    public static func message(target: String, transcript: String) -> String {
        let expected = normalized(target), heard = normalized(transcript)
        guard !heard.isEmpty else { return "No words were recognized. Listen to your recording and try again in a quieter place." }
        if expected == heard { return "The recognized text matches. This does not verify pronunciation or tones; compare your recording with the reference." }
        return "The recognized text differs. Compare the two lines and listen again. Recognition or spelling differences can cause this; it is not a pronunciation score."
    }
}
