import Foundation

public struct MacroNutrients: Codable, Sendable, Equatable {
    public var calories: Double
    public var protein: Double
    public var fat: Double
    public var carbs: Double
    public var fiber: Double

    public static let zero = MacroNutrients(calories: 0, protein: 0, fat: 0, carbs: 0, fiber: 0)

    public init(calories: Double = 0, protein: Double = 0, fat: Double = 0, carbs: Double = 0, fiber: Double = 0) {
        self.calories = calories
        self.protein = protein
        self.fat = fat
        self.carbs = carbs
        self.fiber = fiber
    }

    public static func + (lhs: MacroNutrients, rhs: MacroNutrients) -> MacroNutrients {
        MacroNutrients(
            calories: (lhs.calories + rhs.calories).rounded(toPlaces: 1),
            protein: (lhs.protein + rhs.protein).rounded(toPlaces: 1),
            fat: (lhs.fat + rhs.fat).rounded(toPlaces: 1),
            carbs: (lhs.carbs + rhs.carbs).rounded(toPlaces: 1),
            fiber: (lhs.fiber + rhs.fiber).rounded(toPlaces: 1)
        )
    }
}

public enum VitaminKey: String, Codable, Sendable, CaseIterable, Identifiable {
    case vitaminA = "vitamin_a"
    case vitaminD = "vitamin_d"
    case vitaminC = "vitamin_c"
    case vitaminE = "vitamin_e"
    case vitaminB12 = "vitamin_b12"
    case folate = "folate"
    case iron = "iron"
    case calcium = "calcium"
    case magnesium = "magnesium"
    case zinc = "zinc"
    case potassium = "potassium"
    case omega3 = "omega3"

    public var id: String { rawValue }

    public var titleRu: String {
        switch self {
        case .vitaminA: "Витамин A"
        case .vitaminD: "Витамин D"
        case .vitaminC: "Витамин C"
        case .vitaminE: "Витамин E"
        case .vitaminB12: "Витамин B12"
        case .folate: "Фолиевая кислота (B9)"
        case .iron: "Железо (Fe)"
        case .calcium: "Кальций (Ca)"
        case .magnesium: "Магний (Mg)"
        case .zinc: "Цинк (Zn)"
        case .potassium: "Калий (K)"
        case .omega3: "Омега-3 (EPA+DHA)"
        }
    }

    public var unit: String {
        switch self {
        case .vitaminA, .vitaminD, .vitaminB12, .folate: "мкг"
        case .vitaminC, .vitaminE, .iron, .calcium, .magnesium, .zinc, .potassium: "мг"
        case .omega3: "г"
        }
    }

    public var symbol: String {
        switch self {
        case .vitaminA: "eye.fill"
        case .vitaminD: "sun.max.fill"
        case .vitaminC: "leaf.fill"
        case .vitaminE: "drop.fill"
        case .vitaminB12: "bolt.heart.fill"
        case .folate: "sparkles"
        case .iron: "shield.lefthalf.filled"
        case .calcium: "figure.stand"
        case .magnesium: "waveform.path.ecg"
        case .zinc: "atom"
        case .potassium: "bolt.fill"
        case .omega3: "fish.fill"
        }
    }
}

public enum VitaminStatus: String, Codable, Sendable, CaseIterable, Identifiable {
    case normal
    case deficient
    case excess

    public var id: String { rawValue }

    public var titleRu: String {
        switch self {
        case .normal: "В норме"
        case .deficient: "Дефицит (повысить)"
        case .excess: "Избыток (снизить)"
        }
    }

    public var shortTagRu: String {
        switch self {
        case .normal: "Норма"
        case .deficient: "Повышаем"
        case .excess: "Снижаем"
        }
    }

    public func next() -> VitaminStatus {
        switch self {
        case .normal: .excess
        case .excess: .deficient
        case .deficient: .normal
        }
    }
}

public struct VitaminPreference: Codable, Sendable, Equatable, Identifiable {
    public var id: String { vitaminKey }
    public var vitaminKey: String
    public var status: VitaminStatus
    public var customLimit: Double?

    enum CodingKeys: String, CodingKey {
        case vitaminKey = "vitamin_key"
        case status
        case customLimit = "custom_limit"
    }

    public init(vitaminKey: String, status: VitaminStatus = .normal, customLimit: Double? = nil) {
        self.vitaminKey = vitaminKey
        self.status = status
        self.customLimit = customLimit
    }
}

public struct VitaminTarget: Codable, Sendable, Equatable, Identifiable {
    public var id: String { vitaminKey }
    public var vitaminKey: String
    public var titleRu: String
    public var unit: String
    public var symbol: String
    public var status: VitaminStatus
    public var baseRDI: Double
    public var targetAmount: Double
    public var upperLimit: Double
    public var dietaryNote: String
    public var foodsToAvoid: [String]
    public var foodsToPrefer: [String]

    enum CodingKeys: String, CodingKey {
        case vitaminKey = "vitamin_key"
        case titleRu = "title_ru"
        case unit
        case symbol
        case status
        case baseRDI = "base_rdi"
        case targetAmount = "target_amount"
        case upperLimit = "upper_limit"
        case dietaryNote = "dietary_note"
        case foodsToAvoid = "foods_to_avoid"
        case foodsToPrefer = "foods_to_prefer"
    }

    public init(
        vitaminKey: String,
        titleRu: String,
        unit: String,
        symbol: String,
        status: VitaminStatus,
        baseRDI: Double,
        targetAmount: Double,
        upperLimit: Double,
        dietaryNote: String,
        foodsToAvoid: [String],
        foodsToPrefer: [String]
    ) {
        self.vitaminKey = vitaminKey
        self.titleRu = titleRu
        self.unit = unit
        self.symbol = symbol
        self.status = status
        self.baseRDI = baseRDI
        self.targetAmount = targetAmount
        self.upperLimit = upperLimit
        self.dietaryNote = dietaryNote
        self.foodsToAvoid = foodsToAvoid
        self.foodsToPrefer = foodsToPrefer
    }
}

public struct BodyComposition: Codable, Sendable, Equatable {
    public var bodyFatPercent: Double
    public var targetBodyFatPercent: Double?
    public var fatMassKg: Double
    public var leanBodyMassKg: Double
    public var targetWeightKg: Double?
    public var fatDeltaKg: Double?

    enum CodingKeys: String, CodingKey {
        case bodyFatPercent = "body_fat_percent"
        case targetBodyFatPercent = "target_body_fat_percent"
        case fatMassKg = "fat_mass_kg"
        case leanBodyMassKg = "lean_body_mass_kg"
        case targetWeightKg = "target_weight_kg"
        case fatDeltaKg = "fat_delta_kg"
    }

    public init(
        bodyFatPercent: Double,
        targetBodyFatPercent: Double? = nil,
        fatMassKg: Double,
        leanBodyMassKg: Double,
        targetWeightKg: Double? = nil,
        fatDeltaKg: Double? = nil
    ) {
        self.bodyFatPercent = bodyFatPercent
        self.targetBodyFatPercent = targetBodyFatPercent
        self.fatMassKg = fatMassKg
        self.leanBodyMassKg = leanBodyMassKg
        self.targetWeightKg = targetWeightKg
        self.fatDeltaKg = fatDeltaKg
    }
}

public struct GoalForecast: Codable, Sendable, Equatable {
    public var status: String
    public var headline: String
    public var estimatedWeeks: Double?
    public var estimatedDate: String?
    public var weeklyWeightChangeKg: Double
    public var weeklyFatChangeKg: Double
    public var weeklyMuscleChangeKg: Double
    public var dailyCalorieDelta: Double
    public var advice: String

    enum CodingKeys: String, CodingKey {
        case status
        case headline
        case estimatedWeeks = "estimated_weeks"
        case estimatedDate = "estimated_date"
        case weeklyWeightChangeKg = "weekly_weight_change_kg"
        case weeklyFatChangeKg = "weekly_fat_change_kg"
        case weeklyMuscleChangeKg = "weekly_muscle_change_kg"
        case dailyCalorieDelta = "daily_calorie_delta"
        case advice
    }

    public init(
        status: String,
        headline: String,
        estimatedWeeks: Double? = nil,
        estimatedDate: String? = nil,
        weeklyWeightChangeKg: Double = 0,
        weeklyFatChangeKg: Double = 0,
        weeklyMuscleChangeKg: Double = 0,
        dailyCalorieDelta: Double = 0,
        advice: String
    ) {
        self.status = status
        self.headline = headline
        self.estimatedWeeks = estimatedWeeks
        self.estimatedDate = estimatedDate
        self.weeklyWeightChangeKg = weeklyWeightChangeKg
        self.weeklyFatChangeKg = weeklyFatChangeKg
        self.weeklyMuscleChangeKg = weeklyMuscleChangeKg
        self.dailyCalorieDelta = dailyCalorieDelta
        self.advice = advice
    }
}

public struct DailyNutritionPlan: Codable, Sendable, Equatable {
    public var bmi: BMIResult
    public var bmr: Double
    public var tdee: Double
    public var autoTargetCalories: Double
    public var calorieAdjustment: Int
    public var bmrFormula: String
    public var bodyComposition: BodyComposition?
    public var goalForecast: GoalForecast?
    public var targetMacros: MacroNutrients
    public var vitaminTargets: [VitaminTarget]

    enum CodingKeys: String, CodingKey {
        case bmi
        case bmr
        case tdee
        case autoTargetCalories = "auto_target_calories"
        case calorieAdjustment = "calorie_adjustment"
        case bmrFormula = "bmr_formula"
        case bodyComposition = "body_composition"
        case goalForecast = "goal_forecast"
        case targetMacros = "target_macros"
        case vitaminTargets = "vitamin_targets"
    }

    public init(
        bmi: BMIResult,
        bmr: Double,
        tdee: Double,
        autoTargetCalories: Double? = nil,
        calorieAdjustment: Int = 0,
        bmrFormula: String = "mifflin_st_jeor",
        bodyComposition: BodyComposition? = nil,
        goalForecast: GoalForecast? = nil,
        targetMacros: MacroNutrients,
        vitaminTargets: [VitaminTarget]
    ) {
        self.bmi = bmi
        self.bmr = bmr
        self.tdee = tdee
        self.autoTargetCalories = autoTargetCalories ?? targetMacros.calories
        self.calorieAdjustment = calorieAdjustment
        self.bmrFormula = bmrFormula
        self.bodyComposition = bodyComposition
        self.goalForecast = goalForecast
        self.targetMacros = targetMacros
        self.vitaminTargets = vitaminTargets
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.bmi = try c.decode(BMIResult.self, forKey: .bmi)
        self.bmr = try c.decode(Double.self, forKey: .bmr)
        self.tdee = try c.decode(Double.self, forKey: .tdee)
        self.targetMacros = try c.decode(MacroNutrients.self, forKey: .targetMacros)
        self.vitaminTargets = try c.decode([VitaminTarget].self, forKey: .vitaminTargets)
        self.autoTargetCalories = try c.decodeIfPresent(Double.self, forKey: .autoTargetCalories) ?? self.targetMacros.calories
        self.calorieAdjustment = try c.decodeIfPresent(Int.self, forKey: .calorieAdjustment) ?? 0
        self.bmrFormula = try c.decodeIfPresent(String.self, forKey: .bmrFormula) ?? "mifflin_st_jeor"
        self.bodyComposition = try c.decodeIfPresent(BodyComposition.self, forKey: .bodyComposition)
        self.goalForecast = try c.decodeIfPresent(GoalForecast.self, forKey: .goalForecast)
    }
}

public struct AdherenceBreakdown: Codable, Sendable, Equatable {
    public var totalScore: Int
    public var caloriesScore: Int
    public var proteinScore: Int
    public var balanceScore: Int
    public var fiberScore: Int

    enum CodingKeys: String, CodingKey {
        case totalScore = "total_score"
        case caloriesScore = "calories_score"
        case proteinScore = "protein_score"
        case balanceScore = "balance_score"
        case fiberScore = "fiber_score"
    }

    public init(totalScore: Int, caloriesScore: Int, proteinScore: Int, balanceScore: Int, fiberScore: Int) {
        self.totalScore = totalScore
        self.caloriesScore = caloriesScore
        self.proteinScore = proteinScore
        self.balanceScore = balanceScore
        self.fiberScore = fiberScore
    }
}

public struct VitaminProgress: Codable, Sendable, Equatable, Identifiable {
    public var id: String { vitaminKey }
    public var vitaminKey: String
    public var titleRu: String
    public var unit: String
    public var status: VitaminStatus
    public var consumed: Double
    public var targetAmount: Double
    public var upperLimit: Double
    public var ratio: Double
    public var isOverLimit: Bool

    enum CodingKeys: String, CodingKey {
        case vitaminKey = "vitamin_key"
        case titleRu = "title_ru"
        case unit
        case status
        case consumed
        case targetAmount = "target_amount"
        case upperLimit = "upper_limit"
        case ratio
        case isOverLimit = "is_over_limit"
    }

    public init(
        vitaminKey: String,
        titleRu: String,
        unit: String,
        status: VitaminStatus,
        consumed: Double,
        targetAmount: Double,
        upperLimit: Double,
        ratio: Double,
        isOverLimit: Bool
    ) {
        self.vitaminKey = vitaminKey
        self.titleRu = titleRu
        self.unit = unit
        self.status = status
        self.consumed = consumed
        self.targetAmount = targetAmount
        self.upperLimit = upperLimit
        self.ratio = ratio
        self.isOverLimit = isOverLimit
    }
}

public struct DayHistoryPoint: Codable, Sendable, Equatable, Identifiable {
    public var id: String { date }
    public var date: String
    public var calories: Double
    public var targetCalories: Double
    public var protein: Double
    public var fat: Double
    public var carbs: Double
    public var fiber: Double
    public var adherenceScore: Int
    public var mealsCount: Int

    enum CodingKeys: String, CodingKey {
        case date
        case calories
        case targetCalories = "target_calories"
        case protein
        case fat
        case carbs
        case fiber
        case adherenceScore = "adherence_score"
        case mealsCount = "meals_count"
    }

    public init(
        date: String,
        calories: Double,
        targetCalories: Double,
        protein: Double,
        fat: Double,
        carbs: Double,
        fiber: Double,
        adherenceScore: Int,
        mealsCount: Int
    ) {
        self.date = date
        self.calories = calories
        self.targetCalories = targetCalories
        self.protein = protein
        self.fat = fat
        self.carbs = carbs
        self.fiber = fiber
        self.adherenceScore = adherenceScore
        self.mealsCount = mealsCount
    }
}

public struct DaySummaryResponse: Codable, Sendable, Equatable {
    public var date: String
    public var meals: [MealLog]
    public var totals: MacroNutrients
    public var targets: MacroNutrients
    public var adherence: AdherenceBreakdown
    public var streakDays: Int
    public var vitaminProgress: [VitaminProgress]
    public var warnings: [MealWarning]

    enum CodingKeys: String, CodingKey {
        case date
        case meals
        case totals
        case targets
        case adherence
        case streakDays = "streak_days"
        case vitaminProgress = "vitamin_progress"
        case warnings
    }

    public init(
        date: String,
        meals: [MealLog],
        totals: MacroNutrients,
        targets: MacroNutrients,
        adherence: AdherenceBreakdown,
        streakDays: Int,
        vitaminProgress: [VitaminProgress],
        warnings: [MealWarning]
    ) {
        self.date = date
        self.meals = meals
        self.totals = totals
        self.targets = targets
        self.adherence = adherence
        self.streakDays = streakDays
        self.vitaminProgress = vitaminProgress
        self.warnings = warnings
    }
}

extension Double {
    public func rounded(toPlaces places: Int) -> Double {
        let divisor = pow(10.0, Double(places))
        return (self * divisor).rounded() / divisor
    }
}
