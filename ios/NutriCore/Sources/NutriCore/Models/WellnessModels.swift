import Foundation

public struct DailyWellnessLog: Codable, Sendable, Equatable {
    public var id: String
    public var logDate: String
    public var steps: Int
    public var activeCalories: Double
    public var sleepHours: Double?
    public var sleepQuality: Int?
    public var restingHr: Int?
    public var energyLevel: Int?
    public var moodLevel: Int?
    public var stressLevel: Int?
    public var backComfort: Int?
    public var muscleSoreness: Bool
    public var saltyOrLateMeal: Bool
    public var stretchSessionsDone: Int
    public var source: String
    public var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case logDate = "log_date"
        case steps
        case activeCalories = "active_calories"
        case sleepHours = "sleep_hours"
        case sleepQuality = "sleep_quality"
        case restingHr = "resting_hr"
        case energyLevel = "energy_level"
        case moodLevel = "mood_level"
        case stressLevel = "stress_level"
        case backComfort = "back_comfort"
        case muscleSoreness = "muscle_soreness"
        case saltyOrLateMeal = "salty_or_late_meal"
        case stretchSessionsDone = "stretch_sessions_done"
        case source
        case updatedAt = "updated_at"
    }

    public init(
        id: String = "",
        logDate: String,
        steps: Int = 0,
        activeCalories: Double = 0,
        sleepHours: Double? = nil,
        sleepQuality: Int? = nil,
        restingHr: Int? = nil,
        energyLevel: Int? = nil,
        moodLevel: Int? = nil,
        stressLevel: Int? = nil,
        backComfort: Int? = nil,
        muscleSoreness: Bool = false,
        saltyOrLateMeal: Bool = false,
        stretchSessionsDone: Int = 0,
        source: String = "manual",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.logDate = logDate
        self.steps = steps
        self.activeCalories = activeCalories
        self.sleepHours = sleepHours
        self.sleepQuality = sleepQuality
        self.restingHr = restingHr
        self.energyLevel = energyLevel
        self.moodLevel = moodLevel
        self.stressLevel = stressLevel
        self.backComfort = backComfort
        self.muscleSoreness = muscleSoreness
        self.saltyOrLateMeal = saltyOrLateMeal
        self.stretchSessionsDone = stretchSessionsDone
        self.source = source
        self.updatedAt = updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        self.logDate = try c.decode(String.self, forKey: .logDate)
        self.steps = try c.decodeIfPresent(Int.self, forKey: .steps) ?? 0
        self.activeCalories = try c.decodeIfPresent(Double.self, forKey: .activeCalories) ?? 0
        self.sleepHours = try c.decodeIfPresent(Double.self, forKey: .sleepHours)
        self.sleepQuality = try c.decodeIfPresent(Int.self, forKey: .sleepQuality)
        self.restingHr = try c.decodeIfPresent(Int.self, forKey: .restingHr)
        self.energyLevel = try c.decodeIfPresent(Int.self, forKey: .energyLevel)
        self.moodLevel = try c.decodeIfPresent(Int.self, forKey: .moodLevel)
        self.stressLevel = try c.decodeIfPresent(Int.self, forKey: .stressLevel)
        self.backComfort = try c.decodeIfPresent(Int.self, forKey: .backComfort)
        self.muscleSoreness = try c.decodeIfPresent(Bool.self, forKey: .muscleSoreness) ?? false
        self.saltyOrLateMeal = try c.decodeIfPresent(Bool.self, forKey: .saltyOrLateMeal) ?? false
        self.stretchSessionsDone = try c.decodeIfPresent(Int.self, forKey: .stretchSessionsDone) ?? 0
        self.source = try c.decodeIfPresent(String.self, forKey: .source) ?? "manual"
        self.updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }
}

public struct DailyWellnessInput: Codable, Sendable, Equatable {
    public var logDate: String
    public var steps: Int?
    public var activeCalories: Double?
    public var sleepHours: Double?
    public var sleepQuality: Int?
    public var restingHr: Int?
    public var energyLevel: Int?
    public var moodLevel: Int?
    public var stressLevel: Int?
    public var backComfort: Int?
    public var muscleSoreness: Bool?
    public var saltyOrLateMeal: Bool?
    public var stretchSessionsDone: Int?
    public var source: String

    enum CodingKeys: String, CodingKey {
        case logDate = "log_date"
        case steps
        case activeCalories = "active_calories"
        case sleepHours = "sleep_hours"
        case sleepQuality = "sleep_quality"
        case restingHr = "resting_hr"
        case energyLevel = "energy_level"
        case moodLevel = "mood_level"
        case stressLevel = "stress_level"
        case backComfort = "back_comfort"
        case muscleSoreness = "muscle_soreness"
        case saltyOrLateMeal = "salty_or_late_meal"
        case stretchSessionsDone = "stretch_sessions_done"
        case source
    }

    public init(from log: DailyWellnessLog) {
        self.logDate = log.logDate
        self.steps = log.steps
        self.activeCalories = log.activeCalories
        self.sleepHours = log.sleepHours
        self.sleepQuality = log.sleepQuality
        self.restingHr = log.restingHr
        self.energyLevel = log.energyLevel
        self.moodLevel = log.moodLevel
        self.stressLevel = log.stressLevel
        self.backComfort = log.backComfort
        self.muscleSoreness = log.muscleSoreness
        self.saltyOrLateMeal = log.saltyOrLateMeal
        self.stretchSessionsDone = log.stretchSessionsDone
        self.source = log.source
    }
}

public struct ActivityAdvice: Sendable, Equatable {
    public var shouldIncreaseCalories: Bool
    public var recommendedDeltaKcal: Int
    public var baselineActiveCalories: Double
    public var baselineSteps: Int
    public var effectiveActiveCalories: Double
    public var extraActiveCalories: Double
    public var headline: String
    public var explanation: String

    public init(
        shouldIncreaseCalories: Bool,
        recommendedDeltaKcal: Int,
        baselineActiveCalories: Double,
        baselineSteps: Int,
        effectiveActiveCalories: Double,
        extraActiveCalories: Double,
        headline: String,
        explanation: String
    ) {
        self.shouldIncreaseCalories = shouldIncreaseCalories
        self.recommendedDeltaKcal = recommendedDeltaKcal
        self.baselineActiveCalories = baselineActiveCalories
        self.baselineSteps = baselineSteps
        self.effectiveActiveCalories = effectiveActiveCalories
        self.extraActiveCalories = extraActiveCalories
        self.headline = headline
        self.explanation = explanation
    }
}

public struct WaterRetentionRisk: Sendable, Equatable {
    public var chancePercent: Int
    public var level: String
    public var estimatedShiftRangeKg: String
    public var reasons: [String]
    public var advice: String

    public init(
        chancePercent: Int,
        level: String,
        estimatedShiftRangeKg: String,
        reasons: [String],
        advice: String
    ) {
        self.chancePercent = chancePercent
        self.level = level
        self.estimatedShiftRangeKg = estimatedShiftRangeKg
        self.reasons = reasons
        self.advice = advice
    }
}

public struct PostureReminderSettings: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var intervalMinutes: Int
    public var startHour: Int
    public var endHour: Int

    public init(enabled: Bool = false, intervalMinutes: Int = 60, startHour: Int = 9, endHour: Int = 21) {
        self.enabled = enabled
        self.intervalMinutes = intervalMinutes
        self.startHour = startHour
        self.endHour = endHour
    }
}

public struct StretchExercise: Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var durationSeconds: Int
    public var repsHint: String
    public var instructions: String
    public var safetyCue: String
    public var symbol: String

    public init(
        id: String,
        title: String,
        durationSeconds: Int,
        repsHint: String,
        instructions: String,
        safetyCue: String,
        symbol: String
    ) {
        self.id = id
        self.title = title
        self.durationSeconds = durationSeconds
        self.repsHint = repsHint
        self.instructions = instructions
        self.safetyCue = safetyCue
        self.symbol = symbol
    }
}

public struct StretchRoutine: Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var totalMinutes: Int
    public var symbol: String
    public var exercises: [StretchExercise]

    public init(
        id: String,
        title: String,
        subtitle: String,
        totalMinutes: Int,
        symbol: String,
        exercises: [StretchExercise]
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.totalMinutes = totalMinutes
        self.symbol = symbol
        self.exercises = exercises
    }
}
