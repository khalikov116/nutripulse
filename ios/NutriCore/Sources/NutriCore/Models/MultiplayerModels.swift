import Foundation

public enum ReactionEmoji: String, Codable, Sendable, CaseIterable, Identifiable {
    case fire = "🔥"
    case muscle = "💪"
    case clap = "👏"
    case salad = "🥗"

    public var id: String { rawValue }
}

public struct GroupSummary: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var inviteCode: String
    public var memberCount: Int
    public var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case inviteCode = "invite_code"
        case memberCount = "member_count"
        case createdAt = "created_at"
    }

    public init(id: String, name: String, inviteCode: String, memberCount: Int, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.inviteCode = inviteCode
        self.memberCount = memberCount
        self.createdAt = createdAt
    }
}

public struct ReactionSummary: Codable, Sendable, Equatable, Identifiable {
    public var id: String { emoji }
    public var emoji: String
    public var count: Int
    public var reactedByMe: Bool

    enum CodingKeys: String, CodingKey {
        case emoji
        case count
        case reactedByMe = "reacted_by_me"
    }

    public init(emoji: String, count: Int, reactedByMe: Bool) {
        self.emoji = emoji
        self.count = count
        self.reactedByMe = reactedByMe
    }
}

public struct LeaderboardMember: Codable, Sendable, Equatable, Identifiable {
    public var id: String { userId }
    public var userId: String
    public var displayName: String
    public var goal: NutritionGoal
    public var adherenceScore: Int
    public var caloriesConsumed: Double
    public var caloriesTarget: Double
    public var proteinConsumed: Double
    public var proteinTarget: Double
    public var streakDays: Int
    public var weeklyAvgScore: Int
    public var mealsToday: Int
    public var reactions: [ReactionSummary]

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case displayName = "display_name"
        case goal
        case adherenceScore = "adherence_score"
        case caloriesConsumed = "calories_consumed"
        case caloriesTarget = "calories_target"
        case proteinConsumed = "protein_consumed"
        case proteinTarget = "protein_target"
        case streakDays = "streak_days"
        case weeklyAvgScore = "weekly_avg_score"
        case mealsToday = "meals_today"
        case reactions
    }

    public init(
        userId: String,
        displayName: String,
        goal: NutritionGoal,
        adherenceScore: Int,
        caloriesConsumed: Double,
        caloriesTarget: Double,
        proteinConsumed: Double,
        proteinTarget: Double,
        streakDays: Int,
        weeklyAvgScore: Int,
        mealsToday: Int,
        reactions: [ReactionSummary]
    ) {
        self.userId = userId
        self.displayName = displayName
        self.goal = goal
        self.adherenceScore = adherenceScore
        self.caloriesConsumed = caloriesConsumed
        self.caloriesTarget = caloriesTarget
        self.proteinConsumed = proteinConsumed
        self.proteinTarget = proteinTarget
        self.streakDays = streakDays
        self.weeklyAvgScore = weeklyAvgScore
        self.mealsToday = mealsToday
        self.reactions = reactions
    }
}

public struct GroupLeaderboard: Codable, Sendable, Equatable {
    public var group: GroupSummary
    public var date: String
    public var members: [LeaderboardMember]

    public init(group: GroupSummary, date: String, members: [LeaderboardMember]) {
        self.group = group
        self.date = date
        self.members = members
    }
}

public struct HealthStatus: Codable, Sendable, Equatable {
    public var status: String
    public var geminiConfigured: Bool
    public var version: String

    enum CodingKeys: String, CodingKey {
        case status
        case geminiConfigured = "gemini_configured"
        case version
    }

    public init(status: String, geminiConfigured: Bool, version: String) {
        self.status = status
        self.geminiConfigured = geminiConfigured
        self.version = version
    }
}
