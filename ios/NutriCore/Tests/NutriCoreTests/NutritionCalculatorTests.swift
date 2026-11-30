import Foundation
import Testing
@testable import NutriCore

struct NutritionCalculatorTests {
    @Test func bmiCategoriesAndHealthyRange() {
        let under = NutritionCalculator.calculateBMI(weightKg: 50, heightCm: 175)
        #expect(under.value == 16.3)
        #expect(under.category == "Дефицит массы")

        let normal = NutritionCalculator.calculateBMI(weightKg: 72, heightCm: 178)
        #expect(normal.value == 22.7)
        #expect(normal.category == "Норма")
        #expect(normal.healthyWeightMinKg < 72 && 72 < normal.healthyWeightMaxKg)

        let over = NutritionCalculator.calculateBMI(weightKg: 90, heightCm: 178)
        #expect(over.category == "Избыточная масса")
    }

    @Test func dailyPlanForGoalsAndFiber() {
        let cutProfile = UserProfile(sex: .male, age: 28, heightCm: 180, weightKg: 82, activityLevel: .moderate, goal: .cut)
        let maintainProfile = UserProfile(sex: .male, age: 28, heightCm: 180, weightKg: 82, activityLevel: .moderate, goal: .maintain)
        let bulkProfile = UserProfile(sex: .male, age: 28, heightCm: 180, weightKg: 82, activityLevel: .moderate, goal: .bulk)

        let cut = NutritionCalculator.calculateDailyPlan(profile: cutProfile)
        let maintain = NutritionCalculator.calculateDailyPlan(profile: maintainProfile)
        let bulk = NutritionCalculator.calculateDailyPlan(profile: bulkProfile)

        #expect(cut.targetMacros.calories < maintain.targetMacros.calories)
        #expect(maintain.targetMacros.calories < bulk.targetMacros.calories)
        #expect(cut.targetMacros.fiber >= 25.0)
        #expect(bulk.targetMacros.fiber >= cut.targetMacros.fiber)
    }

    @Test func vitaminAExcessDietAndWarnings() {
        let profile = UserProfile(
            sex: .male,
            age: 30,
            heightCm: 178,
            weightKg: 76,
            activityLevel: .moderate,
            goal: .maintain,
            vitaminPreferences: [VitaminPreference(vitaminKey: VitaminKey.vitaminA.rawValue, status: .excess)]
        )
        let plan = NutritionCalculator.calculateDailyPlan(profile: profile)
        let vitA = plan.vitaminTargets.first { $0.vitaminKey == VitaminKey.vitaminA.rawValue }
        #expect(vitA != nil)
        #expect(vitA?.status == .excess)
        #expect((vitA?.targetAmount ?? 9999) < (vitA?.baseRDI ?? 0))
        #expect(!(vitA?.foodsToAvoid.isEmpty ?? true))
        #expect(!(vitA?.foodsToPrefer.isEmpty ?? true))

        let warnings = NutritionCalculator.evaluateVitaminWarnings(
            itemMicronutrients: ["vitamin_a": 1200],
            currentDaily: [:],
            plan: plan
        )
        #expect(warnings.count == 1)
        #expect(warnings[0].level == "alert")
        #expect(warnings[0].vitaminKey == "vitamin_a")
    }

    @Test func bodyFatKatchMcArdleAndCalorieAdjustment() throws {
        let profile = UserProfile(
            sex: .male,
            age: 28,
            heightCm: 180,
            weightKg: 80,
            activityLevel: .moderate,
            goal: .cut,
            bodyFatPercent: 20,
            targetBodyFatPercent: 12,
            calorieAdjustment: -250
        )
        let plan = NutritionCalculator.calculateDailyPlan(profile: profile)
        #expect(plan.bmrFormula == "katch_mcardle")
        #expect(plan.bodyComposition?.fatMassKg == 16.0)
        #expect(plan.bodyComposition?.leanBodyMassKg == 64.0)
        #expect(plan.bodyComposition?.targetWeightKg == 72.7)
        #expect(plan.bodyComposition?.fatDeltaKg == -7.3)
        #expect(plan.bmr == 1752.0)
        #expect(plan.calorieAdjustment == -250)
        #expect(plan.targetMacros.calories == max(1000.0, plan.autoTargetCalories - 250))

        // Backward compatibility: decode legacy UserProfile JSON missing new fields
        let legacyJSON = """
        {
          "id": "u1",
          "display_name": "Артур",
          "sex": "male",
          "age": 28,
          "height_cm": 180,
          "weight_kg": 80,
          "activity_level": "moderate",
          "goal": "maintain",
          "vitamin_preferences": []
        }
        """
        let decoded = try JSONDecoder().decode(UserProfile.self, from: Data(legacyJSON.utf8))
        #expect(decoded.bodyFatPercent == nil)
        #expect(decoded.targetBodyFatPercent == nil)
        #expect(decoded.targetWeightKg == nil)
        #expect(decoded.calorieAdjustment == 0)
    }

    @Test func recompositionAndGoalForecasts() {
        let recompProfile = UserProfile(
            sex: .male,
            age: 27,
            heightCm: 180,
            weightKg: 80,
            activityLevel: .moderate,
            goal: .recomp,
            bodyFatPercent: 20,
            targetBodyFatPercent: 14
        )
        let recompPlan = NutritionCalculator.calculateDailyPlan(profile: recompProfile)
        #expect(recompPlan.autoTargetCalories.rounded() == (recompPlan.tdee * 0.92).rounded())
        #expect(recompPlan.targetMacros.protein >= 150)
        #expect(recompPlan.goalForecast?.status == "on_track")
        #expect((recompPlan.goalForecast?.weeklyFatChangeKg ?? 0) < 0)
        #expect((recompPlan.goalForecast?.weeklyMuscleChangeKg ?? 0) > 0)
        #expect(recompPlan.goalForecast?.estimatedDate != nil)

        let bulkProfile = UserProfile(
            sex: .male,
            age: 25,
            heightCm: 178,
            weightKg: 70,
            activityLevel: .moderate,
            goal: .bulk,
            targetWeightKg: 76
        )
        let bulkPlan = NutritionCalculator.calculateDailyPlan(profile: bulkProfile)
        #expect(bulkPlan.goalForecast?.status == "on_track")
        #expect((bulkPlan.goalForecast?.weeklyMuscleChangeKg ?? 0) > 0)

        let mismatch = UserProfile(
            sex: .male,
            age: 27,
            heightCm: 180,
            weightKg: 85,
            activityLevel: .moderate,
            goal: .cut,
            bodyFatPercent: 22,
            targetBodyFatPercent: 12,
            calorieAdjustment: 900
        )
        let mismatchPlan = NutritionCalculator.calculateDailyPlan(profile: mismatch)
        #expect(mismatchPlan.goalForecast?.status == "adjust_calories")
    }

    @Test func measurementAnalyzerAndSnapshotBackcompat() throws {
        let m1 = BodyMeasurement(
            id: "m1",
            measuredDate: "2026-11-01",
            weightKg: 82.0,
            bodyFatPercent: 20.0,
            waistCm: 88.0,
            note: "Старт"
        )
        let m2 = BodyMeasurement(
            id: "m2",
            measuredDate: "2026-11-29",
            weightKg: 80.5,
            bodyFatPercent: 17.5,
            waistCm: 84.5,
            note: "Неделя 4"
        )
        let summary = MeasurementAnalyzer.summarize([m2, m1])
        #expect(summary != nil)
        #expect(summary?.count == 2)
        #expect(summary?.weightDeltaKg == -1.5)
        #expect(summary?.bodyFatDeltaPercent == -2.5)
        #expect(summary?.leanMassDeltaKg == 0.8)
        #expect(summary?.waistDeltaCm == -3.5)
        #expect(summary?.daysSpan == 28)

        let legacySnapJSON = """
        {
          "deviceToken": "dev-1",
          "serverURL": "http://127.0.0.1:8000",
          "mealsByDate": {},
          "patterns": [],
          "groups": []
        }
        """
        let snap = try JSONDecoder().decode(AppSnapshot.self, from: Data(legacySnapJSON.utf8))
        #expect(snap.measurements.isEmpty)
        #expect(snap.deviceToken == "dev-1")

        let edemaEntry = BodyMeasurement(
            id: "m3",
            measuredDate: "2026-11-30",
            weightKg: 81.8,
            bodyFatPercent: 17.5,
            edemaLevel: .moderate,
            conditionTags: [MeasurementConditionTag.saltyFood.rawValue, MeasurementConditionTag.notFasted.rawValue]
        )
        #expect(edemaEntry.estimatedWaterOffsetKg == 1.7)
        #expect(edemaEntry.adjustedWeightKg == 80.1)

        let waterSummary = MeasurementAnalyzer.summarize([m1, edemaEntry])
        #expect(waterSummary?.hasWaterAdjustedEntries == true)
        #expect(waterSummary?.weightDeltaKg == -0.2)
        #expect(waterSummary?.adjustedWeightDeltaKg == -1.9)

        let legacyMeasJSON = """
        {
          "id": "old-m",
          "measured_date": "2026-11-05",
          "weight_kg": 80.0
        }
        """
        let oldMeas = try JSONDecoder().decode(BodyMeasurement.self, from: Data(legacyMeasJSON.utf8))
        #expect(oldMeas.edemaLevel == .none)
        #expect(oldMeas.adjustedWeightKg == 80.0)
    }
}
