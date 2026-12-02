import SwiftUI
import CantoCore

struct LibraryView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showSettings = false
    @State private var showCreate = false
    @State private var search = ""
    @State private var renaming: Lesson?
    @State private var newName = ""
    @State private var renameError: String?
    var body: some View {
        NavigationStack {
            Group {
                if let state = model.state {
                    List {
                        Section {
                            Label("Saved lessons · available offline", systemImage: "internaldrive")
                            Text("Cantonese first. Explore, repeat and move on at your own pace.")
                            Text("Language samples are drafts awaiting fluent-speaker review.").font(.caption).foregroundStyle(.secondary)
                        }
                        Section("Choose a lesson") {
                            ForEach(state.lessons.filter { search.isEmpty || state.title(for: $0).localizedCaseInsensitiveContains(search) || $0.topic.localizedCaseInsensitiveContains(search) }) { lesson in
                                NavigationLink(value: lesson.id) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(lesson.mode == .paragraph ? "Paragraph Builder" : "Dialogue Builder").font(.headline)
                                        Text(state.title(for: lesson))
                                        Text("\(lesson.topic) · \(lesson.difficulty)").font(.caption)
                                        Text("Resume stage \((state.stageByLesson[lesson.id] ?? 0) + 1) of \(lesson.stages.count)").font(.caption).foregroundStyle(.secondary)
                                    }.padding(.vertical, 8)
                                }.accessibilityIdentifier(lesson.metadata.promptVersion == "fixture-1" ? "lesson.\(lesson.mode.rawValue)" : "lesson.\(lesson.id)")
                                    .contextMenu { Button("Rename lesson") { renaming = lesson; newName = state.title(for: lesson) } }
                            }
                        }
                        Section("Exposure history") {
                            if state.exposures.isEmpty { Text("Visit a stage to begin tracking exposure. No mastery score is inferred.").foregroundStyle(.secondary) }
                            ForEach(state.exposures.keys.sorted(), id: \.self) { id in
                                if let lesson = state.lessons.first(where: { lesson in lesson.learningPoints.contains(where: { $0.id == id && lesson.context(for: $0) != nil }) }) ?? state.lessons.first(where: { $0.learningPoints.contains(where: { $0.id == id }) }),
                                   let point = lesson.learningPoints.first(where: { $0.id == id }), let exposure = state.exposures[id] {
                                    ExposureRow(lesson: lesson, point: point, exposure: exposure)
                                }
                            }
                        }
                    }
                    .navigationDestination(for: String.self) { id in
                        if let lesson = model.state?.lessons.first(where: { $0.id == id }) {
                            LessonView(lesson: lesson, initialStage: model.state?.stageByLesson[id] ?? 0)
                        }
                    }
                } else if let error = model.loadError {
                    ContentUnavailableView {
                        Label("Library unavailable", systemImage: "exclamationmark.triangle")
                    } description: { Text(error) } actions: { Button("Retry") { model.loadIfNeeded() } }
                } else { ProgressView("Opening local library…") }
            }
            .navigationTitle("CantoLearning")
            .toolbar {
                Button("Create lesson", systemImage: "plus") { showCreate = true }.disabled(model.state == nil).accessibilityIdentifier("library.create")
                Button("Settings", systemImage: "gearshape") { showSettings = true }.disabled(model.state == nil)
            }
            .searchable(text: $search, prompt: "Find a lesson or topic")
            .safeAreaInset(edge: .bottom) { SaveFailureView() }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showCreate) { CreateLessonView() }
            .alert("Rename lesson", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("Name", text: $newName)
                Button("Cancel", role: .cancel) { renaming = nil }
                Button("Save") {
                    do { if let lesson = renaming { try model.rename(lesson, to: newName) } }
                    catch { renameError = error.localizedDescription }
                    renaming = nil
                }
            }
            .alert("Could not rename lesson", isPresented: Binding(get: { renameError != nil }, set: { if !$0 { renameError = nil } })) {
                Button("OK") { renameError = nil }
            } message: { Text(renameError ?? "") }
        }
    }
}

struct SaveFailureView: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        if let error = model.saveError {
            VStack(alignment: .leading) {
                Label(error, systemImage: "exclamationmark.triangle")
                Button("Retry saving") { model.retrySave() }
            }.font(.callout).padding().frame(maxWidth: .infinity, alignment: .leading).background(.regularMaterial)
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    private func flag(_ path: WritableKeyPath<DisplaySettings, Bool>) -> Binding<Bool> {
        Binding(get: { model.settings[keyPath: path] }, set: { value in model.updateSettings { $0[keyPath: path] = value } })
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Cantonese") { Toggle("Show Jyutping", isOn: flag(\.showJyutping)) }
                Section("Mandarin · text reference only") {
                    Toggle("Show Mandarin panel", isOn: flag(\.showMandarin))
                    Toggle("Show simplified characters", isOn: flag(\.showMandarinText))
                    Toggle("Show Pinyin", isOn: flag(\.showPinyin))
                }
                Section("Hokkien · text reference only") {
                    Toggle("Show Hokkien panel", isOn: flag(\.showHokkien))
                    Toggle("Show characters when available", isOn: flag(\.showHokkienText))
                    Toggle("Show romanization when available", isOn: flag(\.showHokkienRomanization))
                }
                Section("Cantonese playback speed") {
                    Picker("Speed", selection: Binding(get: { model.settings.playbackRate }, set: { value in model.updateSettings { $0.playbackRate = value } })) {
                        ForEach([0.5, 0.75, 1.0, 1.25, 1.5], id: \.self) { rate in Text("\(rate.formatted())×").tag(rate) }
                    }
                    Text("Listening uses an installed Apple Hong Kong Cantonese voice. Audio is saved locally; replay and speed changes use the same file with no API calls. Voice quality needs your review.").font(.caption)
                    NavigationLink("Cantonese voice and diagnostics") { VoiceDiagnosticsView() }.accessibilityIdentifier("settings.voices")
                }
                Section("Privacy and storage") {
                    NavigationLink("Backup and restore") { BackupView() }.accessibilityIdentifier("settings.backup")
                    NavigationLink("Lesson service") { ConnectionView() }.accessibilityIdentifier("settings.connection")
                    Text("Saved lessons, progress and settings stay on this iPad. Generation sends only the inputs shown on its screen to your private service and OpenAI. Practice recordings stay on this iPad and are discarded on closing unless you choose Keep. Recordings are excluded from lesson and iCloud backups. Transcript checks require on-device Cantonese recognition; there is no cloud fallback.").font(.caption)
                    Text("Export a backup before changing devices or reinstalling. Keep the same app identity for ordinary updates.").font(.caption)
                }
                SaveFailureView()
            }.navigationTitle("Settings").toolbar { Button("Done") { dismiss() } }
        }
    }
}
