import Foundation

public enum PatternPricingMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case byPrice = "by_price"
    case byGrams = "by_grams"
    case byUnit = "by_unit"

    public var id: String { rawValue }

    public var titleRu: String {
        switch self {
        case .byPrice: "По цене (₽)"
        case .byGrams: "По граммам (г)"
        case .byUnit: "По порциям"
        }
    }
}

public struct FoodPattern: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var aliases: [String]
    public var pricingMode: PatternPricingMode
    public var defaultGrams: Double
    public var defaultPriceRub: Double?
    public var pricePerKgRub: Double?
    public var caloriesPer100g: Double
    public var proteinPer100g: Double
    public var fatPer100g: Double
    public var carbsPer100g: Double
    public var fiberPer100g: Double
    public var micronutrientsPer100g: [String: Double]
    public var useCount: Int
    public var lastUsedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case aliases
        case pricingMode = "pricing_mode"
        case defaultGrams = "default_grams"
        case defaultPriceRub = "default_price_rub"
        case pricePerKgRub = "price_per_kg_rub"
        case caloriesPer100g = "calories_per_100g"
        case proteinPer100g = "protein_per_100g"
        case fatPer100g = "fat_per_100g"
        case carbsPer100g = "carbs_per_100g"
        case fiberPer100g = "fiber_per_100g"
        case micronutrientsPer100g = "micronutrients_per_100g"
        case useCount = "use_count"
        case lastUsedAt = "last_used_at"
    }

    public init(
        id: String = UUID().uuidString,
        name: String,
        aliases: [String] = [],
        pricingMode: PatternPricingMode = .byGrams,
        defaultGrams: Double = 150,
        defaultPriceRub: Double? = nil,
        pricePerKgRub: Double? = nil,
        caloriesPer100g: Double,
        proteinPer100g: Double,
        fatPer100g: Double,
        carbsPer100g: Double,
        fiberPer100g: Double = 0,
        micronutrientsPer100g: [String: Double] = [:],
        useCount: Int = 1,
        lastUsedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.aliases = aliases
        self.pricingMode = pricingMode
        self.defaultGrams = defaultGrams
        self.defaultPriceRub = defaultPriceRub
        self.pricePerKgRub = pricePerKgRub
        self.caloriesPer100g = caloriesPer100g
        self.proteinPer100g = proteinPer100g
        self.fatPer100g = fatPer100g
        self.carbsPer100g = carbsPer100g
        self.fiberPer100g = fiberPer100g
        self.micronutrientsPer100g = micronutrientsPer100g
        self.useCount = useCount
        self.lastUsedAt = lastUsedAt
    }

    public func grams(forPriceRub priceRub: Double) -> Double {
        if let perKg = pricePerKgRub, perKg > 0 {
            return max(10, ((priceRub / perKg) * 1000.0).rounded(toPlaces: 1))
        }
        if let defPrice = defaultPriceRub, defPrice > 0 {
            return max(10, (defaultGrams * (priceRub / defPrice)).rounded(toPlaces: 1))
        }
        return defaultGrams
    }

    public func macros(forGrams grams: Double) -> MacroNutrients {
        let factor = grams / 100.0
        return MacroNutrients(
            calories: (caloriesPer100g * factor).rounded(toPlaces: 1),
            protein: (proteinPer100g * factor).rounded(toPlaces: 1),
            fat: (fatPer100g * factor).rounded(toPlaces: 1),
            carbs: (carbsPer100g * factor).rounded(toPlaces: 1),
            fiber: (fiberPer100g * factor).rounded(toPlaces: 1)
        )
    }

    public func buildMealItem(grams: Double, priceRub: Double? = nil) -> MealItem {
        let factor = grams / 100.0
        let resolvedPrice = priceRub ?? (pricePerKgRub.map { (($0 * grams) / 1000.0).rounded(toPlaces: 1) })
        return MealItem(
            name: name,
            grams: grams.rounded(toPlaces: 1),
            priceRub: resolvedPrice,
            calories: (caloriesPer100g * factor).rounded(toPlaces: 1),
            protein: (proteinPer100g * factor).rounded(toPlaces: 1),
            fat: (fatPer100g * factor).rounded(toPlaces: 1),
            carbs: (carbsPer100g * factor).rounded(toPlaces: 1),
            fiber: (fiberPer100g * factor).rounded(toPlaces: 1),
            micronutrients: micronutrientsPer100g.mapValues { ($0 * factor).rounded(toPlaces: 2) },
            matchedPatternId: id
        )
    }
}

public struct FoodPatternInput: Codable, Sendable, Equatable {
    public var name: String
    public var aliases: [String]
    public var pricingMode: PatternPricingMode
    public var defaultGrams: Double
    public var defaultPriceRub: Double?
    public var pricePerKgRub: Double?
    public var caloriesPer100g: Double
    public var proteinPer100g: Double
    public var fatPer100g: Double
    public var carbsPer100g: Double
    public var fiberPer100g: Double
    public var micronutrientsPer100g: [String: Double]

    enum CodingKeys: String, CodingKey {
        case name
        case aliases
        case pricingMode = "pricing_mode"
        case defaultGrams = "default_grams"
        case defaultPriceRub = "default_price_rub"
        case pricePerKgRub = "price_per_kg_rub"
        case caloriesPer100g = "calories_per_100g"
        case proteinPer100g = "protein_per_100g"
        case fatPer100g = "fat_per_100g"
        case carbsPer100g = "carbs_per_100g"
        case fiberPer100g = "fiber_per_100g"
        case micronutrientsPer100g = "micronutrients_per_100g"
    }

    public init(
        name: String,
        aliases: [String] = [],
        pricingMode: PatternPricingMode = .byGrams,
        defaultGrams: Double = 150,
        defaultPriceRub: Double? = nil,
        pricePerKgRub: Double? = nil,
        caloriesPer100g: Double,
        proteinPer100g: Double,
        fatPer100g: Double,
        carbsPer100g: Double,
        fiberPer100g: Double = 0,
        micronutrientsPer100g: [String: Double] = [:]
    ) {
        self.name = name
        self.aliases = aliases
        self.pricingMode = pricingMode
        self.defaultGrams = defaultGrams
        self.defaultPriceRub = defaultPriceRub
        self.pricePerKgRub = pricePerKgRub
        self.caloriesPer100g = caloriesPer100g
        self.proteinPer100g = proteinPer100g
        self.fatPer100g = fatPer100g
        self.carbsPer100g = carbsPer100g
        self.fiberPer100g = fiberPer100g
        self.micronutrientsPer100g = micronutrientsPer100g
    }
}

public struct PatternSuggestion: Codable, Sendable, Equatable {
    public var name: String
    public var pricingMode: PatternPricingMode
    public var defaultGrams: Double
    public var defaultPriceRub: Double?
    public var pricePerKgRub: Double?
    public var caloriesPer100g: Double
    public var proteinPer100g: Double
    public var fatPer100g: Double
    public var carbsPer100g: Double
    public var fiberPer100g: Double
    public var micronutrientsPer100g: [String: Double]

    enum CodingKeys: String, CodingKey {
        case name
        case pricingMode = "pricing_mode"
        case defaultGrams = "default_grams"
        case defaultPriceRub = "default_price_rub"
        case pricePerKgRub = "price_per_kg_rub"
        case caloriesPer100g = "calories_per_100g"
        case proteinPer100g = "protein_per_100g"
        case fatPer100g = "fat_per_100g"
        case carbsPer100g = "carbs_per_100g"
        case fiberPer100g = "fiber_per_100g"
        case micronutrientsPer100g = "micronutrients_per_100g"
    }
}
