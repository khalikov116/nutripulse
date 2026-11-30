import Foundation

public enum MealType: String, Codable, Sendable, CaseIterable, Identifiable {
    case breakfast
    case lunch
    case dinner
    case snack

    public var id: String { rawValue }

    public var titleRu: String {
        switch self {
        case .breakfast: "Завтрак"
        case .lunch: "Обед"
        case .dinner: "Ужин"
        case .snack: "Перекус"
        }
    }

    public var symbol: String {
        switch self {
        case .breakfast: "sunrise.fill"
        case .lunch: "sun.max.fill"
        case .dinner: "moon.stars.fill"
        case .snack: "carrot.fill"
        }
    }
}

public enum MealInputSource: String, Codable, Sendable {
    case text
    case photo
    case pattern
    case mixed
}

public struct MealItem: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var grams: Double
    public var priceRub: Double?
    public var calories: Double
    public var protein: Double
    public var fat: Double
    public var carbs: Double
    public var fiber: Double
    public var micronutrients: [String: Double]
    public var matchedPatternId: String?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case grams
        case priceRub = "price_rub"
        case calories
        case protein
        case fat
        case carbs
        case fiber
        case micronutrients
        case matchedPatternId = "matched_pattern_id"
    }

    public init(
        id: String = UUID().uuidString,
        name: String,
        grams: Double,
        priceRub: Double? = nil,
        calories: Double,
        protein: Double,
        fat: Double,
        carbs: Double,
        fiber: Double = 0,
        micronutrients: [String: Double] = [:],
        matchedPatternId: String? = nil
    ) {
        self.id = id
        self.name = name
        self.grams = grams
        self.priceRub = priceRub
        self.calories = calories
        self.protein = protein
        self.fat = fat
        self.carbs = carbs
        self.fiber = fiber
        self.micronutrients = micronutrients
        self.matchedPatternId = matchedPatternId
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        self.name = try c.decode(String.self, forKey: .name)
        self.grams = try c.decode(Double.self, forKey: .grams)
        self.priceRub = try c.decodeIfPresent(Double.self, forKey: .priceRub)
        self.calories = try c.decode(Double.self, forKey: .calories)
        self.protein = try c.decode(Double.self, forKey: .protein)
        self.fat = try c.decode(Double.self, forKey: .fat)
        self.carbs = try c.decode(Double.self, forKey: .carbs)
        self.fiber = try c.decodeIfPresent(Double.self, forKey: .fiber) ?? 0
        self.micronutrients = try c.decodeIfPresent([String: Double].self, forKey: .micronutrients) ?? [:]
        self.matchedPatternId = try c.decodeIfPresent(String.self, forKey: .matchedPatternId)
    }

    public mutating func scale(toGrams newGrams: Double) {
        guard grams > 0, newGrams > 0 else { return }
        let ratio = newGrams / grams
        grams = newGrams.rounded(toPlaces: 1)
        if let p = priceRub {
            priceRub = (p * ratio).rounded(toPlaces: 1)
        }
        calories = (calories * ratio).rounded(toPlaces: 1)
        protein = (protein * ratio).rounded(toPlaces: 1)
        fat = (fat * ratio).rounded(toPlaces: 1)
        carbs = (carbs * ratio).rounded(toPlaces: 1)
        fiber = (fiber * ratio).rounded(toPlaces: 1)
        micronutrients = micronutrients.mapValues { ($0 * ratio).rounded(toPlaces: 2) }
    }
}

public struct MealLog: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var loggedDate: String
    public var loggedAt: Date
    public var mealType: MealType
    public var rawInputText: String
    public var inputSource: MealInputSource
    public var totals: MacroNutrients
    public var micronutrients: [String: Double]
    public var notes: String
    public var warnings: [String]
    public var items: [MealItem]

    enum CodingKeys: String, CodingKey {
        case id
        case loggedDate = "logged_date"
        case loggedAt = "logged_at"
        case mealType = "meal_type"
        case rawInputText = "raw_input_text"
        case inputSource = "input_source"
        case totals
        case micronutrients
        case notes
        case warnings
        case items
    }

    public init(
        id: String = UUID().uuidString,
        loggedDate: String,
        loggedAt: Date = Date(),
        mealType: MealType,
        rawInputText: String = "",
        inputSource: MealInputSource = .text,
        totals: MacroNutrients,
        micronutrients: [String: Double] = [:],
        notes: String = "",
        warnings: [String] = [],
        items: [MealItem]
    ) {
        self.id = id
        self.loggedDate = loggedDate
        self.loggedAt = loggedAt
        self.mealType = mealType
        self.rawInputText = rawInputText
        self.inputSource = inputSource
        self.totals = totals
        self.micronutrients = micronutrients
        self.notes = notes
        self.warnings = warnings
        self.items = items
    }
}

public struct MealWarning: Codable, Sendable, Equatable, Identifiable {
    public var id: String { "\(level)-\(vitaminKey ?? "general")-\(message)" }
    public var level: String
    public var vitaminKey: String?
    public var message: String

    enum CodingKeys: String, CodingKey {
        case level
        case vitaminKey = "vitamin_key"
        case message
    }

    public init(level: String = "warning", vitaminKey: String? = nil, message: String) {
        self.level = level
        self.vitaminKey = vitaminKey
        self.message = message
    }
}

public struct AnalyzeMealRequest: Codable, Sendable, Equatable {
    public var text: String
    public var imageBase64: String?
    public var mealType: MealType
    public var loggedDate: String?

    enum CodingKeys: String, CodingKey {
        case text
        case imageBase64 = "image_base64"
        case mealType = "meal_type"
        case loggedDate = "logged_date"
    }

    public init(text: String, imageBase64: String? = nil, mealType: MealType = .lunch, loggedDate: String? = nil) {
        self.text = text
        self.imageBase64 = imageBase64
        self.mealType = mealType
        self.loggedDate = loggedDate
    }
}

public struct AnalyzeMealResponse: Codable, Sendable, Equatable {
    public var items: [MealItem]
    public var totals: MacroNutrients
    public var micronutrients: [String: Double]
    public var warnings: [MealWarning]
    public var suggestedPatterns: [PatternSuggestion]
    public var notes: String
    public var analysisMode: String
    public var inputSource: MealInputSource

    enum CodingKeys: String, CodingKey {
        case items
        case totals
        case micronutrients
        case warnings
        case suggestedPatterns = "suggested_patterns"
        case notes
        case analysisMode = "analysis_mode"
        case inputSource = "input_source"
    }

    public init(
        items: [MealItem],
        totals: MacroNutrients,
        micronutrients: [String: Double],
        warnings: [MealWarning],
        suggestedPatterns: [PatternSuggestion],
        notes: String,
        analysisMode: String,
        inputSource: MealInputSource
    ) {
        self.items = items
        self.totals = totals
        self.micronutrients = micronutrients
        self.warnings = warnings
        self.suggestedPatterns = suggestedPatterns
        self.notes = notes
        self.analysisMode = analysisMode
        self.inputSource = inputSource
    }
}

public struct CreateMealRequest: Codable, Sendable, Equatable {
    public var loggedDate: String
    public var mealType: MealType
    public var rawInputText: String
    public var inputSource: MealInputSource
    public var items: [MealItem]
    public var notes: String
    public var warnings: [String]
    public var savePatterns: Bool

    enum CodingKeys: String, CodingKey {
        case loggedDate = "logged_date"
        case mealType = "meal_type"
        case rawInputText = "raw_input_text"
        case inputSource = "input_source"
        case items
        case notes
        case warnings
        case savePatterns = "save_patterns"
    }

    public init(
        loggedDate: String,
        mealType: MealType,
        rawInputText: String,
        inputSource: MealInputSource,
        items: [MealItem],
        notes: String = "",
        warnings: [String] = [],
        savePatterns: Bool = true
    ) {
        self.loggedDate = loggedDate
        self.mealType = mealType
        self.rawInputText = rawInputText
        self.inputSource = inputSource
        self.items = items
        self.notes = notes
        self.warnings = warnings
        self.savePatterns = savePatterns
    }
}
