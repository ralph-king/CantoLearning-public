import Foundation

/// Supplements only the immutable bundled occurrences. Never guesses a sense for generated text.
public enum MandarinLookup {
    private static let bundled = (try? BundledLessonProvider().loadLibrary().lessons.flatMap(\.units)) ?? []
    private static let entries: [String: [String]] = {
        guard let url = Bundle.module.url(forResource: "mandarin-supplements", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let result = try? JSONDecoder().decode([String: [String]].self, from: data) else { return [:] }
        return result
    }()
    public static func reference(for selection: TokenSelection, in unit: ContentUnit) -> MandarinReference? {
        guard selection.isValid(in: unit) else { return nil }
        if let reference = selection.cachedSpan(in: unit)?.mandarin { return reference }
        if selection.surface(in: unit) == unit.text { return unit.mandarin }
        guard bundled.contains(unit), let span = selection.cachedSpan(in: unit),
              let entry = entries[span.text + "|" + span.english], entry.count == 2 else { return nil }
        return MandarinReference(text: entry[0], pinyin: entry[1], status: .draft)
    }
}
