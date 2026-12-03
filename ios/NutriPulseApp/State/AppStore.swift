import Foundation
import Observation
import NutriCore
#if canImport(UIKit)
import UIKit
#endif

enum ServerConnectionState: Equatable {
    case unknown
    case checking
    case connected(geminiConfigured: Bool)
    case offline(String)
}

@MainActor
@Observable
final class AppStore {
    private let cacheStore = LocalCacheStore()
    private let apiClient = NutriAPIClient()

    var isLoaded = false
    var deviceToken: String = UUID().uuidString
    var serverURL: String = "http://127.0.0.1:8000"
    var connectionState: ServerConnectionState = .unknown

    var profile: UserProfile?
    var selectedDate: Date = Date()
    var mealsByDate: [String: [MealLog]] = [:]
    var patterns: [FoodPattern] = []
    var groups: [GroupSummary] = []
    var measurements: [BodyMeasurement] = []
    var wellnessByDate: [String: DailyWellnessLog] = [:]
    var postureSettings = PostureReminderSettings()
    var selectedGroupLeaderboard: GroupLeaderboard?
    var historyPoints: [DayHistoryPoint] = []

    var isSyncing = false
    var lastErrorMessage: String?

    init() {
        Task {
            await loadFromCacheAndSync()
        }
    }

    static func dateKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    var selectedDateKey: String {
        Self.dateKey(for: selectedDate)
    }

    var dailyPlan: DailyNutritionPlan {
        NutritionCalculator.calculateDailyPlan(profile: profile ?? UserProfile())
    }

    var mealsForSelectedDate: [MealLog] {
        mealsByDate[selectedDateKey] ?? []
    }

    var totalsForSelectedDate: MacroNutrients {
        mealsForSelectedDate.reduce(MacroNutrients.zero) { acc, meal in
            acc + meal.totals
        }
    }

    var micronutrientsForSelectedDate: [String: Double] {
        var result: [String: Double] = [:]
        for meal in mealsForSelectedDate {
            for (k, v) in meal.micronutrients {
                result[k] = ((result[k] ?? 0) + v).rounded(toPlaces: 2)
            }
        }
        return result
    }

    var adherenceForSelectedDate: AdherenceBreakdown {
        AdherenceScorer.score(
            consumed: totalsForSelectedDate,
            target: dailyPlan.targetMacros,
            goal: profile?.goal ?? .maintain
        )
    }

    var streakDays: Int {
        var dateScores: [String: Int] = [:]
        let target = dailyPlan.targetMacros
        let goal = profile?.goal ?? .maintain
        for (dateStr, meals) in mealsByDate {
            let consumed = meals.reduce(MacroNutrients.zero) { $0 + $1.totals }
            dateScores[dateStr] = AdherenceScorer.score(consumed: consumed, target: target, goal: goal).totalScore
        }
        return AdherenceScorer.calculateStreak(dateScores: dateScores, referenceDate: selectedDate)
    }

    var vitaminProgressForSelectedDate: [VitaminProgress] {
        NutritionCalculator.buildVitaminProgress(dailyMicros: micronutrientsForSelectedDate, plan: dailyPlan)
    }

    var vitaminWarningsForSelectedDate: [MealWarning] {
        NutritionCalculator.evaluateVitaminWarnings(
            itemMicronutrients: micronutrientsForSelectedDate,
            currentDaily: [:],
            plan: dailyPlan
        )
    }

    var todayWellness: DailyWellnessLog {
        let key = Self.dateKey(for: Date())
        return wellnessByDate[key] ?? DailyWellnessLog(logDate: key)
    }

    var todayActivityAdvice: ActivityAdvice {
        WellnessAnalyzer.evaluateActivity(
            log: todayWellness,
            profile: profile ?? UserProfile(),
            plan: dailyPlan
        )
    }

    var todayWaterRetentionRisk: WaterRetentionRisk {
        WellnessAnalyzer.evaluateWaterRetention(
            log: todayWellness,
            profile: profile ?? UserProfile()
        )
    }

    var local14DayHistory: [DayHistoryPoint] {
        if !historyPoints.isEmpty {
            return historyPoints
        }
        let calendar = Calendar(identifier: .gregorian)
        let target = dailyPlan.targetMacros
        let goal = profile?.goal ?? .maintain
        return (0..<14).reversed().map { offset in
            let day = calendar.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            let key = Self.dateKey(for: day)
            let meals = mealsByDate[key] ?? []
            let consumed = meals.reduce(MacroNutrients.zero) { $0 + $1.totals }
            let score = AdherenceScorer.score(consumed: consumed, target: target, goal: goal).totalScore
            return DayHistoryPoint(
                date: key,
                calories: consumed.calories,
                targetCalories: target.calories,
                protein: consumed.protein,
                fat: consumed.fat,
                carbs: consumed.carbs,
                fiber: consumed.fiber,
                adherenceScore: score,
                mealsCount: meals.count
            )
        }
    }

    func loadFromCacheAndSync() async {
        let snapshot = await cacheStore.load()
        self.deviceToken = snapshot.deviceToken
        self.serverURL = snapshot.serverURL
        self.profile = snapshot.profile
        self.mealsByDate = snapshot.mealsByDate
        self.patterns = snapshot.patterns
        self.groups = snapshot.groups
        self.measurements = snapshot.measurements
        self.wellnessByDate = snapshot.wellnessByDate
        self.postureSettings = snapshot.postureSettings
        self.isLoaded = true

        await apiClient.configure(baseURLString: serverURL, deviceToken: deviceToken)
        await testServerConnection()
        if profile != nil {
            await refreshAllFromServer()
        }
    }

    private func persistSnapshot() {
        let snapshot = AppSnapshot(
            deviceToken: deviceToken,
            serverURL: serverURL,
            profile: profile,
            mealsByDate: mealsByDate,
            patterns: patterns,
            groups: groups,
            measurements: measurements,
            wellnessByDate: wellnessByDate,
            postureSettings: postureSettings
        )
        Task.detached { [cacheStore] in
            try? await cacheStore.save(snapshot)
        }
    }

    func updateServerURL(_ newURL: String) async {
        serverURL = newURL.trimmingCharacters(in: .whitespacesAndNewlines)
        await apiClient.configure(baseURLString: serverURL, deviceToken: deviceToken)
        persistSnapshot()
        await testServerConnection()
    }

    func reconnectIfNeeded() async {
        await testServerConnection()
        if case .connected = connectionState, profile != nil {
            await refreshAllFromServer()
        }
    }

    func testServerConnection() async {
        connectionState = .checking
        do {
            let status = try await apiClient.health()
            connectionState = .connected(geminiConfigured: status.geminiConfigured)
        } catch {
            connectionState = .offline(error.localizedDescription)
        }
    }

    func saveProfile(_ updated: UserProfile) async {
        self.profile = updated
        persistSnapshot()
        Haptics.notify(.success)

        do {
            let me = try await apiClient.upsertProfile(updated)
            var merged = me.profile
            // Protect client-side fields if the remote server hasn't been restarted/updated yet
            if merged.bodyFatPercent == nil && updated.bodyFatPercent != nil {
                merged.bodyFatPercent = updated.bodyFatPercent
            }
            if merged.targetBodyFatPercent == nil && updated.targetBodyFatPercent != nil {
                merged.targetBodyFatPercent = updated.targetBodyFatPercent
            }
            if merged.targetWeightKg == nil && updated.targetWeightKg != nil {
                merged.targetWeightKg = updated.targetWeightKg
            }
            if merged.calorieAdjustment == 0 && updated.calorieAdjustment != 0 {
                merged.calorieAdjustment = updated.calorieAdjustment
            }
            self.profile = merged
            persistSnapshot()
            await refreshAllFromServer()
        } catch {
            // Local plan updates instantaneously even if server is offline
            lastErrorMessage = nil
        }
    }

    func setVitaminStatus(_ key: VitaminKey, status: VitaminStatus) async {
        var current = profile ?? UserProfile()
        var prefs = current.vitaminPreferences.filter { $0.vitaminKey != key.rawValue }
        if status != .normal {
            prefs.append(VitaminPreference(vitaminKey: key.rawValue, status: status))
        }
        current.vitaminPreferences = prefs
        await saveProfile(current)
    }

    func updateCalorieAdjustment(_ adjustment: Int) async {
        var current = profile ?? UserProfile()
        current.calorieAdjustment = max(-1500, min(1500, adjustment))
        await saveProfile(current)
    }

    func addMeasurement(_ input: BodyMeasurementInput) async {
        let local = BodyMeasurement(
            measuredDate: input.measuredDate,
            measuredAt: Date(),
            weightKg: input.weightKg,
            bodyFatPercent: input.bodyFatPercent,
            waistCm: input.waistCm,
            chestCm: input.chestCm,
            armCm: input.armCm,
            hipCm: input.hipCm,
            edemaLevel: input.edemaLevel,
            conditionTags: input.conditionTags,
            note: input.note
        )
        measurements.insert(local, at: 0)
        measurements.sort {
            if $0.measuredDate != $1.measuredDate { return $0.measuredDate > $1.measuredDate }
            return $0.measuredAt > $1.measuredAt
        }

        if input.syncProfile {
            let newestDate = measurements.first?.measuredDate ?? input.measuredDate
            if input.measuredDate >= newestDate, var current = profile {
                current.weightKg = local.adjustedWeightKg
                if let bf = local.bodyFatPercent {
                    current.bodyFatPercent = bf
                }
                self.profile = current
            }
        }
        persistSnapshot()
        Haptics.notify(.success)

        do {
            let saved = try await apiClient.createMeasurement(input)
            if let idx = measurements.firstIndex(where: { $0.id == local.id }) {
                measurements[idx] = saved
            }
            persistSnapshot()
        } catch {
            // Keep local check-in immediately even if offline or server hasn't restarted yet
        }
    }

    func deleteMeasurement(_ measurement: BodyMeasurement) async {
        measurements.removeAll { $0.id == measurement.id }
        persistSnapshot()
        Haptics.impact(.medium)
        try? await apiClient.deleteMeasurement(id: measurement.id)
    }

    func updateTodayWellness(_ transform: (inout DailyWellnessLog) -> Void) async {
        let key = Self.dateKey(for: Date())
        var log = wellnessByDate[key] ?? DailyWellnessLog(logDate: key)
        transform(&log)
        log.logDate = key
        log.updatedAt = Date()
        wellnessByDate[key] = log
        persistSnapshot()

        let input = DailyWellnessInput(from: log)
        if let saved = try? await apiClient.upsertWellness(input) {
            wellnessByDate[key] = saved
            persistSnapshot()
        }
    }

    func syncStepsFromPedometer() async {
        guard let steps = await PedometerService.fetchTodaySteps() else { return }
        await updateTodayWellness { log in
            log.steps = steps
            if log.activeCalories == 0 {
                log.activeCalories = (Double(steps) * 0.042).rounded()
            }
            if log.source == "manual" {
                log.source = "pedometer"
            }
        }
        Haptics.notify(.success)
    }

    @discardableResult
    func handleIncomingURL(_ url: URL) -> Bool {
        guard let incoming = WellnessAnalyzer.parseHealthSyncURL(url) else {
            return false
        }
        Task {
            let key = incoming.logDate
            var existing = wellnessByDate[key] ?? DailyWellnessLog(logDate: key)
            if incoming.steps > 0 { existing.steps = incoming.steps }
            if incoming.activeCalories > 0 { existing.activeCalories = incoming.activeCalories }
            if let sleep = incoming.sleepHours { existing.sleepHours = sleep }
            if let rhr = incoming.restingHr { existing.restingHr = rhr }
            existing.source = "watch_shortcut"
            existing.updatedAt = Date()
            wellnessByDate[key] = existing
            persistSnapshot()
            Haptics.notify(.success)

            let input = DailyWellnessInput(from: incoming)
            if let saved = try? await apiClient.upsertWellness(input) {
                wellnessByDate[key] = saved
                persistSnapshot()
            }
        }
        return true
    }

    func updatePostureSettings(_ settings: PostureReminderSettings) async -> Bool {
        postureSettings = settings
        persistSnapshot()
        let ok = await PostureReminderManager.apply(settings)
        if !ok && settings.enabled {
            postureSettings.enabled = false
            persistSnapshot()
        }
        return ok
    }

    func recordStretchSessionCompleted() async {
        await updateTodayWellness { log in
            log.stretchSessionsDone += 1
        }
        Haptics.notify(.success)
    }

    func refreshAllFromServer() async {
        isSyncing = true
        defer { isSyncing = false }
        do {
            async let healthTask = apiClient.health()
            async let dayTask = apiClient.fetchDaySummary(date: selectedDateKey)
            async let patternsTask = apiClient.fetchPatterns()
            async let groupsTask = apiClient.fetchGroups()
            async let historyTask = apiClient.fetchHistory(days: 14)

            let healthStatus = try? await healthTask
            let (daySummary, fetchedPatterns, fetchedGroups, fetchedHistory) = try await (
                dayTask, patternsTask, groupsTask, historyTask
            )
            mealsByDate[selectedDateKey] = daySummary.meals
            patterns = fetchedPatterns
            groups = fetchedGroups
            historyPoints = fetchedHistory
            if let remoteMeasurements = try? await apiClient.fetchMeasurements() {
                measurements = remoteMeasurements
            }
            let todayKey = Self.dateKey(for: Date())
            if let remoteWellness = try? await apiClient.fetchWellness(date: todayKey) {
                if !remoteWellness.id.isEmpty {
                    wellnessByDate[todayKey] = remoteWellness
                }
            }
            persistSnapshot()
            let fallbackGemini: Bool = {
                if case .connected(let g) = connectionState { return g }
                return true
            }()
            connectionState = .connected(geminiConfigured: healthStatus?.geminiConfigured ?? fallbackGemini)
        } catch {
            // Keep cached data seamlessly
        }
    }

    func selectDate(_ date: Date) {
        selectedDate = date
        Task {
            await refreshDay(dateKey: Self.dateKey(for: date))
        }
    }

    func refreshDay(dateKey: String) async {
        do {
            let summary = try await apiClient.fetchDaySummary(date: dateKey)
            mealsByDate[dateKey] = summary.meals
            persistSnapshot()
        } catch {
            // Keep cached meals for that day
        }
    }

    func analyzeMeal(text: String, imageData: Data?, mealType: MealType) async -> AnalyzeMealResponse {
        var base64: String?
        if let imageData {
            base64 = await Self.compressJPEGForUpload(imageData)?.base64EncodedString()
        }

        let request = AnalyzeMealRequest(
            text: text,
            imageBase64: base64,
            mealType: mealType,
            loggedDate: selectedDateKey
        )
        do {
            return try await apiClient.analyzeMeal(request)
        } catch {
            var fallback = PatternMatcher.estimateLocalFallback(
                text: text,
                patterns: patterns,
                plan: dailyPlan,
                currentDailyMicros: micronutrientsForSelectedDate
            )
            var warnings = fallback.warnings
            let reason = error.localizedDescription
            if imageData != nil && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                warnings.insert(
                    MealWarning(
                        level: "alert",
                        message: "Фото не распознано: нет связи с сервером ИИ (\(reason)). Проверьте адрес сервера в Профиле или Wi-Fi."
                    ),
                    at: 0
                )
            } else {
                warnings.insert(
                    MealWarning(
                        level: "alert",
                        message: "Сервер ИИ недоступен (\(reason)) — применён упрощённый офлайн-расчёт без нейросети."
                    ),
                    at: 0
                )
            }
            fallback = AnalyzeMealResponse(
                items: fallback.items,
                totals: fallback.totals,
                micronutrients: fallback.micronutrients,
                warnings: warnings,
                suggestedPatterns: fallback.suggestedPatterns,
                notes: fallback.notes,
                analysisMode: fallback.analysisMode,
                inputSource: fallback.inputSource
            )
            return fallback
        }
    }

    func logMeal(
        mealType: MealType,
        rawText: String,
        inputSource: MealInputSource,
        items: [MealItem],
        notes: String = "",
        warnings: [String] = [],
        savePatterns: Bool = true
    ) async {
        let totals = items.reduce(MacroNutrients.zero) { acc, item in
            acc + MacroNutrients(calories: item.calories, protein: item.protein, fat: item.fat, carbs: item.carbs, fiber: item.fiber)
        }
        var micros: [String: Double] = [:]
        for item in items {
            for (k, v) in item.micronutrients {
                micros[k] = ((micros[k] ?? 0) + v).rounded(toPlaces: 2)
            }
        }

        let localMeal = MealLog(
            loggedDate: selectedDateKey,
            loggedAt: Date(),
            mealType: mealType,
            rawInputText: rawText,
            inputSource: inputSource,
            totals: totals,
            micronutrients: micros,
            notes: notes,
            warnings: warnings,
            items: items
        )
        mealsByDate[selectedDateKey, default: []].append(localMeal)
        if savePatterns {
            mergeLocalPatterns(from: items)
        }
        persistSnapshot()
        Haptics.notify(.success)

        let payload = CreateMealRequest(
            loggedDate: selectedDateKey,
            mealType: mealType,
            rawInputText: rawText,
            inputSource: inputSource,
            items: items,
            notes: notes,
            warnings: warnings,
            savePatterns: savePatterns
        )
        do {
            let saved = try await apiClient.createMeal(payload)
            if var list = mealsByDate[selectedDateKey], let idx = list.firstIndex(where: { $0.id == localMeal.id }) {
                list[idx] = saved
                mealsByDate[selectedDateKey] = list
            }
            if let remotePatterns = try? await apiClient.fetchPatterns() {
                patterns = remotePatterns
            }
            if let remoteHistory = try? await apiClient.fetchHistory(days: 14) {
                historyPoints = remoteHistory
            }
            persistSnapshot()
        } catch {
            // Already saved locally for zero-lag UX
        }
    }

    func deleteMeal(_ meal: MealLog) async {
        mealsByDate[meal.loggedDate]?.removeAll { $0.id == meal.id }
        persistSnapshot()
        Haptics.impact(.medium)
        try? await apiClient.deleteMeal(id: meal.id)
        if let remoteHistory = try? await apiClient.fetchHistory(days: 14) {
            historyPoints = remoteHistory
            persistSnapshot()
        }
    }

    func createPattern(_ input: FoodPatternInput) async {
        do {
            let created = try await apiClient.createPattern(input)
            patterns.insert(created, at: 0)
            persistSnapshot()
            Haptics.notify(.success)
        } catch {
            let pricePerKg = input.pricePerKgRub ?? input.defaultPriceRub.map { (($0 / input.defaultGrams) * 1000.0).rounded(toPlaces: 1) }
            let local = FoodPattern(
                name: input.name,
                aliases: input.aliases,
                pricingMode: input.pricingMode,
                defaultGrams: input.defaultGrams,
                defaultPriceRub: input.defaultPriceRub,
                pricePerKgRub: pricePerKg,
                caloriesPer100g: input.caloriesPer100g,
                proteinPer100g: input.proteinPer100g,
                fatPer100g: input.fatPer100g,
                carbsPer100g: input.carbsPer100g,
                fiberPer100g: input.fiberPer100g,
                micronutrientsPer100g: input.micronutrientsPer100g
            )
            patterns.insert(local, at: 0)
            persistSnapshot()
            Haptics.notify(.success)
        }
    }

    func deletePattern(_ pattern: FoodPattern) async {
        patterns.removeAll { $0.id == pattern.id }
        persistSnapshot()
        try? await apiClient.deletePattern(id: pattern.id)
    }

    func createGroup(name: String) async throws {
        let group = try await apiClient.createGroup(name: name)
        groups.insert(group, at: 0)
        persistSnapshot()
        await loadLeaderboard(groupId: group.id)
        Haptics.notify(.success)
    }

    func joinGroup(inviteCode: String) async throws {
        let group = try await apiClient.joinGroup(inviteCode: inviteCode)
        if !groups.contains(where: { $0.id == group.id }) {
            groups.insert(group, at: 0)
        }
        persistSnapshot()
        await loadLeaderboard(groupId: group.id)
        Haptics.notify(.success)
    }

    func loadLeaderboard(groupId: String) async {
        do {
            let lb = try await apiClient.fetchLeaderboard(groupId: groupId, date: selectedDateKey)
            selectedGroupLeaderboard = lb
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func toggleReaction(groupId: String, toUserId: String, emoji: ReactionEmoji) async {
        Haptics.impact(.soft)
        do {
            try await apiClient.toggleReaction(
                groupId: groupId,
                toUserId: toUserId,
                emoji: emoji.rawValue,
                date: selectedDateKey
            )
            await loadLeaderboard(groupId: groupId)
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    private func mergeLocalPatterns(from items: [MealItem]) {
        for item in items where item.grams > 0 {
            let factor = 100.0 / item.grams
            let norm = PatternMatcher.normalizeRu(item.name)
            let pricePerKg = item.priceRub.map { (($0 / item.grams) * 1000.0).rounded(toPlaces: 1) }

            if let idx = patterns.firstIndex(where: {
                $0.id == item.matchedPatternId || PatternMatcher.normalizeRu($0.name) == norm
            }) {
                patterns[idx].useCount += 1
                patterns[idx].lastUsedAt = Date()
                patterns[idx].defaultGrams = ((patterns[idx].defaultGrams * 0.7) + (item.grams * 0.3)).rounded(toPlaces: 1)
                if let p = item.priceRub {
                    patterns[idx].pricingMode = .byPrice
                    patterns[idx].defaultPriceRub = p
                    if let ppk = pricePerKg { patterns[idx].pricePerKgRub = ppk }
                }
            } else {
                let pat = FoodPattern(
                    name: item.name,
                    aliases: [norm],
                    pricingMode: item.priceRub != nil ? .byPrice : .byGrams,
                    defaultGrams: item.grams,
                    defaultPriceRub: item.priceRub,
                    pricePerKgRub: pricePerKg,
                    caloriesPer100g: (item.calories * factor).rounded(toPlaces: 1),
                    proteinPer100g: (item.protein * factor).rounded(toPlaces: 1),
                    fatPer100g: (item.fat * factor).rounded(toPlaces: 1),
                    carbsPer100g: (item.carbs * factor).rounded(toPlaces: 1),
                    fiberPer100g: (item.fiber * factor).rounded(toPlaces: 1),
                    micronutrientsPer100g: item.micronutrients.mapValues { ($0 * factor).rounded(toPlaces: 2) }
                )
                patterns.append(pat)
            }
        }
        patterns.sort { $0.useCount > $1.useCount }
    }

    private nonisolated static func compressJPEGForUpload(_ data: Data) async -> Data? {
        #if canImport(UIKit)
        return await Task.detached(priority: .userInitiated) {
            guard let image = UIImage(data: data) else { return nil }
            let maxSide: CGFloat = 1024
            let scale = min(1.0, maxSide / max(image.size.width, image.size.height))
            let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let renderer = UIGraphicsImageRenderer(size: targetSize)
            let resized = renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: targetSize))
            }
            return resized.jpegData(compressionQuality: 0.75)
        }.value
        #else
        return data
        #endif
    }
}
