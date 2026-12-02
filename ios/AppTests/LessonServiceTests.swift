import Foundation
import XCTest
import CantoCore
@testable import CantoLearning

private final class ServiceProtocol: URLProtocol {
    static var respond: ((URLRequest) throws -> (Int, String, Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (status, type, data) = try Self.respond!(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": type])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}

final class LessonServiceTests: XCTestCase {
    func testCharacterReplyDecodesSeparatelyFromLessonAndRejectsWrongOccurrence() async throws {
        ServiceProtocol.respond = { _ in (200, "application/json", Data("""
        {"status":"completed","lookup":{"character":"六","english":"six","explanation":"Numeral in six o'clock.","mandarin":{"text":"六","pinyin":"liù","status":"draft"},"source":"AI contextual draft"}}
        """.utf8)) }
        let reply = try await service().request("api/lessons/test-request")
        XCTAssertNil(reply.lesson)
        let meaning = try XCTUnwrap(reply.lookup)
        try meaning.validate(character: "六")
        XCTAssertThrowsError(try meaning.validate(character: "七"))
    }
    private func service() throws -> LessonService {
        let data = Data("""
        {"version":1,"url":"https://example.test","siteToken":"test-site-012345678901234567890123456789","appToken":"test-app-012345678901234567890123456789"}
        """.utf8)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ServiceProtocol.self]
        return LessonService(connection: try JSONDecoder().decode(ServiceConnection.self, from: data), configuration: config)
    }
    override func tearDown() { ServiceProtocol.respond = nil; super.tearDown() }
    func testAuthenticatedRequestDecodesWithoutProviderKey() async throws {
        ServiceProtocol.respond = { request in
            XCTAssertEqual(request.url?.path, "/api/status")
            XCTAssertTrue(request.value(forHTTPHeaderField: "OAI-Sites-Authorization")?.hasPrefix("Bearer test-site-") == true)
            XCTAssertTrue(request.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Bearer test-app-") == true)
            return (200, "application/json", Data("{\"status\":\"ready\",\"reservedUSD\":0.35}".utf8))
        }
        let result = try await service().request("api/status")
        XCTAssertEqual(result.status, "ready")
        XCTAssertEqual(result.reservedUSD, 0.35)
    }
    func testUnauthorizedHTMLAndOfflineFailuresDoNotBecomeLessons() async throws {
        let client = try service()
        ServiceProtocol.respond = { _ in (401, "text/html", Data("Sign in".utf8)) }
        do { _ = try await client.request("api/status"); XCTFail("Expected rejected content type") }
        catch { XCTAssertTrue(error.localizedDescription.contains("access failed")) }
        ServiceProtocol.respond = { _ in throw URLError(.notConnectedToInternet) }
        do { _ = try await client.request("api/status"); XCTFail("Expected offline failure") }
        catch { XCTAssertEqual((error as? URLError)?.code, .notConnectedToInternet) }
    }
    func testServerBudgetErrorAndMalformedJSONAreRejected() async throws {
        let client = try service()
        ServiceProtocol.respond = { _ in (429, "application/json", Data("{\"status\":\"failed\",\"message\":\"Budget reserved\"}".utf8)) }
        do { _ = try await client.request("api/lessons"); XCTFail("Expected budget error") }
        catch { XCTAssertEqual(error.localizedDescription, "Budget reserved") }
        ServiceProtocol.respond = { _ in (200, "application/json", Data("{}".utf8)) }
        do { _ = try await client.request("api/status"); XCTFail("Expected malformed response") }
        catch { XCTAssertTrue(error is DecodingError) }
    }
}
