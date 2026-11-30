import Foundation

public enum AdherenceScorer {
    private static func bandScore(actual: Double, target: Double, tolerance: Double, slope: Double) -> Int {
        guard target > 0 else { return 100 }
        let diffRatio = abs(actual - target) / target
        if diffRatio <= tolerance { return 100 }
        let raw = 100.0 - (diffRatio - tolerance) * slope
        return max(0, min(100, Int(raw.rounded())))
    }

    public static func score(
        consumed: MacroNutrients,
        target: MacroNutrients,
        goal: NutritionGoal
    ) -> AdherenceBreakdown {
        if consumed.calories <= 0 && consumed.protein <= 0 && consumed.carbs <= 0 && consumed.fat <= 0 {
            return AdherenceBreakdown(totalScore: 0, caloriesScore: 0, proteinScore: 0, balanceScore: 0, fiberScore: 0)
        }

        let calTarget = max(target.calories, 1.0)
        let calDiff = (consumed.calories - calTarget) / calTarget
        let caloriesScore: Int
        if abs(calDiff) <= 0.08 {
            caloriesScore = 100
        } else if goal == .cut && calDiff >= -0.18 && calDiff < -0.08 {
            caloriesScore = max(75, Int((100.0 - abs(calDiff + 0.08) * 140.0).rounded()))
        } else if goal == .recomp && calDiff >= -0.12 && calDiff < -0.08 {
            caloriesScore = max(82, Int((100.0 - abs(calDiff + 0.08) * 120.0).rounded()))
        } else if goal == .bulk && calDiff > 0.08 && calDiff <= 0.18 {
            caloriesScore = max(75, Int((100.0 - abs(calDiff - 0.08) * 140.0).rounded()))
        } else {
            caloriesScore = max(0, min(100, Int((100.0 - (abs(calDiff) - 0.08) * 175.0).rounded())))
        }

        let protRatio = consumed.protein / max(target.protein, 1.0)
        let proteinScore: Int
        if protRatio >= 0.90 && protRatio <= 1.40 {
            proteinScore = 100
        } else if protRatio < 0.90 {
            proteinScore = max(0, Int(((protRatio / 0.90) * 100.0).rounded()))
        } else {
            proteinScore = max(60, Int((100.0 - (protRatio - 1.40) * 80.0).rounded()))
        }

        let fatScore = bandScore(actual: consumed.fat, target: target.fat, tolerance: 0.15, slope: 140.0)
        let carbsScore = bandScore(actual: consumed.carbs, target: target.carbs, tolerance: 0.15, slope: 140.0)
        let balanceScore = Int((Double(fatScore + carbsScore) / 2.0).rounded())

        let fiberRatio = consumed.fiber / max(target.fiber, 1.0)
        let fiberScore = fiberRatio >= 0.85 ? 100 : max(0, Int(((fiberRatio / 0.85) * 100.0).rounded()))

        let total = Int(
            (Double(caloriesScore) * 0.45
             + Double(proteinScore) * 0.25
             + Double(balanceScore) * 0.20
             + Double(fiberScore) * 0.10).rounded()
        )
        return AdherenceBreakdown(
            totalScore: max(0, min(100, total)),
            caloriesScore: caloriesScore,
            proteinScore: proteinScore,
            balanceScore: balanceScore,
            fiberScore: fiberScore
        )
    }

    public static func calculateStreak(
        dateScores: [String: Int],
        referenceDate: Date = Date(),
        threshold: Int = 80
    ) -> Int {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"

        let calendar = Calendar(identifier: .gregorian)
        var cursor = referenceDate
        let todayKey = formatter.string(from: cursor)
        if (dateScores[todayKey] ?? 0) < threshold {
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }

        var streak = 0
        while true {
            let key = formatter.string(from: cursor)
            if (dateScores[key] ?? 0) >= threshold {
                streak += 1
                guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
                cursor = prev
            } else {
                break
            }
        }
        return streak
    }
}
