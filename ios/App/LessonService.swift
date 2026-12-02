import Foundation
import Security
import CantoCore

enum ConnectionStore {
    private static let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.ralph.cantolearning.lesson-service", kSecAttrAccount as String: "connection-v1"]
    static func load() throws -> ServiceConnection? {
        var q = query; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw LessonValidationError(message: "Could not read the service connection from Keychain.") }
        let connection = try JSONDecoder().decode(ServiceConnection.self, from: data)
        _ = try connection.validatedURL()
        return connection
    }
    static func save(_ connection: ServiceConnection) throws {
        _ = try connection.validatedURL()
        let data = try JSONEncoder().encode(connection)
        let changes: [String: Any] = [kSecValueData as String: data, kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let result = SecItemUpdate(query as CFDictionary, changes as CFDictionary)
        if result == errSecItemNotFound {
            var item = query; changes.forEach { item[$0.key] = $0.value }
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw LessonValidationError(message: "Could not save the service connection.") }
        } else if result != errSecSuccess { throw LessonValidationError(message: "Could not update the service connection.") }
    }
}

/// Do not forward app credentials to a redirect target.
private final class NoRedirects: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}

struct LessonService {
    let connection: ServiceConnection
    var configuration: URLSessionConfiguration = .ephemeral
    func request(_ path: String, method: String = "GET", body: Data? = nil) async throws -> GenerationReply {
        let base = try connection.validatedURL()
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.httpMethod = method; request.httpBody = body; request.timeoutInterval = 60
        request.setValue("Bearer \(connection.siteToken)", forHTTPHeaderField: "OAI-Sites-Authorization")
        request.setValue("Bearer \(connection.appToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let session = URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        // Bound data while streaming instead of trusting a response's Content-Length.
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else { throw LessonValidationError(message: "The service returned an invalid response.") }
        guard http.value(forHTTPHeaderField: "Content-Type")?.contains("application/json") == true else {
            throw LessonValidationError(message: "Service access failed. Re-import the private connection file.")
        }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 3_000_000 else { throw LessonValidationError(message: "Service response is too large.") }
            data.append(byte)
        }
        let reply = try JSONDecoder().decode(GenerationReply.self, from: data)
        guard (200...299).contains(http.statusCode) else {
            throw LessonValidationError(message: reply.message ?? "Service request failed (\(http.statusCode)). Existing lessons are safe.")
        }
        if let lesson = reply.lesson { try LessonValidator.validate(lesson) }
        return reply
    }
}

@MainActor final class GenerationModel: ObservableObject {
    @Published var busy = false
    @Published var message: String?
    @Published var generated: Lesson?
    @Published var pending: LessonRequest?
    @Published var budgetMessage: String?
    private var observation: Task<Void, Never>?
    private struct Pending: Codable { var request: LessonRequest; var origin: String }
    private var pendingOrigin: String?
    private let pendingURL = URL.applicationSupportDirectory.appendingPathComponent("CantoLearning/pending-generation-v1.json")
    init() {
        if let data = try? Data(contentsOf: pendingURL), let value = try? JSONDecoder().decode(Pending.self, from: data),
           (try? value.request.validate()) != nil { pending = value.request; pendingOrigin = value.origin }
    }
    func run(_ newRequest: LessonRequest? = nil) {
        guard !busy else { return }
        busy = true
        observation = Task {
            defer { busy = false }
            do {
                guard let connection = try ConnectionStore.load() else { throw LessonValidationError(message: "Import your service connection in Settings first.") }
                guard let request = newRequest ?? pending else { return }
                try request.validate()
                if newRequest == nil, pendingOrigin != connection.url { throw LessonValidationError(message: "Reconnect to the original service to resume this request.") }
                try FileManager.default.createDirectory(at: pendingURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(Pending(request: request, origin: connection.url)).write(to: pendingURL, options: .atomic)
                pending = request; pendingOrigin = connection.url; generated = nil
                message = "Creating the full lesson. You can leave this screen and resume the same request later."
                let service = LessonService(connection: connection)
                var reply = try await service.request("api/lessons", method: "POST", body: JSONEncoder().encode(request))
                for _ in 0..<200 {
                    try Task.checkCancellation()
                    if let lesson = reply.lesson { generated = lesson; message = "Lesson ready. Review its title, then save it for offline study."; return }
                    if ["failed", "cancelled"].contains(reply.status) { throw LessonValidationError(message: reply.message ?? "Generation did not complete. Start a new attempt only if you want another paid request.") }
                    try await Task.sleep(for: .seconds(3))
                    reply = try await service.request("api/lessons/\(request.requestID)")
                }
                message = "The request is still pending. Use Resume request to check it without starting another generation."
            } catch is CancellationError { message = "Observation paused. Your request can be resumed." }
            catch { message = error.localizedDescription }
        }
    }
    func checkBudget() async {
        do {
            guard let connection = try ConnectionStore.load() else { budgetMessage = "Import your private service connection in Settings before generating."; return }
            budgetMessage = try await LessonService(connection: connection).request("api/status").message
        } catch { budgetMessage = "Budget check unavailable. Generation remains subject to the service limit." }
    }
    func pauseObservation() { observation?.cancel() }
    func cancelGeneration() {
        let previous = observation
        previous?.cancel()
        guard let pending else { return }
        observation = Task {
            await previous?.value
            busy = true; defer { busy = false }
            do {
                guard let connection = try ConnectionStore.load(), connection.url == pendingOrigin else { throw LessonValidationError(message: "Reconnect to the original service to cancel.") }
                let reply = try await LessonService(connection: connection).request("api/lessons/\(pending.requestID)/cancel", method: "POST")
                message = reply.message ?? "Cancellation requested. Work already performed may still be billed."
            } catch { message = "Cancellation could not be confirmed. \(error.localizedDescription)" }
        }
    }
    func clearPending() throws {
        if FileManager.default.fileExists(atPath: pendingURL.path) { try FileManager.default.removeItem(at: pendingURL) }
        pending = nil; pendingOrigin = nil; generated = nil
    }
}
