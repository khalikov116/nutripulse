import SwiftUI
import Charts
import NutriCore

struct DietPlanView: View {
    @Environment(AppStore.self) private var store
    @State private var expandedVitaminKey: String?
    @State private var adjustmentDraft: Double = 0
    @State private var didSyncDraft = false

    private var plan: DailyNutritionPlan { store.dailyPlan }

    private var previewPlan: DailyNutritionPlan {
        var p = store.profile ?? UserProfile()
        p.calorieAdjustment = Int(adjustmentDraft.rounded())
        return NutritionCalculator.calculateDailyPlan(profile: p)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    BMIGaugeView(bmi: plan.bmi)
                    bodyCompositionCard
                    dailyNormCard
                    if let forecast = previewPlan.goalForecast {
                        goalForecastCard(forecast)
                    }
                    MeasurementsSectionCard()
                    historyChartCard
                    vitaminsDietSection
                }
                .padding()
            }
            .background(NutriTheme.groupedBackground)
            .navigationTitle("Диета и витамины")
            .onAppear {
                if !didSyncDraft {
                    didSyncDraft = true
                    adjustmentDraft = Double(store.profile?.calorieAdjustment ?? 0)
                }
            }
            .onChange(of: store.profile?.calorieAdjustment) { _, newValue in
                if let newValue {
                    adjustmentDraft = Double(newValue)
                }
            }
            .refreshable {
                await store.refreshAllFromServer()
            }
        }
    }

    @ViewBuilder
    private var bodyCompositionCard: some View {
        if let comp = plan.bodyComposition {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Состав тела")
                        .font(.headline)
                    Spacer()
                    Text("Жир \(String(format: "%.1f", comp.bodyFatPercent))%")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.orange.opacity(0.16))
                        .foregroundStyle(.orange)
                        .clipShape(Capsule())
                }

                HStack(spacing: 12) {
                    NormMetricBox(
                        title: "Сухая масса",
                        value: String(format: "%.1f", comp.leanBodyMassKg),
                        unit: "кг",
                        color: .blue
                    )
                    NormMetricBox(
                        title: "Масса жира",
                        value: String(format: "%.1f", comp.fatMassKg),
                        unit: "кг",
                        color: .orange
                    )
                    if let targetBF = comp.targetBodyFatPercent,
                       let targetWeight = comp.targetWeightKg {
                        NormMetricBox(
                            title: "Цель \(String(format: "%.0f", targetBF))%",
                            value: String(format: "%.1f", targetWeight),
                            unit: "кг",
                            color: .green
                        )
                    }
                }

                if let targetBF = comp.targetBodyFatPercent,
                   let targetWeight = comp.targetWeightKg,
                   let delta = comp.fatDeltaKg {
                    let sign = delta >= 0 ? "+" : ""
                    Text("Чтобы достичь \(String(format: "%.1f", targetBF))% жира при сохранении мышц, ориентир по весу: \(String(format: "%.1f", targetWeight)) кг (\(sign)\(String(format: "%.1f", delta)) кг).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .nutriCard()
        } else {
            HStack(spacing: 12) {
                Image(systemName: "figure.arms.open")
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Состав тела не задан")
                        .font(.subheadline.weight(.semibold))
                    Text("Укажите текущий и желаемый % жира в Профиле — тогда расчёт переключится на формулу Кетча–МакАрдла и покажет целевой вес.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .nutriCard(padding: 14)
        }
    }

    private var dailyNormCard: some View {
        let currentAdj = Int(adjustmentDraft.rounded())

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Дневная норма")
                    .font(.headline)
                Spacer()
                if let goal = store.profile?.goal {
                    Label(goal.titleRu, systemImage: goal.symbol)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.accentColor.opacity(0.15))
                        .foregroundStyle(Color.accentColor)
                        .clipShape(Capsule())
                }
            }

            HStack(spacing: 12) {
                NormMetricBox(title: "Цель", value: "\(Int(previewPlan.targetMacros.calories))", unit: "ккал", color: NutriTheme.caloriesColor)
                NormMetricBox(title: "Белки", value: "\(Int(previewPlan.targetMacros.protein))", unit: "г", color: NutriTheme.proteinColor)
                NormMetricBox(title: "Жиры", value: "\(Int(previewPlan.targetMacros.fat))", unit: "г", color: NutriTheme.fatColor)
                NormMetricBox(title: "Углев.", value: "\(Int(previewPlan.targetMacros.carbs))", unit: "г", color: NutriTheme.carbsColor)
                NormMetricBox(title: "Клетч.", value: "\(Int(previewPlan.targetMacros.fiber))", unit: "г", color: NutriTheme.fiberColor)
            }

            let formulaTitle = previewPlan.bmrFormula == "katch_mcardle" ? "Кетч–МакАрдл" : "Миффлин–Сан-Жеор"
            Text("BMR (\(formulaTitle)): \(Int(previewPlan.bmr)) ккал · TDEE: \(Int(previewPlan.tdee)) ккал · Автонорма: \(Int(previewPlan.autoTargetCalories)) ккал.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Коррекция нормы калорий")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(currentAdj == 0 ? "Авто (0)" : (currentAdj > 0 ? "+\(currentAdj) ккал" : "\(currentAdj) ккал"))
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background((currentAdj == 0 ? Color.secondary : Color.accentColor).opacity(0.15))
                        .foregroundStyle(currentAdj == 0 ? .secondary : Color.accentColor)
                        .clipShape(Capsule())
                }

                Slider(value: $adjustmentDraft, in: -800...800, step: 50) {
                    Text("Коррекция")
                } onEditingChanged: { editing in
                    if !editing {
                        Haptics.impact(.light)
                        Task { await store.updateCalorieAdjustment(Int(adjustmentDraft.rounded())) }
                    }
                }

                HStack(spacing: 10) {
                    Button("-50") {
                        Haptics.impact(.light)
                        let next = max(-1500, currentAdj - 50)
                        adjustmentDraft = Double(next)
                        Task { await store.updateCalorieAdjustment(next) }
                    }
                    .buttonStyle(.bordered)

                    Button("+50") {
                        Haptics.impact(.light)
                        let next = min(1500, currentAdj + 50)
                        adjustmentDraft = Double(next)
                        Task { await store.updateCalorieAdjustment(next) }
                    }
                    .buttonStyle(.bordered)

                    Spacer()

                    if currentAdj != 0 {
                        Button("Сбросить") {
                            Haptics.impact(.light)
                            adjustmentDraft = 0
                            Task { await store.updateCalorieAdjustment(0) }
                        }
                        .font(.subheadline)
                    }
                }
            }
        }
        .nutriCard()
    }

    private func goalForecastCard(_ forecast: GoalForecast) -> some View {
        let badgeColor: Color = switch forecast.status {
        case "achieved": .green
        case "on_track": Color.accentColor
        case "adjust_calories": .orange
        default: .secondary
        }
        let statusLabel: String = switch forecast.status {
        case "achieved": "Достигнуто"
        case "on_track": "По плану"
        case "adjust_calories": "Нужна коррекция"
        default: "Темп"
        }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Прогноз достижения цели", systemImage: "calendar.badge.clock")
                    .font(.headline)
                Spacer()
                Text(statusLabel)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(badgeColor.opacity(0.16))
                    .foregroundStyle(badgeColor)
                    .clipShape(Capsule())
            }

            HStack(alignment: .firstTextBaseline) {
                Text(forecast.headline)
                    .font(.title3.bold())
                Spacer()
                if let estDate = forecast.estimatedDate, forecast.status == "on_track" {
                    Text(formatRuDate(estDate))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
            }

            HStack(spacing: 10) {
                NormMetricBox(
                    title: "Жир/нед",
                    value: String(format: "%+.2f", forecast.weeklyFatChangeKg),
                    unit: "кг",
                    color: forecast.weeklyFatChangeKg <= 0 ? .green : .orange
                )
                if forecast.weeklyMuscleChangeKg > 0 {
                    NormMetricBox(
                        title: "Мышцы/нед",
                        value: String(format: "+%.2f", forecast.weeklyMuscleChangeKg),
                        unit: "кг",
                        color: .blue
                    )
                }
                NormMetricBox(
                    title: "Баланс/день",
                    value: "\(Int(forecast.dailyCalorieDelta) >= 0 ? "+" : "")\(Int(forecast.dailyCalorieDelta))",
                    unit: "ккал",
                    color: .purple
                )
            }

            Text(forecast.advice)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .nutriCard()
    }

    private func formatRuDate(_ isoDate: String) -> String {
        let parser = DateFormatter()
        parser.calendar = Calendar(identifier: .gregorian)
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: isoDate) else { return isoDate }

        let out = DateFormatter()
        out.locale = Locale(identifier: "ru_RU")
        out.dateFormat = "d MMMM yyyy"
        return out.string(from: date)
    }

    private var historyChartCard: some View {
        let points = store.local14DayHistory
        return VStack(alignment: .leading, spacing: 12) {
            Text("Калории за 14 дней")
                .font(.headline)

            Chart {
                ForEach(points) { point in
                    BarMark(
                        x: .value("День", shortDayLabel(point.date)),
                        y: .value("Ккал", point.calories)
                    )
                    .foregroundStyle(point.adherenceScore >= 80 ? Color.green : Color.accentColor.opacity(0.6))
                    .cornerRadius(4)
                }
                if let target = points.last?.targetCalories, target > 0 {
                    RuleMark(y: .value("Норма", target))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .foregroundStyle(.orange)
                }
            }
            .frame(height: 170)
        }
        .nutriCard()
    }

    private var vitaminsDietSection: some View {
        let progressMap = Dictionary(uniqueKeysWithValues: store.vitaminProgressForSelectedDate.map { ($0.vitaminKey, $0) })

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Витаминный баланс и диета")
                    .font(.headline)
                Text("Отметьте витамины в избытке (чтобы снизить их через рацион) или в дефиците. Нажмите на карточку, чтобы увидеть рекомендации по продуктам.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach(plan.vitaminTargets) { target in
                let isExpanded = expandedVitaminKey == target.vitaminKey
                let progress = progressMap[target.vitaminKey]
                let vitKey = VitaminKey(rawValue: target.vitaminKey)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: target.symbol)
                            .foregroundStyle(statusColor(target.status))
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(target.titleRu)
                                .font(.subheadline.weight(.semibold))
                            if let p = progress {
                                Text("Сегодня: \(String(format: "%.1f", p.consumed)) / \(String(format: "%.0f", target.targetAmount)) \(target.unit)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(p.isOverLimit ? .red : .secondary)
                            }
                        }

                        Spacer()

                        if let vitKey {
                            Menu {
                                ForEach(VitaminStatus.allCases) { st in
                                    Button {
                                        Task { await store.setVitaminStatus(vitKey, status: st) }
                                    } label: {
                                        if target.status == st {
                                            Label(st.titleRu, systemImage: "checkmark")
                                        } else {
                                            Text(st.titleRu)
                                        }
                                    }
                                }
                            } label: {
                                Text(target.status.shortTagRu)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(statusColor(target.status).opacity(0.15))
                                    .foregroundStyle(statusColor(target.status))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.snappy) {
                            expandedVitaminKey = isExpanded ? nil : target.vitaminKey
                        }
                    }

                    if isExpanded || target.status != .normal {
                        Text(target.dietaryNote)
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if !target.foodsToAvoid.isEmpty {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Ограничить / убрать:")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.orange)
                                ForEach(target.foodsToAvoid, id: \.self) { item in
                                    Text("• \(item)")
                                        .font(.caption)
                                }
                            }
                        }

                        if !target.foodsToPrefer.isEmpty {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Чем заменить / добавить:")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.green)
                                ForEach(target.foodsToPrefer, id: \.self) { item in
                                    Text("• \(item)")
                                        .font(.caption)
                                }
                            }
                        }
                    }
                }
                .nutriCard(padding: 14)
            }
        }
    }

    private func statusColor(_ status: VitaminStatus) -> Color {
        switch status {
        case .normal: .secondary
        case .deficient: .blue
        case .excess: .orange
        }
    }

    private func shortDayLabel(_ isoDate: String) -> String {
        String(isoDate.suffix(2))
    }
}

private struct NormMetricBox: View {
    let title: String
    let value: String
    let unit: String
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(color)
            Text(unit)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(NutriTheme.tertiaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
