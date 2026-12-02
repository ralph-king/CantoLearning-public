import Foundation

public struct LessonRequest: Codable, Equatable, Sendable {
    public var requestID: String
    public var mode: LessonMode
    public var topic: String
    public var difficulty: String
    public var seed: String
    public var includeHokkien: Bool
    public var reviewExpressions: [String]
    public init(mode: LessonMode, topic: String, difficulty: String, seed: String, includeHokkien: Bool, reviewExpressions: [String] = [], requestID: String = UUID().uuidString.lowercased()) {
        self.requestID = requestID; self.mode = mode; self.topic = topic; self.difficulty = difficulty
        self.seed = seed; self.includeHokkien = includeHokkien; self.reviewExpressions = reviewExpressions
    }
    public func validate() throws {
        guard UUID(uuidString: requestID) != nil, !topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              topic.count <= 120, seed.count <= 60, ["Beginner", "Intermediate", "Advanced"].contains(difficulty),
              reviewExpressions.count <= 5, reviewExpressions.allSatisfy({ !$0.isEmpty && $0.count <= 60 }) else {
            throw LessonValidationError(message: "Check the topic, seed and difficulty before generating.")
        }
    }
}

public struct GenerationReply: Decodable, Sendable {
    public var status: String
    public var lesson: Lesson?
    public var message: String?
    public var reservedUSD: Double?
    public var lookup: CharacterMeaning?
}

public struct ServiceConnection: Codable, Equatable, Sendable {
    public var version: Int
    public var url: String
    public var siteToken: String
    public var appToken: String
    public func validatedURL() throws -> URL {
        guard version == 1, let value = URL(string: url), value.scheme == "https", let host = value.host, !host.isEmpty,
              value.user == nil, value.password == nil, value.query == nil, value.fragment == nil,
              value.path.isEmpty || value.path == "/", value.port == nil || value.port == 443,
              (32...4096).contains(siteToken.count), (32...4096).contains(appToken.count),
              !siteToken.hasPrefix("sk-"), !appToken.hasPrefix("sk-"),
              !siteToken.contains(where: { $0.isWhitespace }), !appToken.contains(where: { $0.isWhitespace }) else {
            throw LessonValidationError(message: "Use a valid HTTPS app connection file. Provider API keys do not belong on the iPad.")
        }
        return value
    }
}
