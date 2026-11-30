import SwiftUI
import NutriCore

struct OnboardingView: View {
    @Environment(AppStore.self) private var store

    @State private var step = 0
    @State private var displayName = ""
    @State private var sex: Sex = .male
    @State private var age = 27
    @State private var heightCm = 178.0
    @State private var weightKg = 76.0
    @State private var activityLevel: ActivityLevel = .moderate
    @State private var goal: NutritionGoal = .maintain
    @State private var knowsBodyFat = false
    @State private var bodyFatPercent = 18.0
    @State private var hasTargetBodyFat = true
    @State private var targetBodyFatPercent = 13.0
    @State private var hasTargetWeight = false
    @State private var targetWeightKg = 74.0
    @State private var vitaminStatuses: [VitaminKey: VitaminStatus] = [:]
    @State private var serverURL = "http://127.0.0.1:8000"

    private var previewProfile: UserProfile {
        let prefs = vitaminStatuses.compactMap { key, status -> VitaminPreference? in
            status == .normal ? nil : VitaminPreference(vitaminKey: key.rawValue, status: status)
        }
        return UserProfile(
            displayName: displayName.isEmpty ? "Атлет" : displayName,
            sex: sex,
            age: age,
            heightCm: heightCm,
            weightKg: weightKg,
            activityLevel: activityLevel,
            goal: goal,
            bodyFatPercent: knowsBodyFat ? bodyFatPercent : nil,
            targetBodyFatPercent: (knowsBodyFat && hasTargetBodyFat) ? targetBodyFatPercent : nil,
            targetWeightKg: hasTargetWeight ? targetWeightKg : nil,
            calorieAdjustment: 0,
            vitaminPreferences: prefs
        )
    }

    private var previewPlan: DailyNutritionPlan {
        NutritionCalculator.calculateDailyPlan(profile: previewProfile)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ProgressView(value: Double(step + 1), total: 3)
                    .tint(.accentColor)
                    .padding(.horizontal)
                    .padding(.top, 8)

                TabView(selection: $step) {
                    stepBodyParameters.tag(0)
                    stepVitamins.tag(1)
                    stepMultiplayerAndServer.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.snappy, value: step)

                bottomBar
            }
            .background(NutriTheme.groupedBackground)
            .navigationTitle("Добро пожаловать")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var stepBodyParameters: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ваши параметры и цель")
                        .font(.title2.bold())
                    Text("Рассчитаем ИМТ, дневную норму калорий, БЖУ и клетчатки.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 12) {
                    Picker("Пол", selection: $sex) {
                        ForEach(Sex.allCases) { item in
                            Text(item.titleRu).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    Stepper("Возраст: \(age) лет", value: $age, in: 14...95)
                    Divider()
                    HStack {
                        Text("Рост")
                        Spacer()
                        Text("\(Int(heightCm)) см").monospacedDigit().bold()
                    }
                    Slider(value: $heightCm, in: 135...220, step: 1)
                    Divider()
                    HStack {
                        Text("Вес")
                        Spacer()
                        Text(String(format: "%.1f кг", weightKg)).monospacedDigit().bold()
                    }
                    Slider(value: $weightKg, in: 38...180, step: 0.5)
                }
                .nutriCard()

                VStack(alignment: .leading, spacing: 12) {
                    Text("Активность")
                        .font(.headline)
                    Picker("Активность", selection: $activityLevel) {
                        ForEach(ActivityLevel.allCases) { level in
                            Text(level.titleRu).tag(level)
                        }
                    }
                    .pickerStyle(.menu)

                    Divider()
                    Text("Цель")
                        .font(.headline)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(NutritionGoal.allCases) { g in
                            let selected = goal == g
                            Button {
                                Haptics.impact(.light)
                                goal = g
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Image(systemName: g.symbol)
                                        Spacer()
                                        if selected {
                                            Image(systemName: "checkmark.circle.fill")
                                        }
                                    }
                                    .font(.subheadline)
                                    Text(g.titleRu)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(selected ? Color.accentColor.opacity(0.18) : NutriTheme.tertiaryBackground)
                                .foregroundStyle(selected ? Color.accentColor : .primary)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if goal == .recomp {
                        Text("Рекомпозиция: лёгкий дефицит (~−8%) и повышенный белок, чтобы сжигать жир и набирать мышцы одновременно.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Divider()
                    Toggle("Знаю свой процент жира", isOn: $knowsBodyFat.animation(.snappy))
                    if knowsBodyFat {
                        HStack {
                            Text("Текущий % жира")
                            Spacer()
                            Text(String(format: "%.1f%%", bodyFatPercent)).monospacedDigit().bold()
                        }
                        Slider(value: $bodyFatPercent, in: 5...50, step: 0.5)

                        Toggle("Указать желаемый % жира", isOn: $hasTargetBodyFat.animation(.snappy))
                        if hasTargetBodyFat {
                            HStack {
                                Text("Желаемый % жира")
                                Spacer()
                                Text(String(format: "%.1f%%", targetBodyFatPercent)).monospacedDigit().bold()
                            }
                            Slider(value: $targetBodyFatPercent, in: 5...40, step: 0.5)
                        }
                    }

                    Toggle("Указать целевой вес (кг)", isOn: $hasTargetWeight.animation(.snappy))
                    if hasTargetWeight {
                        HStack {
                            Text("Целевой вес")
                            Spacer()
                            Text(String(format: "%.1f кг", targetWeightKg)).monospacedDigit().bold()
                        }
                        Slider(value: $targetWeightKg, in: 40...150, step: 0.5)
                    }
                }
                .nutriCard()

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Индекс массы тела (ИМТ)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(String(format: "%.1f · %@", previewPlan.bmi.value, previewPlan.bmi.category))
                                .font(.headline)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("Норма дня")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("\(Int(previewPlan.targetMacros.calories)) ккал")
                                .font(.headline)
                                .foregroundStyle(NutriTheme.caloriesColor)
                        }
                    }
                    if let forecast = previewPlan.goalForecast {
                        Divider()
                        HStack(spacing: 6) {
                            Image(systemName: "calendar.badge.clock")
                                .foregroundStyle(Color.accentColor)
                            Text(forecast.headline)
                                .font(.caption.weight(.semibold))
                        }
                    }
                }
                .nutriCard()
            }
            .padding()
        }
    }

    private var stepVitamins: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Витамины по анализам")
                        .font(.title2.bold())
                    Text("Нажмите на нужный витамин, если его нужно снизить (например, при избытке витамина A) или повысить.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                LazyVStack(spacing: 10) {
                    ForEach(VitaminKey.allCases) { key in
                        let status = vitaminStatuses[key] ?? .normal
                        Button {
                            Haptics.impact(.light)
                            vitaminStatuses[key] = status.next()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: key.symbol)
                                    .font(.title3)
                                    .foregroundStyle(colorForStatus(status))
                                    .frame(width: 32)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(key.titleRu)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text("Нажмите для смены режима")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(status.shortTagRu)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(colorForStatus(status).opacity(0.15))
                                    .foregroundStyle(colorForStatus(status))
                                    .clipShape(Capsule())
                            }
                            .nutriCard(padding: 12)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
    }

    private var stepMultiplayerAndServer: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Профиль и сервер")
                        .font(.title2.bold())
                    Text("Имя увидят друзья в группах, а сервер нужен для ИИ-разбора фото и мультиплеера.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Ваше имя в группах")
                        .font(.headline)
                    TextField("Например: Никита", text: $displayName)
                        .textFieldStyle(.roundedBorder)
                }
                .nutriCard()

                VStack(alignment: .leading, spacing: 12) {
                    Text("Адрес сервера (можно изменить позже)")
                        .font(.headline)
                    TextField("http://127.0.0.1:8000", text: $serverURL)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text("На симуляторе используйте http://127.0.0.1:8000, а на реальном iPhone — локальный IP компьютера или туннель.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .nutriCard()
            }
            .padding()
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button("Назад") {
                    withAnimation { step -= 1 }
                }
                .buttonStyle(.bordered)
            }
            Spacer()
            if step < 2 {
                Button("Далее") {
                    withAnimation { step += 1 }
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button("Начать") {
                    Task {
                        await store.updateServerURL(serverURL)
                        await store.saveProfile(previewProfile)
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .background(.ultraThinMaterial)
    }

    private func colorForStatus(_ status: VitaminStatus) -> Color {
        switch status {
        case .normal: .secondary
        case .deficient: .blue
        case .excess: .orange
        }
    }
}
