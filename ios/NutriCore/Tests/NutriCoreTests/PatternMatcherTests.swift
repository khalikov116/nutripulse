import Testing
@testable import NutriCore

struct PatternMatcherTests {
    @Test func priceAndGramParsing() {
        #expect(PatternMatcher.parsePriceRub(from: "курица на 350₽") == 350)
        #expect(PatternMatcher.parsePriceRub(from: "курица 450 руб") == 450)
        #expect(PatternMatcher.parsePriceRub(from: "курица 299,5р") == 299.5)
        #expect(PatternMatcher.parsePriceYuan(from: "окорочка на 16.4 ¥") == 16.4)
        #expect(PatternMatcher.parsePriceYuan(from: "грудка 12 юаней") == 12.0)
        #expect(PatternMatcher.estimateEdibleGramsFromYuan(text: "куриная грудка 12 юаней", yuan: 12) == 300.0)
        #expect(PatternMatcher.estimateEdibleGramsFromYuan(text: "мясо на кости 16.4 юаня", yuan: 16.4) == 219.8)
        #expect(PatternMatcher.parseGrams(from: "гречка 150г") == 150)
        #expect(PatternMatcher.parseGrams(from: "рис 0.5 кг") == 500)
    }

    @Test func priceScalingWithChickenPattern() {
        let chicken = FoodPattern(
            id: "pat-chicken",
            name: "Курица из любимого кафе",
            aliases: ["курица", "грудка"],
            pricingMode: .byPrice,
            defaultGrams: 350,
            defaultPriceRub: 350,
            pricePerKgRub: 1000,
            caloriesPer100g: 120,
            proteinPer100g: 23,
            fatPer100g: 2.5,
            carbsPer100g: 0.5,
            fiberPer100g: 0,
            micronutrientsPer100g: ["vitamin_a": 5],
            useCount: 4
        )

        let matched = PatternMatcher.match(segment: "курица на 525₽", patterns: [chicken])
        #expect(matched != nil)
        #expect(matched?.matchedPatternId == "pat-chicken")
        #expect(matched?.grams == 525)
        #expect(matched?.priceRub == 525)
        #expect(matched?.calories == 630)
        #expect(matched?.protein == 120.8)
    }

    @Test func offlineFallbackAndFairAdherenceScoring() {
        let profile = UserProfile(sex: .male, age: 28, heightCm: 180, weightKg: 80, activityLevel: .moderate, goal: .cut)
        let plan = NutritionCalculator.calculateDailyPlan(profile: profile)
        let res = PatternMatcher.estimateLocalFallback(
            text: "печень 150г и гречка 200г",
            patterns: [],
            plan: plan
        )
        #expect(res.items.count == 2)
        #expect(res.totals.calories > 350)

        let cutScore = AdherenceScorer.score(
            consumed: MacroNutrients(calories: 2000, protein: 150, fat: 65, carbs: 200, fiber: 28),
            target: MacroNutrients(calories: 2000, protein: 150, fat: 65, carbs: 200, fiber: 28),
            goal: .cut
        )
        let bulkScore = AdherenceScorer.score(
            consumed: MacroNutrients(calories: 3200, protein: 160, fat: 90, carbs: 430, fiber: 40),
            target: MacroNutrients(calories: 3200, protein: 160, fat: 90, carbs: 430, fiber: 40),
            goal: .bulk
        )
        #expect(cutScore.totalScore == 100)
        #expect(bulkScore.totalScore == 100)
    }
}
