import SwiftUI
import NutriCore

struct MacroRingsCard: View {
    let consumed: MacroNutrients
    let target: MacroNutrients
    let adherence: AdherenceBreakdown
    let streakDays: Int

    private var calorieProgress: Double {
        guard target.calories > 0 else { return 0 }
        return min(1.3, consumed.calories / target.calories)
    }

    private var remainingCalories: Int {
        Int((target.calories - consumed.calories).rounded())
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(NutriTheme.caloriesColor.opacity(0.18), lineWidth: 14)
                    Circle()
                        .trim(from: 0, to: min(1.0, calorieProgress))
                        .stroke(
                            calorieProgress > 1.08 ? NutriTheme.warningColor : NutriTheme.caloriesColor,
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.snappy, value: calorieProgress)

                    VStack(spacing: 2) {
                        Text("\(Int(consumed.calories.rounded()))")
                            .font(.title2.bold().monospacedDigit())
                        Text("из \(Int(target.calories.rounded()))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("ккал")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 118, height: 118)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Label("\(adherence.totalScore)%", systemImage: "target")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.accentColor.opacity(0.15))
                            .foregroundStyle(Color.accentColor)
                            .clipShape(Capsule())

                        if streakDays > 0 {
                            Label("\(streakDays) дн.", systemImage: "flame.fill")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.orange.opacity(0.16))
                                .foregroundStyle(.orange)
                                .clipShape(Capsule())
                        }
                    }

                    Text(remainingCalories >= 0 ? "Осталось \(remainingCalories) ккал" : "Превышение на \(-remainingCalories) ккал")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(remainingCalories >= 0 ? .primary : NutriTheme.warningColor)

                    Text("Точность КБЖУ учитывается в рейтинге друзей независимо от вашей цели.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            Divider()

            VStack(spacing: 10) {
                MacroProgressRow(title: "Белки", value: consumed.protein, target: target.protein, unit: "г", color: NutriTheme.proteinColor)
                MacroProgressRow(title: "Жиры", value: consumed.fat, target: target.fat, unit: "г", color: NutriTheme.fatColor)
                MacroProgressRow(title: "Углеводы", value: consumed.carbs, target: target.carbs, unit: "г", color: NutriTheme.carbsColor)
                MacroProgressRow(title: "Клетчатка", value: consumed.fiber, target: target.fiber, unit: "г", color: NutriTheme.fiberColor)
            }
        }
        .nutriCard()
    }
}

private struct MacroProgressRow: View {
    let title: String
    let value: Double
    let target: Double
    let unit: String
    let color: Color

    private var ratio: Double {
        guard target > 0 else { return 0 }
        return min(1.0, value / target)
    }

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text("\(Int(value.rounded())) / \(Int(target.rounded())) \(unit)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(color.opacity(0.16))
                    Capsule()
                        .fill(color)
                        .frame(width: geo.size.width * ratio)
                        .animation(.snappy, value: ratio)
                }
            }
            .frame(height: 8)
        }
    }
}
