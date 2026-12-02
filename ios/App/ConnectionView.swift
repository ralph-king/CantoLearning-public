import SwiftUI
import UniformTypeIdentifiers
import CantoCore

struct ConnectionView: View {
    @State private var importing = false
    @State private var origin: String?
    @State private var message: String?
    @State private var checking = false
    var body: some View {
        Form {
            Section("Private lesson service") {
                Text(origin ?? "No service connected")
                Text("Import the private connection file supplied with your app setup. Access is stored in this iPad's Keychain and excluded from backups. The OpenAI provider key stays on the server.").font(.caption)
                Button("Import connection file") { importing = true }.accessibilityIdentifier("connection.import")
                Button("Check connection") {
                    checking = true
                    Task {
                        defer { checking = false }
                        do {
                            guard let connection = try ConnectionStore.load() else { throw LessonValidationError(message: "Import a connection file first.") }
                            let reply = try await LessonService(connection: connection).request("api/status")
                            message = reply.message ?? "Connected."
                        } catch { message = error.localizedDescription }
                    }
                }.disabled(checking || origin == nil)
                if checking { ProgressView() }
            }
            if let message { Section { Text(message) } }
        }.navigationTitle("Lesson service")
            .task { do { origin = try ConnectionStore.load()?.url } catch { message = error.localizedDescription } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get()
                    let granted = url.startAccessingSecurityScopedResource()
                    defer { if granted { url.stopAccessingSecurityScopedResource() } }
                    let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                    guard size <= 16_384 else { throw LessonValidationError(message: "This is not a valid connection file.") }
                    let connection = try JSONDecoder().decode(ServiceConnection.self, from: Data(contentsOf: url))
                    try ConnectionStore.save(connection)
                    origin = connection.url; message = "Connection saved. Keep this file private; it grants access to your lesson service."
                } catch { message = error.localizedDescription }
            }
    }
}
