import SwiftUI
import CantoCore

struct ExposureRow: View {
    let lesson: Lesson
    let point: LearningPoint
    let exposure: Exposure
    var body: some View {
        let context = lesson.context(for: point)
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 12) {
                Text(point.explanation)
                if let (unit, selection) = context {
                    Text("From \(lesson.title)").font(.caption)
                    Text(unit.text).font(.title3)
                    Text(unit.english)
                    SelectionDetailsView(unit: unit, selected: selection, speaker: lesson.voiceSlot(for: unit))
                } else {
                    Text("No saved occurrence is linked to this expression. Its learning note is shown above.").font(.caption)
                }
            }.padding(.vertical, 8)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack { Text(point.expression).font(.title3.bold()).accessibilityIdentifier("exposure.\(point.id)"); Spacer(); Text("\(exposure.encounters) encounters").font(.caption) }
                if let (unit, selection) = context {
                    if selection.surface(in: unit) != point.expression { Text("Example: \(selection.surface(in: unit) ?? "")").font(.caption) }
                    ReferenceText(value: selection.displayReading(in: unit)).foregroundStyle(.secondary)
                }
                else { Text("Jyutping unavailable for this saved expression").font(.caption) }
                Text(point.meaning)
            }.padding(.vertical, 8)
        }
    }
}
