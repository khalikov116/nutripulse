import Foundation
import Testing
@testable import NutriCore

struct WellnessAnalyzerTests {
    @Test func activityAdviceCutVsBulkAndLowActivity() {
        let cutProfile = UserProfile(activityLevel: .moderate, goal: .cut)
        let cutPlan = NutritionCalculator.calculateDailyPlan(profile: cutProfile)
        // Baseline moderate = 550 active kcal. Burn 950 -> extra +400 kcal.
        let highDay = DailyWellnessLog(logDate: "2026-11-30", steps: 14500, activeCalories: 950)
        let cutAdvice = WellnessAnalyzer.evaluateActivity(log: highDay, profile: cutProfile, plan: cutPlan)
        #expect(cutAdvice.shouldIncreaseCalories == true)
        #expect(cutAdvice.recommendedDeltaKcal >= 150 && cutAdvice.recommendedDeltaKcal <= 350)

        let bulkProfile = UserProfile(activityLevel: .moderate, goal: .bulk)
        let bulkPlan = NutritionCalculator.calculateDailyPlan(profile: bulkProfile)
        let bulkAdvice = WellnessAnalyzer.evaluateActivity(log: highDay, profile: bulkProfile, plan: bulkPlan)
        #expect(bulkAdvice.shouldIncreaseCalories == true)
        #expect(bulkAdvice.recommendedDeltaKcal == 400)

        let lazyDay = DailyWellnessLog(logDate: "2026-11-30", steps: 2000, activeCalories: 150)
        let lowAdvice = WellnessAnalyzer.evaluateActivity(log: lazyDay, profile: cutProfile, plan: cutPlan)
        #expect(lowAdvice.shouldIncreaseCalories == false)
        #expect(lowAdvice.recommendedDeltaKcal == 0)
    }

    @Test func waterRetentionRiskCalculation() {
        let profile = UserProfile(activityLevel: .moderate, goal: .recomp)
        let calmDay = DailyWellnessLog(logDate: "2026-11-30", steps: 8500, activeCalories: 550, sleepHours: 8.0, sleepQuality: 5, stressLevel: 1)
        let calmRisk = WellnessAnalyzer.evaluateWaterRetention(log: calmDay, profile: profile)
        #expect(calmRisk.level == "low")
        #expect(calmRisk.chancePercent < 35)

        let roughDay = DailyWellnessLog(
            logDate: "2026-11-30",
            steps: 11000,
            activeCalories: 700,
            sleepHours: 5.0,
            sleepQuality: 2,
            stressLevel: 4,
            muscleSoreness: true,
            saltyOrLateMeal: true
        )
        let highRisk = WellnessAnalyzer.evaluateWaterRetention(log: roughDay, profile: profile)
        #expect(highRisk.level == "high")
        #expect(highRisk.chancePercent >= 65)
        #expect(highRisk.reasons.count >= 4)
    }

    @Test func parseHealthSyncURLAndStretchRoutines() throws {
        let url = try #require(URL(string: "nutripulse://health-sync?steps=11500&active_kcal=720&sleep_h=6,5&rhr=60&date=2026-11-30"))
        let parsed = WellnessAnalyzer.parseHealthSyncURL(url)
        #expect(parsed != nil)
        #expect(parsed?.steps == 11500)
        #expect(parsed?.activeCalories == 720)
        #expect(parsed?.sleepHours == 6.5)
        #expect(parsed?.restingHr == 60)
        #expect(parsed?.source == "watch_shortcut")

        #expect(WellnessAnalyzer.defaultStretchRoutines.count == 3)
        #expect(WellnessAnalyzer.defaultStretchRoutines.allSatisfy { !$0.exercises.isEmpty })
    }
}
