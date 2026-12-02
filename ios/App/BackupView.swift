import SwiftUI
import UniformTypeIdentifiers
import CantoCore

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents, data.count <= LibraryBackup.maximumBytes else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct BackupView: View {
    @EnvironmentObject private var model: AppModel
    @State private var exportDocument: BackupDocument?
    @State private var exporting = false
    @State private var importing = false
    @State private var preview: BackupPreview?
    @State private var confirmRestore = false
    @State private var message: String?
    var body: some View {
        Form {
            Section("Keep a copy in Files") {
                Text("Back up lessons, names, progress, display settings, and exposure history. Service credentials, cached audio and on-demand character lookups are excluded. Local Cantonese audio can be rendered again without API credits; new cloud character lookups may use credits.")
                Button("Export backup", systemImage: "square.and.arrow.up") {
                    do { exportDocument = BackupDocument(data: try model.backupData()); exporting = true }
                    catch { message = error.localizedDescription }
                }.accessibilityIdentifier("backup.export")
            }
            Section("Restore from Files") {
                Text("The backup is checked before anything changes. Unrelated lessons are kept. Conflicting lesson content stops the restore.")
                Button("Choose backup", systemImage: "square.and.arrow.down") { importing = true }.accessibilityIdentifier("backup.import")
            }
            if let message { Section { Text(message).accessibilityIdentifier("backup.message") } }
        }
        .navigationTitle("Backup and restore")
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .json, defaultFilename: "CantoLearning-backup") { result in
            switch result { case .success: message = "Backup exported."; case .failure(let error): message = error.localizedDescription }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let granted = url.startAccessingSecurityScopedResource()
                defer { if granted { url.stopAccessingSecurityScopedResource() } }
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= LibraryBackup.maximumBytes else { throw LessonValidationError(message: "Backup exceeds the size limit.") }
                let candidate = try LibraryBackup.inspect(Data(contentsOf: url))
                if let state = model.state { _ = try LibraryBackup.merge(candidate, into: state) }
                preview = candidate; confirmRestore = true
            } catch { message = "Restore not applied. \(error.localizedDescription)" }
        }
        .alert("Restore this backup?", isPresented: $confirmRestore) {
            Button("Cancel", role: .cancel) { preview = nil }
            Button("Restore") {
                do {
                    if let preview { try model.restore(preview); message = "Backup restored. Other lessons were kept." }
                } catch { message = "Restore not applied. \(error.localizedDescription)" }
                preview = nil
            }
        } message: {
            if let preview {
                Text("\(preview.state.lessons.count) lessons · \(preview.createdAt.formatted(date: .abbreviated, time: .shortened)). Names, progress and display settings will return to this backup. Higher exposure counts already on this iPad are preserved.")
            }
        }
    }
}
