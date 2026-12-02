import SwiftUI
import CantoCore

struct SelectionDetailsView: View {
    @EnvironmentObject private var model: AppModel
    let unit: ContentUnit
    let selected: TokenSelection
    var speaker: String? = nil
    @State private var create = false
    private var surface: String { selected.surface(in: unit) ?? "" }
    private var characterSelection: TokenSelection {
        let lower = selected.characters?.lowerBound ?? unit.tokens.prefix(selected.start).reduce(0) { $0 + $1.text.count }
        return TokenSelection(start: selected.start, end: selected.end, characters: lower..<(lower + 1))
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Selected · \(selected.surface(in: unit) ?? "")").font(.headline).accessibilityIdentifier("selection.surface")
            if model.settings.showJyutping { ReferenceText(value: selected.displayReading(in: unit)) }
            if selected.surface(in: unit)?.count == 1, selected.cachedSpan(in: unit) == nil {
                CharacterLookupView(selection: characterSelection, unit: unit)
                    .id("\(unit.id).\(selected.characters?.lowerBound ?? unit.tokens.prefix(selected.start).reduce(0) { $0 + $1.text.count })")
            } else if let span = selected.cachedSpan(in: unit) {
                Text(span.english).accessibilityIdentifier("selection.gloss")
                if let explanation = span.explanation { Text(explanation).font(.caption) }

            } else {
                Text("Contextual translation unavailable for this range. Offline component meanings are shown below; they are not a sentence translation.")
            }
            if model.settings.showMandarin, !(surface.count == 1 && selected.cachedSpan(in: unit) == nil) {
                if let mandarin = MandarinLookup.reference(for: selected, in: unit) {
                    Text("Mandarin equivalent · \(mandarin.status.rawValue)").font(.caption.bold())
                    if model.settings.showMandarinText { ReferenceText(value: mandarin.text).accessibilityIdentifier("selection.mandarin") }
                    if model.settings.showPinyin { ReferenceText(value: mandarin.pinyin).accessibilityIdentifier("selection.pinyin") }
                } else {
                    Text("No saved Mandarin equivalent for this exact range. Component references are available below when saved.").font(.callout)
                }
            }
            if model.settings.showHokkien {
                HokkienReferenceView(reference: HokkienLookup.effective(selected.cachedSpan(in: unit)?.hokkien, for: selected.surface(in: unit) ?? ""))
            }
            DisclosureGroup("Component meanings") {
                ForEach(Array(selected.start..<selected.end), id: \.self) { index in
                    let token = unit.tokens[index]
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(token.text) · \(token.gloss)")
                        if model.settings.showMandarin,
                           let ref = MandarinLookup.reference(for: TokenSelection(start: index, end: index + 1), in: unit) {
                            if model.settings.showMandarinText { ReferenceText(value: ref.text) }
                            if model.settings.showPinyin { ReferenceText(value: ref.pinyin) }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            ListeningControls(text: surface, identifier: "selection." + unit.id + "." + surface, title: "Listen to selection", speaker: speaker)
            Text("For an isolated character, also listen to its sentence to hear the pronunciation in context.").font(.caption)
            Button("Create lesson from selection", systemImage: "plus.rectangle.on.rectangle") { create = true }
                .disabled(surface.isEmpty || surface.count > 60).accessibilityIdentifier("selection.create")
            if surface.count > 60 { Text("Select up to 60 characters for a lesson seed.").font(.caption) }
        }.padding().background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
            .sheet(isPresented: $create) { CreateLessonView(seed: surface, topic: "Practise " + surface) }
    }
}
