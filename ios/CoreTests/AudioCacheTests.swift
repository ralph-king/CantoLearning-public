import Foundation
import XCTest
@testable import CantoCore

final class AudioCacheTests: XCTestCase {
    private func identity() -> AudioIdentity {
        AudioIdentity(text: "食飯", provider: "test", model: "v1", voice: "a", instructionVersion: "1", format: "wav", sampleRate: 24000, channels: 1)
    }
    func testIdentityExcludesRateAndIncludesEveryGenerationInput() throws {
        let original = identity()
        let key = try original.cacheKey()
        XCTAssertEqual(key.count, 64)
        // Independently calculated with Node SHA-256 over sorted UTF-8 JSON.
        XCTAssertEqual(key, "ed290b7a1dfdf19df2c2afbba3370437e423e94d5e5659d9b3ebffcfafdd052c")
        let encoded = try JSONEncoder().encode(original)
        XCTAssertFalse(String(decoding: encoded, as: UTF8.self).contains("rate"))
        let mutations: [(inout AudioIdentity) -> Void] = [
            { $0.text += "。" }, { $0.provider = "other" }, { $0.model = "v2" },
            { $0.voice = "b" }, { $0.instructionVersion = "2" }, { $0.format = "m4a" },
            { $0.sampleRate = 48000 }, { $0.channels = 2 }
        ]
        for mutation in mutations {
            var changed = original; mutation(&changed)
            XCTAssertNotEqual(try changed.cacheKey(), key)
        }
        var changed = original; changed.locale = "zh-CN"
        XCTAssertThrowsError(try changed.cacheKey())
        changed = original; changed.format = "../wav"
        XCTAssertThrowsError(try changed.cacheKey())
    }
    func testCanonicalUnicodeNormalizationOnly() throws {
        var a = identity(), b = identity()
        a.text = "食飯 é"; b.text = "食飯 e\u{301}"
        XCTAssertEqual(try a.cacheKey(), try b.cacheKey())
        b.text = " 食飯 é"
        XCTAssertNotEqual(try a.cacheKey(), try b.cacheKey())
    }
    func testCacheReopensAndConcurrentStoresDeduplicate() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = AudioFileCache(directory: directory)
        let id = identity()
        let absent = try await cache.existing(id)
        XCTAssertNil(absent)
        // Storage-unit-test bytes only, not playable audio or a language reference.
        let bytes = Data([1, 2, 3])
        async let first = cache.storeValidatedAudio(bytes, for: id)
        async let second = cache.storeValidatedAudio(bytes, for: id)
        let (a, b) = try await (first, second)
        XCTAssertEqual(a, b)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path).count, 1)
        let reopened = try await AudioFileCache(directory: directory).existing(id)
        XCTAssertEqual(reopened, a)
        XCTAssertEqual(try Data(contentsOf: a), bytes)
        do { _ = try await cache.storeValidatedAudio(Data(), for: id); XCTFail("Empty data accepted") } catch {}
    }
}
