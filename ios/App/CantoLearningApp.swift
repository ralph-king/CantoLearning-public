import SwiftUI
import CantoCore

@main
@MainActor
struct CantoLearningApp: App {
    @StateObject private var model = AppModel()
    @StateObject private var listening = CantoneseListening()
    var body: some Scene {
        WindowGroup {
            LibraryView().environmentObject(model).environmentObject(listening)
                .task { model.loadIfNeeded() }
                .onChange(of: model.settings.playbackRate) { _, rate in listening.setRate(rate) }
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var state: SavedState?
    @Published private(set) var loadError: String?
    @Published private(set) var saveError: String?
    private let provider: any LessonProviding
    private let store: any StateStoring
    let audioProvider: any CantoneseAudioProviding
    let assessmentProvider: any PronunciationAssessing

    init(provider: any LessonProviding = BundledLessonProvider(), store: (any StateStoring)? = nil,
         audioProvider: any CantoneseAudioProviding = UnavailableCantoneseAudioProvider(),
         assessmentProvider: any PronunciationAssessing = UnavailableAssessmentProvider()) {
        self.provider = provider
        self.store = store ?? FileStateStore(directory: URL.applicationSupportDirectory.appendingPathComponent("CantoLearning", isDirectory: true))
        self.audioProvider = audioProvider
        self.assessmentProvider = assessmentProvider
    }
    func loadIfNeeded() {
        guard state == nil else { return }
        do {
            if let saved = try store.load() { state = saved }
            else {
                let fresh = SavedState(lessons: try provider.loadLibrary().lessons)
                try store.save(fresh)
                state = fresh
            }
            loadError = nil
        } catch { loadError = "Could not open the library. Existing data has been retained. \(error.localizedDescription)" }
    }
    func visit(_ lesson: Lesson, stage: Int) {
        guard var next = state else { return }
        do { try next.visit(lessonID: lesson.id, stageIndex: stage); commit(next) }
        catch { saveError = error.localizedDescription }
    }
    func updateSettings(_ change: (inout DisplaySettings) -> Void) {
        guard var next = state else { return }
        change(&next.settings)
        commit(next)
    }
    func rename(_ lesson: Lesson, to title: String) throws {
        guard var next = state else { return }
        try next.rename(lessonID: lesson.id, title: title)
        try store.save(next)
        state = next; saveError = nil
    }
    func add(_ lesson: Lesson) throws {
        guard var next = state else { throw LessonValidationError(message: "Open the library first.") }
        try next.add(lesson)
        try store.save(next)
        state = next; saveError = nil
    }
    func backupData() throws -> Data {
        guard let state else { throw LessonValidationError(message: "Open the library first.") }
        return try LibraryBackup.export(state)
    }
    func restore(_ preview: BackupPreview) throws {
        guard let state else { throw LessonValidationError(message: "Open the library first.") }
        let next = try LibraryBackup.merge(preview, into: state)
        try store.save(next)
        self.state = next; saveError = nil
    }
    private func commit(_ next: SavedState) {
        state = next
        retrySave()
    }
    func retrySave() {
        guard let state else { return }
        do { try store.save(state); saveError = nil }
        catch { saveError = "Changes are only in memory. Saving failed; existing disk data is retained. \(error.localizedDescription)" }
    }
    var settings: DisplaySettings { state?.settings ?? DisplaySettings() }
}
