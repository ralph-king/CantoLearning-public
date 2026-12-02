import SwiftUI
import CantoCore

struct LessonView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var listening: CantoneseListening
    let lesson: Lesson
    @State private var stageIndex: Int
    init(lesson: Lesson, initialStage: Int) {
        self.lesson = lesson
        _stageIndex = State(initialValue: min(max(initialStage, 0), lesson.stages.count - 1))
    }
    private var stage: LessonStage { lesson.stages[stageIndex] }
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Stage \(stageIndex + 1) of \(lesson.stages.count)").font(.subheadline).accessibilityIdentifier("stage.progress")
                        Text(stage.title).font(.title2.bold())
                        ProgressView(value: Double(stageIndex + 1), total: Double(lesson.stages.count))
                        Text("Draft lesson · no score required to continue").font(.caption).foregroundStyle(.secondary)
                    }.id("top")
                    DisclosureGroup("New in this stage") {
                        ForEach(lesson.learningPoints.filter { stage.newLearningPointIDs.contains($0.id) }) { point in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("New · \(point.expression)").font(.headline)
                                Text(point.meaning)
                                Text(point.explanation).font(.caption)
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Listening · Apple Hong Kong Cantonese").font(.headline)
                        Text("On-device voice; pronunciation quality needs your review. Audio is saved on this iPad. No API credits or microphone access.").font(.caption).foregroundStyle(.secondary)
                        if lesson.units(in: stage).count > 1 {
                            ListeningControls(text: lesson.units(in: stage).map(\.text).joined(separator: "\n"), identifier: stage.id, title: "Listen to the whole stage", segments: lesson.units(in: stage).map { ($0.text, lesson.voiceSlot(for: $0)) })
                        }
                    }
                    ForEach(lesson.units(in: stage)) { unit in
                        UnitCard(unit: unit, newPointIDs: stage.newLearningPointIDs, speaker: lesson.voiceSlot(for: unit)).id("\(stage.id).\(unit.id)")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Practice is optional. Local transcript checks are experimental and do not grade tones.")
                    }.font(.callout).foregroundStyle(.secondary)
                    if stageIndex == lesson.stages.count - 1 {
                        Label(lesson.mode == .paragraph ? "Complete: one paragraph. Revisit any stage." : "Complete: all 20 turns, 10 per speaker. Revisit any stage.", systemImage: "checkmark.circle")
                            .accessibilityIdentifier("lesson.complete")
                    }
                }.padding().frame(maxWidth: 1100).frame(maxWidth: .infinity)
            }
            .onChange(of: stageIndex) { _, _ in listening.cancel(); proxy.scrollTo("top", anchor: .top) }
            .onDisappear { listening.cancel() }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                  SaveFailureView()
                  HStack {
                    Button("Previous", systemImage: "chevron.left") { stageIndex -= 1 }.disabled(stageIndex == 0)
                    Spacer()
                    Menu("Jump to stage") {
                        ForEach(lesson.stages.indices, id: \.self) { index in Button("\(index + 1). \(lesson.stages[index].title)") { stageIndex = index } }
                    }
                    Spacer()
                    Button("Next", systemImage: "chevron.right") { stageIndex += 1 }.disabled(stageIndex == lesson.stages.count - 1).accessibilityIdentifier("stage.next")
                  }.buttonStyle(.bordered).padding()
                }.background(.regularMaterial)
            }
        }.navigationTitle(lesson.mode == .paragraph ? "Paragraph Builder" : "Dialogue Builder")
            .navigationBarTitleDisplayMode(.inline)
            .task(id: stage.id) { model.visit(lesson, stage: stageIndex) }
    }
}

struct UnitCard: View {
    @EnvironmentObject private var model: AppModel
    let unit: ContentUnit
    let newPointIDs: [String]
    var speaker: String? = nil
    @State private var selection: TokenSelection?
    @State private var practice = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let speaker = unit.speakerID { Label("Speaker \(speaker)", systemImage: "person.crop.circle").font(.headline) }
            SelectableCantoneseText(unit: unit, newPointIDs: newPointIDs, selection: $selection)
            HStack {
                Spacer()
                Button("Clear selection", systemImage: "xmark.circle") { selection = nil }
                    .disabled(selection == nil).accessibilityIdentifier("clear.\(unit.id)")
            }.font(.callout)
            if model.settings.showJyutping { ReferenceText(value: ReadingFormatter.jyutping(unit.tokens)).foregroundStyle(.secondary).textSelection(.enabled).accessibilityIdentifier("reading.\(unit.id)") }
            Text(unit.english).textSelection(.enabled)
            ListeningControls(text: unit.text, identifier: unit.id, speaker: speaker)
            Button("Record and practise", systemImage: "mic") { practice = true }.accessibilityIdentifier("practice.\(unit.id)")
            Text("Tap a Cantonese word, then drag the selection handles to include a phrase. You can also touch and hold to select text. Bold marks new material; underline marks the words used for your contextual meaning.").font(.caption).foregroundStyle(.secondary)
            Menu("Choose a phrase") {
                ForEach(unit.spans.filter { $0.end - $0.start > 1 }) { span in
                    Button(span.text) { selection = TokenSelection(start: span.start, end: span.end) }
                }
            }.accessibilityIdentifier("phrases.\(unit.id)")
            if let selection {
                SelectionDetailsView(unit: unit, selected: selection, speaker: speaker)
                ViewThatFits(in: .horizontal) {
                    HStack { rangeControls(selection) }
                    VStack(alignment: .leading) { rangeControls(selection) }
                }.buttonStyle(.bordered).font(.callout)
            }
            ReferenceView(mandarin: unit.mandarin, hokkien: HokkienLookup.effective(unit.hokkien, for: unit.text))
        }.padding().background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
            .sheet(isPresented: $practice) { PracticeView(text: unit.text, reading: ReadingFormatter.jyutping(unit.tokens), identifier: unit.id, speaker: speaker) }
    }

    @ViewBuilder private func rangeControls(_ s: TokenSelection) -> some View {
        let lower = s.characters?.lowerBound ?? unit.tokens.prefix(s.start).reduce(0) { $0 + $1.text.count }
        let upper = s.characters?.upperBound ?? unit.tokens.prefix(s.end).reduce(0) { $0 + $1.text.count }
        let characters = lower..<upper
        Menu("Adjust characters") {
            Button("Add previous character") { selectCharacters((characters.lowerBound - 1)..<characters.upperBound) }.disabled(characters.lowerBound == 0)
            Button("Add next character") { selectCharacters(characters.lowerBound..<(characters.upperBound + 1)) }.disabled(characters.upperBound == unit.text.count)
            Button("Remove first character") { selectCharacters((characters.lowerBound + 1)..<characters.upperBound) }.disabled(characters.count <= 1)
            Button("Remove last character") { selectCharacters(characters.lowerBound..<(characters.upperBound - 1)) }.disabled(characters.count <= 1)
        }
        if s.characters == nil {
        Button("Add previous") { selection = TokenSelection(start: s.start - 1, end: s.end) }.disabled(s.start == 0)
        Button("Add next") { selection = TokenSelection(start: s.start, end: s.end + 1) }.disabled(s.end == unit.tokens.count)
        Button("Remove first") { selection = TokenSelection(start: s.start + 1, end: s.end) }.disabled(s.end - s.start <= 1)
        Button("Remove last") { selection = TokenSelection(start: s.start, end: s.end - 1) }.disabled(s.end - s.start <= 1)
        }
    }
    private func selectCharacters(_ range: Range<Int>) {
        guard let map = TokenTextMap(unit: unit), !range.isEmpty, range.lowerBound >= 0, range.upperBound <= map.characterRanges.count else { return }
        let a = map.characterRanges[range.lowerBound].location
        let b = NSMaxRange(map.characterRanges[range.upperBound - 1])
        selection = map.unifiedSelection(covering: NSRange(location: a, length: b - a))
    }
}

struct ReferenceView: View {
    @EnvironmentObject private var model: AppModel
    let mandarin: MandarinReference
    let hokkien: HokkienReference
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.settings.showMandarin {
                DisclosureGroup("Mandarin reference · \(mandarin.status.rawValue)") {
                    VStack(alignment: .leading, spacing: 6) {
                        if model.settings.showMandarinText { ReferenceText(value: mandarin.text) }
                        if model.settings.showPinyin { ReferenceText(value: mandarin.pinyin).foregroundStyle(.secondary) }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8).textSelection(.enabled)
                }
            }
            if model.settings.showHokkien {
                DisclosureGroup("Hokkien reference · \(hokkien.status.rawValue)") {
                    HokkienReferenceView(reference: hokkien).padding(.top, 8)
                }
            }
        }.font(.subheadline)
    }
}
