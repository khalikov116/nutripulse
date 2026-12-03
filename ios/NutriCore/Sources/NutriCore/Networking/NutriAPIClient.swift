import Foundation

public enum NutriAPIError: LocalizedError, Sendable {
    case invalidURL
    case serverError(statusCode: Int, message: String)
    case decodingError(String)
    case networkUnavailable(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Некорректный адрес сервера."
        case .serverError(let code, let message):
            return "Ошибка сервера (\(code)): \(message)"
        case .decodingError(let detail):
            return "Не удалось прочитать ответ сервера: \(detail)"
        case .networkUnavailable(let detail):
            return "Сервер недоступен: \(detail)"
        }
    }
}

private struct ServerDetailError: Decodable {
    let detail: String?
}

public actor NutriAPIClient {
    private var baseURLString: String
    private var deviceToken: String
    private let session: URLSession
    private let directLanSession: URLSession
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(baseURLString: String = "http://127.0.0.1:8000", deviceToken: String = UUID().uuidString) {
        self.baseURLString = baseURLString.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        self.deviceToken = deviceToken

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 35
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)

        let lanConfig = URLSessionConfiguration.default
        lanConfig.timeoutIntervalForRequest = 35
        lanConfig.timeoutIntervalForResource = 60
        lanConfig.connectionProxyDictionary = [:]
        self.directLanSession = URLSession(configuration: lanConfig)

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let str = try container.decode(String.self)
            let isoFrac = ISO8601DateFormatter()
            isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = isoFrac.date(from: str) { return d }
            let iso = ISO8601DateFormatter()
            iso.formatOptions = [.withInternetDateTime]
            if let d = iso.date(from: str) { return d }
            let fallback = DateFormatter()
            fallback.locale = Locale(identifier: "en_US_POSIX")
            fallback.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
            if let d = fallback.date(from: str) { return d }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(str)")
        }
        self.decoder = dec
    }

    public func configure(baseURLString: String, deviceToken: String) {
        self.baseURLString = baseURLString.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        self.deviceToken = deviceToken
    }

    private func makeURL(path: String, queryItems: [URLQueryItem] = []) throws -> URL {
        guard var components = URLComponents(string: "\(baseURLString)\(path)") else {
            throw NutriAPIError.invalidURL
        }
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        guard let url = components.url else {
            throw NutriAPIError.invalidURL
        }
        return url
    }

    private func request<T: Decodable>(
        path: String,
        method: String = "GET",
        queryItems: [URLQueryItem] = [],
        body: (any Encodable)? = nil,
        timeout: TimeInterval = 15
    ) async throws -> T {
        let url = try makeURL(path: path, queryItems: queryItems)
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.httpMethod = method
        req.setValue(deviceToken, forHTTPHeaderField: "X-Device-Token")
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try encoder.encode(body)
        }

        let activeSession: URLSession = Self.isPrivateOrLocalHost(url.host) ? directLanSession : session
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await activeSession.data(for: req)
        } catch {
            throw NutriAPIError.networkUnavailable(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw NutriAPIError.networkUnavailable("Некорректный HTTP-ответ")
        }
        guard (200..<300).contains(http.statusCode) else {
            let detail = (try? decoder.decode(ServerDetailError.self, from: data))?.detail
                ?? String(data: data, encoding: .utf8)
                ?? "Неизвестная ошибка"
            throw NutriAPIError.serverError(statusCode: http.statusCode, message: detail)
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw NutriAPIError.decodingError(error.localizedDescription)
        }
    }

    public func health() async throws -> HealthStatus {
        try await request(path: "/health", timeout: 5)
    }

    public func fetchMe() async throws -> UserMeResponse {
        try await request(path: "/api/v1/users/me")
    }

    public func upsertProfile(_ profile: UserProfile) async throws -> UserMeResponse {
        try await request(path: "/api/v1/users/profile", method: "POST", body: UserProfileInput(from: profile))
    }

    public func analyzeMeal(_ payload: AnalyzeMealRequest) async throws -> AnalyzeMealResponse {
        try await request(path: "/api/v1/meals/analyze-json", method: "POST", body: payload, timeout: 45)
    }

    public func createMeal(_ payload: CreateMealRequest) async throws -> MealLog {
        try await request(path: "/api/v1/meals", method: "POST", body: payload)
    }

    public func fetchDaySummary(date: String) async throws -> DaySummaryResponse {
        try await request(path: "/api/v1/meals/day", queryItems: [URLQueryItem(name: "date", value: date)])
    }

    public func fetchHistory(days: Int = 14) async throws -> [DayHistoryPoint] {
        try await request(path: "/api/v1/meals/history", queryItems: [URLQueryItem(name: "days", value: String(days))])
    }

    public func deleteMeal(id: String) async throws {
        let _: [String: String] = try await request(path: "/api/v1/meals/\(id)", method: "DELETE")
    }

    public func fetchPatterns() async throws -> [FoodPattern] {
        try await request(path: "/api/v1/patterns")
    }

    public func createPattern(_ input: FoodPatternInput) async throws -> FoodPattern {
        try await request(path: "/api/v1/patterns", method: "POST", body: input)
    }

    public func deletePattern(id: String) async throws {
        let _: [String: String] = try await request(path: "/api/v1/patterns/\(id)", method: "DELETE")
    }

    public func fetchGroups() async throws -> [GroupSummary] {
        try await request(path: "/api/v1/groups")
    }

    public func createGroup(name: String) async throws -> GroupSummary {
        struct Body: Encodable { let name: String }
        return try await request(path: "/api/v1/groups", method: "POST", body: Body(name: name))
    }

    public func joinGroup(inviteCode: String) async throws -> GroupSummary {
        struct Body: Encodable { let invite_code: String }
        return try await request(path: "/api/v1/groups/join", method: "POST", body: Body(invite_code: inviteCode))
    }

    public func fetchLeaderboard(groupId: String, date: String) async throws -> GroupLeaderboard {
        try await request(
            path: "/api/v1/groups/\(groupId)/leaderboard",
            queryItems: [URLQueryItem(name: "date", value: date)]
        )
    }

    public func toggleReaction(groupId: String, toUserId: String, emoji: String, date: String) async throws {
        struct Body: Encodable {
            let to_user_id: String
            let emoji: String
            let date: String
        }
        let _: [String: String] = try await request(
            path: "/api/v1/groups/\(groupId)/reactions",
            method: "POST",
            body: Body(to_user_id: toUserId, emoji: emoji, date: date)
        )
    }

    public func fetchMeasurements(limit: Int = 60) async throws -> [BodyMeasurement] {
        try await request(
            path: "/api/v1/measurements",
            queryItems: [URLQueryItem(name: "limit", value: String(limit))]
        )
    }

    public func createMeasurement(_ input: BodyMeasurementInput) async throws -> BodyMeasurement {
        try await request(path: "/api/v1/measurements", method: "POST", body: input)
    }

    public func deleteMeasurement(id: String) async throws {
        let _: [String: String] = try await request(path: "/api/v1/measurements/\(id)", method: "DELETE")
    }

    public func fetchWellness(date: String) async throws -> DailyWellnessLog {
        try await request(
            path: "/api/v1/wellness/day",
            queryItems: [URLQueryItem(name: "date", value: date)]
        )
    }

    public func upsertWellness(_ input: DailyWellnessInput) async throws -> DailyWellnessLog {
        try await request(path: "/api/v1/wellness/day", method: "POST", body: input)
    }

    private static func isPrivateOrLocalHost(_ host: String?) -> Bool {
        guard let h = host?.lowercased() else { return false }
        if h == "localhost" || h == "127.0.0.1" || h.hasSuffix(".local") {
            return true
        }
        if h.hasPrefix("192.168.") || h.hasPrefix("10.") || h.hasPrefix("100.") {
            return true
        }
        if h.hasPrefix("172.") {
            let parts = h.split(separator: ".")
            if parts.count >= 2, let second = Int(parts[1]), (16...31).contains(second) {
                return true
            }
        }
        return false
    }
}
