import SwiftUI
import NutriCore

struct ProfileSettingsView: View {
    @Environment(AppStore.self) private var store

    enum Field: Hashable {
        case bodyFat
        case targetBodyFat
        case targetWeight
        case customCalories
        case other
    }

    @State private var displayName = ""
    @State private var sex: Sex = .male
    @State private var age = 27
    @State private var heightCm = 178.0
    @State private var weightKg = 76.0
    @State private var activityLevel: ActivityLevel = .moderate
    @State private var goal: NutritionGoal = .maintain
    @State private var bodyFatText = ""
    @State private var targetBodyFatText = ""
    @State private var targetWeightText = ""
    @State private var calorieAdjustment = 0
    @State private var customCaloriesText = ""
    @State private var serverURL = ""
    @State private var showSavedBadge = false
    @FocusState private var focusedField: Field?

    private var parsedBodyFat: Double? {
        let cleaned = bodyFatText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let v = Double(cleaned), (3.0...65.0).contains(v) else { return nil }
        return v
    }

    private var parsedTargetBodyFat: Double? {
        let cleaned = targetBodyFatText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let v = Double(cleaned), (3.0...65.0).contains(v) else { return nil }
        return v
    }

    private var parsedTargetWeight: Double? {
        let cleaned = targetWeightText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let v = Double(cleaned), (30.0...300.0).contains(v) else { return nil }
        return v
    }

    private var draftProfile: UserProfile {
        var updated = store.profile ?? UserProfile()
        updated.displayName = displayName.isEmpty ? "Атлет" : displayName
        updated.sex = sex
        updated.age = age
        updated.heightCm = heightCm
        updated.weightKg = weightKg
        updated.activityLevel = activityLevel
        updated.goal = goal
        updated.bodyFatPercent = parsedBodyFat
        updated.targetBodyFatPercent = parsedTargetBodyFat
        updated.targetWeightKg = parsedTargetWeight
        updated.calorieAdjustment = calorieAdjustment
        return updated
    }

    private var draftPlan: DailyNutritionPlan {
        NutritionCalculator.calculateDailyPlan(profile: draftProfile)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Профиль") {
                    TextField("Имя в группах", text: $displayName)
                    Picker("Пол", selection: $sex) {
                        ForEach(Sex.allCases) { s in
                            Text(s.titleRu).tag(s)
                        }
                    }
                    Stepper("Возраст: \(age)", value: $age, in: 14...95)
                    HStack {
                        Text("Рост (см)")
                        Spacer()
                        TextField("178", value: $heightCm, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    HStack {
                        Text("Вес (кг)")
                        Spacer()
                        TextField("76", value: $weightKg, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    Picker("Активность", selection: $activityLevel) {
                        ForEach(ActivityLevel.allCases) { lvl in
                            Text(lvl.titleRu).tag(lvl)
                        }
                    }
                    Picker("Цель", selection: $goal) {
                        ForEach(NutritionGoal.allCases) { g in
                            Text(g.titleRu).tag(g)
                        }
                    }
                    if goal == .recomp {
                        Text("Лёгкий дефицит (~−8%) и высокий белок: жир уходит, а мышцы растут при силовых тренировках.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Состав тела и целевой вес (необязательно)") {
                    HStack {
                        Text("Процент жира (%)")
                        Spacer()
                        TextField("например 18", text: $bodyFatText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
                            .focused($focusedField, equals: .bodyFat)
                            .onChange(of: bodyFatText) { _, _ in
                                if focusedField != .customCalories {
                                    customCaloriesText = "\(Int(draftPlan.targetMacros.calories))"
                                }
                            }
                    }
                    HStack {
                        Text("Желаемый % жира (%)")
                        Spacer()
                        TextField("например 12", text: $targetBodyFatText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
                            .focused($focusedField, equals: .targetBodyFat)
                    }
                    HStack {
                        Text("Целевой вес (кг)")
                        Spacer()
                        TextField("например 75", text: $targetWeightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
                            .focused($focusedField, equals: .targetWeight)
                    }
                    if let comp = draftPlan.bodyComposition {
                        if let tw = comp.targetWeightKg {
                            Text("Сухая масса: \(String(format: "%.1f", comp.leanBodyMassKg)) кг · Целевой вес: \(String(format: "%.1f", tw)) кг")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Сухая масса: \(String(format: "%.1f", comp.leanBodyMassKg)) кг · Жир: \(String(format: "%.1f", comp.fatMassKg)) кг")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Если указать % жира, расчёт переключится на более точную формулу Кетча–МакАрдла.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Коррекция нормы калорий") {
                    HStack {
                        Text("Авторасчёт")
                        Spacer()
                        Text("\(Int(draftPlan.autoTargetCalories)) ккал")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    Stepper(value: $calorieAdjustment, in: -1500...1500, step: 50) {
                        HStack {
                            Text("Коррекция")
                            Spacer()
                            Text(calorieAdjustment == 0 ? "0 ккал" : (calorieAdjustment > 0 ? "+\(calorieAdjustment) ккал" : "\(calorieAdjustment) ккал"))
                                .foregroundStyle(calorieAdjustment == 0 ? Color.secondary : Color.accentColor)
                                .monospacedDigit()
                        }
                    }
                    .onChange(of: calorieAdjustment) { _, _ in
                        if focusedField != .customCalories {
                            customCaloriesText = "\(Int(draftPlan.targetMacros.calories))"
                        }
                    }

                    HStack {
                        Text("Итоговая норма (ккал)")
                        Spacer()
                        TextField("\(Int(draftPlan.targetMacros.calories))", text: $customCaloriesText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 100)
                            .focused($focusedField, equals: .customCalories)
                            .onChange(of: customCaloriesText) { _, newVal in
                                guard focusedField == .customCalories else { return }
                                if let desired = Int(newVal.trimmingCharacters(in: .whitespaces)), desired >= 1000 {
                                    let diff = desired - Int(draftPlan.autoTargetCalories)
                                    let clamped = max(-1500, min(1500, diff))
                                    if clamped != calorieAdjustment {
                                        calorieAdjustment = clamped
                                    }
                                }
                            }
                    }

                    if calorieAdjustment != 0 {
                        Button("Сбросить коррекцию к автонорме") {
                            focusedField = nil
                            calorieAdjustment = 0
                            customCaloriesText = "\(Int(draftPlan.autoTargetCalories))"
                        }
                    }
                }

                Section {
                    HStack {
                        Button("Сохранить параметры") {
                            commitAndSave()
                        }
                        .font(.headline)

                        Spacer()

                        if showSavedBadge {
                            Label("Сохранено", systemImage: "checkmark.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.green)
                        }
                    }
                }

                Section("Привычки и паттерны") {
                    NavigationLink {
                        PatternsListView()
                            .environment(store)
                    } label: {
                        HStack {
                            Label("Сохранённые блюда и цены", systemImage: "tray.full.fill")
                            Spacer()
                            Text("\(store.patterns.count)")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Сервер (ваш ноутбук + Gemini AI)") {
                    TextField("http://127.0.0.1:8000", text: $serverURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    HStack {
                        Button("Проверить и сохранить") {
                            Task { await store.updateServerURL(serverURL) }
                        }
                        Spacer()
                        connectionBadge
                    }

                    Text("Для iPhone по домашнему Wi-Fi укажите локальный IP ноутбука (например, http://192.168.1.50:8000), а для интернета — HTTPS-адрес Cloudflare Tunnel.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Профиль")
            .onAppear {
                loadFields()
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Готово") {
                        focusedField = nil
                    }
                }
            }
        }
    }

    private func commitAndSave() {
        if let desired = Int(customCaloriesText.trimmingCharacters(in: .whitespaces)), desired >= 1000 {
            let autoTarget = Int(draftPlan.autoTargetCalories)
            let diff = desired - autoTarget
            calorieAdjustment = max(-1500, min(1500, diff))
        }
        focusedField = nil
        let profileToSave = draftProfile
        customCaloriesText = "\(Int(NutritionCalculator.calculateDailyPlan(profile: profileToSave).targetMacros.calories))"
        Task {
            await store.saveProfile(profileToSave)
            withAnimation { showSavedBadge = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                withAnimation { showSavedBadge = false }
            }
        }
    }

    @ViewBuilder
    private var connectionBadge: some View {
        switch store.connectionState {
        case .checking:
            ProgressView()
        case .connected(let gemini):
            Label(gemini ? "Онлайн (Gemini)" : "Онлайн (без ключа)", systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
        case .offline:
            Label("Недоступен", systemImage: "xmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
        case .unknown:
            EmptyView()
        }
    }

    private func loadFields() {
        let p = store.profile ?? UserProfile()
        displayName = p.displayName
        sex = p.sex
        age = p.age
        heightCm = p.heightCm
        weightKg = p.weightKg
        activityLevel = p.activityLevel
        goal = p.goal
        bodyFatText = p.bodyFatPercent.map { String(format: "%.1f", $0).replacingOccurrences(of: ".0", with: "") } ?? ""
        targetBodyFatText = p.targetBodyFatPercent.map { String(format: "%.1f", $0).replacingOccurrences(of: ".0", with: "") } ?? ""
        targetWeightText = p.targetWeightKg.map { String(format: "%.1f", $0).replacingOccurrences(of: ".0", with: "") } ?? ""
        calorieAdjustment = p.calorieAdjustment
        let plan = NutritionCalculator.calculateDailyPlan(profile: p)
        customCaloriesText = "\(Int(plan.targetMacros.calories))"
        serverURL = store.serverURL
    }
}
