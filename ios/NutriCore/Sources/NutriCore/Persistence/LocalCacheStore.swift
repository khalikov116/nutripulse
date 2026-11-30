import Foundation

public struct AppSnapshot: Codable, Sendable, Equatable {
    public var deviceToken: String
    public var serverURL: String
    public var profile: UserProfile?
    public var mealsByDate: [String: [MealLog]]
    public var patterns: [FoodPattern]
    public var groups: [GroupSummary]
    public var measurements: [BodyMeasurement]
    public var wellnessByDate: [String: DailyWellnessLog]
    public var postureSettings: PostureReminderSettings

    public init(
        deviceToken: String = UUID().uuidString,
        serverURL: String = "http://127.0.0.1:8000",
        profile: UserProfile? = nil,
        mealsByDate: [String: [MealLog]] = [:],
        patterns: [FoodPattern] = [],
        groups: [GroupSummary] = [],
        measurements: [BodyMeasurement] = [],
        wellnessByDate: [String: DailyWellnessLog] = [:],
        postureSettings: PostureReminderSettings = PostureReminderSettings()
    ) {
        self.deviceToken = deviceToken
        self.serverURL = serverURL
        self.profile = profile
        self.mealsByDate = mealsByDate
        self.patterns = patterns
        self.groups = groups
        self.measurements = measurements
        self.wellnessByDate = wellnessByDate
        self.postureSettings = postureSettings
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.deviceToken = try c.decodeIfPresent(String.self, forKey: .deviceToken) ?? UUID().uuidString
        self.serverURL = try c.decodeIfPresent(String.self, forKey: .serverURL) ?? "http://127.0.0.1:8000"
        self.profile = try c.decodeIfPresent(UserProfile.self, forKey: .profile)
        self.mealsByDate = try c.decodeIfPresent([String: [MealLog]].self, forKey: .mealsByDate) ?? [:]
        self.patterns = try c.decodeIfPresent([FoodPattern].self, forKey: .patterns) ?? []
        self.groups = try c.decodeIfPresent([GroupSummary].self, forKey: .groups) ?? []
        self.measurements = try c.decodeIfPresent([BodyMeasurement].self, forKey: .measurements) ?? []
        self.wellnessByDate = try c.decodeIfPresent([String: DailyWellnessLog].self, forKey: .wellnessByDate) ?? [:]
        self.postureSettings = try c.decodeIfPresent(PostureReminderSettings.self, forKey: .postureSettings) ?? PostureReminderSettings()
    }
}

public actor LocalCacheStore {
    private let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(directory: URL? = nil, fileName: String = "nutripulse_cache.json") {
        let baseDir: URL
        if let directory {
            baseDir = directory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            baseDir = appSupport.appendingPathComponent("NutriPulse", isDirectory: true)
        }
        self.fileURL = baseDir.appendingPathComponent(fileName)

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public func load() -> AppSnapshot {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let snapshot = try? decoder.decode(AppSnapshot.self, from: data) else {
            return AppSnapshot()
        }
        return snapshot
    }

    public func save(_ snapshot: AppSnapshot) throws {
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try encoder.encode(snapshot)
        try data.write(to: fileURL, options: [.atomic])
    }
}
