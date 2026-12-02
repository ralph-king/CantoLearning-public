import SwiftUI
import CantoCore

struct HokkienReferenceView: View {
    @EnvironmentObject private var model: AppModel
    let reference: HokkienReference
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Hokkien · \(reference.status.rawValue)").font(.caption.bold())
            if reference.status != .unavailable {
                Text("\(reference.dialect ?? "Unassigned dialect") · \(reference.orthography ?? "Unassigned spelling system")").font(.caption)
                if model.settings.showHokkienText, let text = reference.text { ReferenceText(value: text) }
                if model.settings.showHokkienRomanization, let text = reference.romanization {
                    ReferenceText(value: text).accessibilityIdentifier("hokkien.romanization")
                }
            }
            Text(reference.notes).font(.caption).foregroundStyle(.secondary)
            ForEach(Array(reference.sources.enumerated()), id: \.offset) { _, source in
                if let url = URL(string: source), url.scheme == "https" { Link("Reference source", destination: url).font(.caption) }
            }
        }.font(.callout).frame(maxWidth: .infinity, alignment: .leading)
    }
}
