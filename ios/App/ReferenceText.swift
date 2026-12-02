import SwiftUI
import CantoCore

/// Traditional-Chinese punctuation glyphs are centered in their full-width cells.
/// Dynamic Type still scales the larger reading/reference text.
struct ReferenceText: View {
    let value: String
    var body: some View {
        Text(ReadingFormatter.chinesePunctuation(value))
            .font(.custom("PingFangTC-Regular", size: 22, relativeTo: .title2))
            .environment(\.locale, Locale(identifier: "zh_Hant_TW"))
            .textSelection(.enabled)
    }
}
