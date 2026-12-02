import Foundation

/// A deliberately small, attributed lexical fallback, not a word-by-word translator.
public enum HokkienLookup {
    public static func reference(for cantonese: String) -> HokkienReference {
        let lexical: [String: (String, String)] = [
            "食飯": ("chia̍h pn̄g", "https://ahmami.org/dictionary/tsiah-png-to-eat"),
            "朋友": ("pêng iú", "https://ahmami.org/dictionary/ping-iu-friend")
        ]
        if let value = lexical[cantonese] {
            return HokkienReference(text: cantonese, romanization: value.0, dialect: "Philippine Hokkien",
                                    orthography: "POJ", status: .draft,
                                    notes: "Lexical reference checked against ahmami. Contextual use and pronunciation still need fluent-speaker review. POJ is a spelling system, not a dialect.", sources: [value.1])
        }
        // Exact source spellings/readings, not converted to POJ. These are lexical aids.
        let taiwanese: [String: (String, String, String)] = [
            "一齊": ("做伙", "tsò-hué", "6947"),
            "唔緊要": ("無要緊", "bô iàu-kín", "8623"),
            "時間": ("時間", "sî-kan", "6050"),
            "餐廳": ("餐廳", "tshan-thiann", "22290"),
            "附近": ("附近", "hù-kīn", "22203"),
            "多謝": ("多謝", "to-siā", "2415"),
            "屋企": ("厝", "tshù", "5790"),
            "收工": ("煞工", "suah-kang", "29094"),
            "飲茶": ("啉茶", "lim tê", "7046")
        ]
        if let value = taiwanese[cantonese] {
            return HokkienReference(text: value.0, romanization: value.1, dialect: "Taiwanese Hokkien",
                orthography: "Tâi-lô (Taiwanese Romanization)", status: .draft,
                notes: "Not verified Philippine Hokkien. Lexical reference: Ministry of Education, Taiwan, Dictionary of Common Taiwanese Taigi. Source headword/reading retained; this Cantonese equivalence needs contextual review. CC BY-ND 3.0 TW.",
                sources: ["https://sutian.moe.edu.tw/zh-hant/su/" + value.2 + "/", "https://sutian.moe.edu.tw/zh-hant/piantsip/pankhuan-singbing/"])
        }
        return HokkienReference(text: nil, romanization: nil, dialect: nil, orthography: nil, status: .unavailable,
                                notes: "No reliable contextual Hokkien reference is saved for this selection.", sources: [])
    }
    public static func effective(_ reference: HokkienReference?, for text: String) -> HokkienReference {
        if let reference, reference.status != .unavailable { return reference }
        return Self.reference(for: text)
    }
}
