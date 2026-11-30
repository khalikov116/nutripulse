import Foundation

public enum Sex: String, Codable, Sendable, CaseIterable, Identifiable {
    case male
    case female

    public var id: String { rawValue }

    public var titleRu: String {
        switch self {
        case .male: "Мужской"
        case .female: "Женский"
        }
    }
}

public enum ActivityLevel: String, Codable, Sendable, CaseIterable, Identifiable {
    case sedentary
    case light
    case moderate
    case active
    case veryActive = "very_active"

    public var id: String { rawValue }

    public var titleRu: String {
        switch self {
        case .sedentary: "Сидячий"
        case .light: "Лёгкая (1–2 трен./нед)"
        case .moderate: "Умеренная (3–4 трен./нед)"
        case .active: "Высокая (5–6 трен./нед)"
        case .veryActive: "Очень высокая (спорт каждый день)"
        }
    }

    public var multiplier: Double {
        switch self {
        case .sedentary: 1.2
        case .light: 1.375
        case .moderate: 1.55
        case .active: 1.725
        case .veryActive: 1.9
        }
    }
}

public enum NutritionGoal: String, Codable, Sendable, CaseIterable, Identifiable {
    case cut
    case recomp
    case maintain
    case bulk

    public var id: String { rawValue }

    public var titleRu: String {
        switch self {
        case .cut: "Снижение веса"
        case .recomp: "Рекомпозиция"
        case .maintain: "Поддержание"
        case .bulk: "Набор массы"
        }
    }

    public var shortTitleRu: String {
        switch self {
        case .cut: "Сушка"
        case .recomp: "Рекомп"
        case .maintain: "Баланс"
        case .bulk: "Набор"
        }
    }

    public var symbol: String {
        switch self {
        case .cut: "flame.fill"
        case .recomp: "figure.strengthtraining.traditional"
        case .maintain: "scalemass.fill"
        case .bulk: "dumbbell.fill"
        }
    }
}

public struct UserProfile: Codable, Sendable, Equatable {
    public var id: String
    public var displayName: String
    public var sex: Sex
    public var age: Int
    public var heightCm: Double
    public var weightKg: Double
    public var activityLevel: ActivityLevel
    public var goal: NutritionGoal
    public var bodyFatPercent: Double?
    public var targetBodyFatPercent: Double?
    public var targetWeightKg: Double?
    public var calorieAdjustment: Int
    public var vitaminPreferences: [VitaminPreference]

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case sex
        case age
        case heightCm = "height_cm"
        case weightKg = "weight_kg"
        case activityLevel = "activity_level"
        case goal
        case bodyFatPercent = "body_fat_percent"
        case targetBodyFatPercent = "target_body_fat_percent"
        case targetWeightKg = "target_weight_kg"
        case calorieAdjustment = "calorie_adjustment"
        case vitaminPreferences = "vitamin_preferences"
    }

    public init(
        id: String = UUID().uuidString,
        displayName: String = "Атлет",
        sex: Sex = .male,
        age: Int = 27,
        heightCm: Double = 178,
        weightKg: Double = 75,
        activityLevel: ActivityLevel = .moderate,
        goal: NutritionGoal = .maintain,
        bodyFatPercent: Double? = nil,
        targetBodyFatPercent: Double? = nil,
        targetWeightKg: Double? = nil,
        calorieAdjustment: Int = 0,
        vitaminPreferences: [VitaminPreference] = []
    ) {
        self.id = id
        self.displayName = displayName
        self.sex = sex
        self.age = age
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.activityLevel = activityLevel
        self.goal = goal
        self.bodyFatPercent = bodyFatPercent
        self.targetBodyFatPercent = targetBodyFatPercent
        self.targetWeightKg = targetWeightKg
        self.calorieAdjustment = calorieAdjustment
        self.vitaminPreferences = vitaminPreferences
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        self.displayName = try c.decode(String.self, forKey: .displayName)
        self.sex = try c.decode(Sex.self, forKey: .sex)
        self.age = try c.decode(Int.self, forKey: .age)
        self.heightCm = try c.decode(Double.self, forKey: .heightCm)
        self.weightKg = try c.decode(Double.self, forKey: .weightKg)
        self.activityLevel = try c.decode(ActivityLevel.self, forKey: .activityLevel)
        self.goal = try c.decode(NutritionGoal.self, forKey: .goal)
        self.bodyFatPercent = try c.decodeIfPresent(Double.self, forKey: .bodyFatPercent)
        self.targetBodyFatPercent = try c.decodeIfPresent(Double.self, forKey: .targetBodyFatPercent)
        self.targetWeightKg = try c.decodeIfPresent(Double.self, forKey: .targetWeightKg)
        self.calorieAdjustment = try c.decodeIfPresent(Int.self, forKey: .calorieAdjustment) ?? 0
        self.vitaminPreferences = try c.decodeIfPresent([VitaminPreference].self, forKey: .vitaminPreferences) ?? []
    }
}

public struct BMIResult: Codable, Sendable, Equatable {
    public var value: Double
    public var category: String
    public var healthyWeightMinKg: Double
    public var healthyWeightMaxKg: Double

    enum CodingKeys: String, CodingKey {
        case value
        case category
        case healthyWeightMinKg = "healthy_weight_min_kg"
        case healthyWeightMaxKg = "healthy_weight_max_kg"
    }

    public init(value: Double, category: String, healthyWeightMinKg: Double, healthyWeightMaxKg: Double) {
        self.value = value
        self.category = category
        self.healthyWeightMinKg = healthyWeightMinKg
        self.healthyWeightMaxKg = healthyWeightMaxKg
    }
}

public struct UserProfileInput: Codable, Sendable, Equatable {
    public var displayName: String
    public var sex: Sex
    public var age: Int
    public var heightCm: Double
    public var weightKg: Double
    public var activityLevel: ActivityLevel
    public var goal: NutritionGoal
    public var bodyFatPercent: Double?
    public var targetBodyFatPercent: Double?
    public var targetWeightKg: Double?
    public var calorieAdjustment: Int
    public var vitaminPreferences: [VitaminPreference]

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case sex
        case age
        case heightCm = "height_cm"
        case weightKg = "weight_kg"
        case activityLevel = "activity_level"
        case goal
        case bodyFatPercent = "body_fat_percent"
        case targetBodyFatPercent = "target_body_fat_percent"
        case targetWeightKg = "target_weight_kg"
        case calorieAdjustment = "calorie_adjustment"
        case vitaminPreferences = "vitamin_preferences"
    }

    public init(from profile: UserProfile) {
        self.displayName = profile.displayName
        self.sex = profile.sex
        self.age = profile.age
        self.heightCm = profile.heightCm
        self.weightKg = profile.weightKg
        self.activityLevel = profile.activityLevel
        self.goal = profile.goal
        self.bodyFatPercent = profile.bodyFatPercent
        self.targetBodyFatPercent = profile.targetBodyFatPercent
        self.targetWeightKg = profile.targetWeightKg
        self.calorieAdjustment = profile.calorieAdjustment
        self.vitaminPreferences = profile.vitaminPreferences
    }
}

public struct UserMeResponse: Codable, Sendable, Equatable {
    public var profile: UserProfile
    public var plan: DailyNutritionPlan

    public init(profile: UserProfile, plan: DailyNutritionPlan) {
        self.profile = profile
        self.plan = plan
    }
}
