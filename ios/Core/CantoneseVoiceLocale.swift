import Foundation

/// Accept only explicit Hong Kong Cantonese locale forms, never generic Chinese
/// or a Mandarin fallback returned by the operating system.
public enum CantoneseVoiceLocale {
    public static let lookupCodes = ["zh-HK", "yue-HK", "zh-Hant-HK", "yue-Hant-HK"]

    public static func accepts(_ language: String) -> Bool {
        let normalized = language.replacingOccurrences(of: "_", with: "-").lowercased()
        return ["zh-hk", "zh-hant-hk", "yue-hk", "yue-hant-hk",
                "zh-yue-hk", "zh-yue-hant-hk"].contains(normalized)
    }
}
