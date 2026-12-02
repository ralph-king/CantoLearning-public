import SwiftUI
import CantoCore

struct CreateLessonView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var generation = GenerationModel()
    @State private var mode = LessonMode.paragraph
    @State private var topic = ""
    @State private var seed = ""
    @State private var difficulty = "Beginner"
    @State private var hokkien = true
    @State private var reuse = true
    @State private var title = ""
    @State private var saveMessage: String?
    @State private var startAgain = false
    init(seed: String = "", topic: String = "") {
        _seed = State(initialValue: seed)
        _topic = State(initialValue: topic)
    }
    var body: some View {
        NavigationStack {
            Form {
                if generation.pending == nil {
                    Section("Your next lesson") {
                        Picker("Mode", selection: $mode) {
                            Text("Paragraph Builder").tag(LessonMode.paragraph)
                            Text("Dialogue Builder").tag(LessonMode.dialogue)
                        }
                        TextField("Topic, e.g. ordering breakfast", text: $topic).accessibilityIdentifier("create.topic")
                        TextField("Seed word or phrase (optional)", text: $seed).accessibilityIdentifier("create.seed")
                        Picker("Difficulty", selection: $difficulty) { ForEach(["Beginner", "Intermediate", "Advanced"], id: \.self) { Text($0).tag($0) } }
                        Toggle("Reuse recent expressions", isOn: $reuse)
                        Toggle("Try Hokkien text references", isOn: $hokkien)
                        Text("Hokkien references are experimental drafts. Philippine Hokkien is preferred; any general Southern Min fallback is labeled. POJ is used until Lannang spelling can be validated.").font(.caption)
                    }.disabled(generation.busy)
                    Section {
                        Text("Generate sends your topic, seed, difficulty and up to five recent expressions to your private service and OpenAI. It creates one complete lesson and uses API credit. OpenAI temporarily retains background request data so generation can resume. Saved lessons and ordinary highlighting work offline.").font(.caption)
                        if let budget = generation.budgetMessage { Text(budget).font(.caption) }
                        Button("Generate lesson") {
                            let expressions = reuse ? Array((model.state?.exposures ?? [:]).sorted { $0.value.lastSeen > $1.value.lastSeen }.prefix(5).compactMap { item in model.state?.lessons.flatMap(\.learningPoints).first { $0.id == item.key }?.expression }) : []
                            generation.run(LessonRequest(mode: mode, topic: topic, difficulty: difficulty, seed: seed, includeHokkien: hokkien, reviewExpressions: expressions))
                        }.disabled(topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || generation.busy)
                            .accessibilityIdentifier("create.generate")
                    }
                }
                if let pending = generation.pending {
                    Section("Current request") {
                        Text("\(pending.topic) · \(pending.difficulty)")
                        if generation.busy { ProgressView("Preparing your lesson…") }
                        if generation.generated == nil {
                            Button("Resume request") { generation.run() }.disabled(generation.busy)
                            Button("Cancel generation", role: .destructive) { generation.cancelGeneration() }.disabled(!generation.busy && generation.message == nil)
                            Button("Start another lesson") { startAgain = true }.disabled(generation.busy)
                        }
                    }
                }
                if let message = generation.message { Section { Text(message).accessibilityIdentifier("create.status") } }
                if let lesson = generation.generated {
                    Section("Save for offline learning") {
                        TextField("Lesson name", text: $title)
                        Text("\(lesson.stages.count) stages · \(lesson.mode == .paragraph ? "one final paragraph" : "20 alternating dialogue turns")")
                        Text("AI-generated language draft. Structural checks passed; fluent-speaker review is still needed.").font(.caption)
                        Button("Save lesson") {
                            do {
                                try model.add(lesson)
                                try model.rename(lesson, to: title.isEmpty ? lesson.title : title)
                                try generation.clearPending()
                                dismiss()
                            } catch { saveMessage = "Could not finish saving. The generated lesson is retained for retry. \(error.localizedDescription)" }
                        }.accessibilityIdentifier("create.save")
                    }
                }
                if let saveMessage { Text(saveMessage) }
            }.navigationTitle("Create a lesson")
                .toolbar { Button("Close") { generation.pauseObservation(); dismiss() } }
                .onChange(of: generation.generated?.id) { _, _ in title = generation.generated?.title ?? "" }
                .onDisappear { generation.pauseObservation() }
                .task { await generation.checkBudget() }
                .alert("Start another request?", isPresented: $startAgain) {
                    Button("Keep current request", role: .cancel) {}
                    Button("Start another") {
                        do { try generation.clearPending() }
                        catch { saveMessage = error.localizedDescription }
                    }
                } message: { Text("This forgets the current request on this iPad. It does not cancel server work. Cancel an unfinished generation first. Generating again can use additional API credit.") }
        }
    }
}
