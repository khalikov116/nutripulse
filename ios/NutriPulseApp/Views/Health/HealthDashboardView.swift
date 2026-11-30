import SwiftUI
import Combine
import NutriCore
#if canImport(UIKit)
import UIKit
#endif

struct HealthDashboardView: View {
    @Environment(AppStore.self) private var store
    @State private var showWatchGuide = false
    @State private var selectedRoutine: StretchRoutine?
    @State private var pedometerSyncing = false
    @State private var notificationStatusMessage: String?

    @State private var stepsDraft = ""
    @State private var activeKcalDraft = ""
    @State private var restingHrDraft = ""
    @State private var sleepHoursDraft: Double = 7.5
    @State private var didAppear = false

    private var log: DailyWellnessLog { store.todayWellness }
    private var advice: ActivityAdvice { store.todayActivityAdvice }
    private var waterRisk: WaterRetentionRisk { store.todayWaterRetentionRisk }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    watchAndActivityCard
                    sleepAndWaterCard
                    wellbeingCard
                    postureAndWarmupCard
                }
                .padding()
            }
            .background(NutriTheme.groupedBackground)
            .navigationTitle("Здоровье")
            .onAppear {
                if !didAppear {
                    didAppear = true
                    syncDraftsFromStore()
                    Task { await store.syncStepsFromPedometer() }
                }
            }
            .onChange(of: store.todayWellness) { _, _ in
                syncDraftsFromStore()
            }
            .refreshable {
                await store.syncStepsFromPedometer()
                await store.refreshAllFromServer()
            }
            .sheet(isPresented: $showWatchGuide) {
                WatchShortcutsGuideSheet()
            }
            .sheet(item: $selectedRoutine) { routine in
                StretchRoutinePlayerSheet(routine: routine) {
                    Task { await store.recordStretchSessionCompleted() }
                }
            }
        }
    }

    private func syncDraftsFromStore() {
        let w = store.todayWellness
        stepsDraft = w.steps > 0 ? "\(w.steps)" : ""
        activeKcalDraft = w.activeCalories > 0 ? "\(Int(w.activeCalories.rounded()))" : ""
        restingHrDraft = w.restingHr.map { "\($0)" } ?? ""
        sleepHoursDraft = w.sleepHours ?? 7.5
    }

    private var watchAndActivityCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Часы и активность", systemImage: "applewatch")
                    .font(.headline)
                Spacer()
                Button {
                    showWatchGuide = true
                } label: {
                    Label("Подключить часы", systemImage: "link.badge.plus")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Шаги сегодня")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("8500", text: $stepsDraft)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: stepsDraft) { _, newVal in
                            if let s = Int(newVal.trimmingCharacters(in: .whitespaces)), s >= 0 {
                                Task {
                                    await store.updateTodayWellness { $0.steps = s }
                                }
                            }
                        }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Сожжено активно (ккал)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("550", text: $activeKcalDraft)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: activeKcalDraft) { _, newVal in
                            if let k = Double(newVal.trimmingCharacters(in: .whitespaces)), k >= 0 {
                                Task {
                                    await store.updateTodayWellness { $0.activeCalories = k }
                                }
                            }
                        }
                }
            }

            if PedometerService.isAvailable {
                Button {
                    pedometerSyncing = true
                    Task {
                        await store.syncStepsFromPedometer()
                        pedometerSyncing = false
                    }
                } label: {
                    HStack(spacing: 6) {
                        if pedometerSyncing {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "figure.walk")
                        }
                        Text("Обновить шаги с iPhone")
                            .font(.caption.weight(.semibold))
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: advice.shouldIncreaseCalories ? "arrow.up.circle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(advice.shouldIncreaseCalories ? .green : .secondary)
                    Text(advice.headline)
                        .font(.subheadline.weight(.semibold))
                }
                Text(advice.explanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if advice.shouldIncreaseCalories && advice.recommendedDeltaKcal > 0 {
                    Button {
                        Haptics.notify(.success)
                        Task {
                            await store.updateCalorieAdjustment(advice.recommendedDeltaKcal)
                        }
                    } label: {
                        Text("Применить коррекцию +\(advice.recommendedDeltaKcal) ккал")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .padding(.top, 4)
                }
            }
            .padding(10)
            .background(NutriTheme.tertiaryBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .nutriCard()
    }

    private var sleepAndWaterCard: some View {
        let riskColor: Color = switch waterRisk.level {
        case "high": .red
        case "moderate": .orange
        default: .green
        }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Сон и задержка воды", systemImage: "bed.double.fill")
                    .font(.headline)
                Spacer()
                Text("Риск: \(waterRisk.chancePercent)%")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(riskColor.opacity(0.16))
                    .foregroundStyle(riskColor)
                    .clipShape(Capsule())
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Сон прошлой ночью")
                        .font(.subheadline)
                    Spacer()
                    Text(String(format: "%.1f ч", sleepHoursDraft))
                        .font(.subheadline.bold().monospacedDigit())
                }
                Slider(value: $sleepHoursDraft, in: 3.0...12.0, step: 0.5) {
                    Text("Сон")
                } onEditingChanged: { editing in
                    if !editing {
                        Task { await store.updateTodayWellness { $0.sleepHours = sleepHoursDraft } }
                    }
                }
            }

            HStack {
                Text("Качество сна")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                RatingPills(selected: log.sleepQuality) { val in
                    Task { await store.updateTodayWellness { $0.sleepQuality = val } }
                }
            }

            HStack {
                Text("Пульс покоя (уд/мин)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                TextField("например 58", text: $restingHrDraft)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 110)
                    .onChange(of: restingHrDraft) { _, newVal in
                        let cleaned = newVal.trimmingCharacters(in: .whitespaces)
                        if cleaned.isEmpty {
                            Task { await store.updateTodayWellness { $0.restingHr = nil } }
                        } else if let hr = Int(cleaned), (30...220).contains(hr) {
                            Task { await store.updateTodayWellness { $0.restingHr = hr } }
                        }
                    }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Шанс задержки воды и плюса на весах")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(waterRisk.estimatedShiftRangeKg)
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(riskColor)
                }

                ProgressView(value: Double(waterRisk.chancePercent), total: 100)
                    .tint(riskColor)

                ForEach(waterRisk.reasons, id: \.self) { reason in
                    Text("• \(reason)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(waterRisk.advice)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .padding(.top, 2)
            }
        }
        .nutriCard()
    }

    private var wellbeingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Состояние сегодня", systemImage: "heart.text.square.fill")
                .font(.headline)

            WellbeingRatingRow(title: "Энергия", symbol: "bolt.fill", selected: log.energyLevel) { val in
                Task { await store.updateTodayWellness { $0.energyLevel = val } }
            }
            WellbeingRatingRow(title: "Настроение", symbol: "face.smiling.fill", selected: log.moodLevel) { val in
                Task { await store.updateTodayWellness { $0.moodLevel = val } }
            }
            WellbeingRatingRow(title: "Стресс (1–5)", symbol: "brain.head.profile", selected: log.stressLevel) { val in
                Task { await store.updateTodayWellness { $0.stressLevel = val } }
            }
            WellbeingRatingRow(title: "Комфорт спины", symbol: "figure.stand", selected: log.backComfort) { val in
                Task { await store.updateTodayWellness { $0.backComfort = val } }
            }

            Divider()

            Toggle(
                "Тяжёлая тренировка / крепатура",
                isOn: Binding(
                    get: { log.muscleSoreness },
                    set: { newVal in Task { await store.updateTodayWellness { $0.muscleSoreness = newVal } } }
                )
            )
            .font(.subheadline)

            Toggle(
                "Солёная пища или поздний ужин",
                isOn: Binding(
                    get: { log.saltyOrLateMeal },
                    set: { newVal in Task { await store.updateTodayWellness { $0.saltyOrLateMeal = newVal } } }
                )
            )
            .font(.subheadline)
        }
        .nutriCard()
    }

    private var postureAndWarmupCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Спина, осанка и разминка", systemImage: "figure.mind.and.body")
                    .font(.headline)
                Spacer()
                if log.stretchSessionsDone > 0 {
                    Text("Сегодня: \(log.stretchSessionsDone)")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.16))
                        .foregroundStyle(.green)
                        .clipShape(Capsule())
                }
            }

            Text("При подозрении на сколиоз важны мягкие симметричные движения без боли и скручиваний через силу. Для точного диагноза и индивидуального ЛФК стоит проконсультироваться с ортопедом или врачом ЛФК.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Toggle(
                "Напоминания о разминке спины",
                isOn: Binding(
                    get: { store.postureSettings.enabled },
                    set: { newVal in
                        var s = store.postureSettings
                        s.enabled = newVal
                        Task {
                            let ok = await store.updatePostureSettings(s)
                            notificationStatusMessage = ok
                                ? (newVal ? "Напоминания включены (будут приходить и на Apple Watch)." : "Напоминания отключены.")
                                : "Разрешите уведомления для NutriPulse в Настройках iPhone."
                        }
                    }
                )
            )
            .font(.subheadline.weight(.medium))

            if store.postureSettings.enabled {
                HStack {
                    Text("Интервал")
                        .font(.subheadline)
                    Spacer()
                    Picker("Интервал", selection: Binding(
                        get: { store.postureSettings.intervalMinutes },
                        set: { newVal in
                            var s = store.postureSettings
                            s.intervalMinutes = newVal
                            Task { _ = await store.updatePostureSettings(s) }
                        }
                    )) {
                        Text("45 мин").tag(45)
                        Text("60 мин").tag(60)
                        Text("90 мин").tag(90)
                        Text("2 часа").tag(120)
                    }
                    .pickerStyle(.menu)
                }

                HStack {
                    Text("Активные часы")
                        .font(.subheadline)
                    Spacer()
                    Picker("С", selection: Binding(
                        get: { store.postureSettings.startHour },
                        set: { val in
                            var s = store.postureSettings
                            s.startHour = val
                            Task { _ = await store.updatePostureSettings(s) }
                        }
                    )) {
                        ForEach(6...14, id: \.self) { h in
                            Text("с \(h):00").tag(h)
                        }
                    }
                    .pickerStyle(.menu)

                    Picker("До", selection: Binding(
                        get: { store.postureSettings.endHour },
                        set: { val in
                            var s = store.postureSettings
                            s.endHour = val
                            Task { _ = await store.updatePostureSettings(s) }
                        }
                    )) {
                        ForEach(16...23, id: \.self) { h in
                            Text("до \(h):00").tag(h)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Button("Тестовое уведомление (через 5 сек)") {
                    Task {
                        let ok = await PostureReminderManager.sendTestNotification()
                        notificationStatusMessage = ok
                            ? "Тестовое уведомление отправлено — сверните приложение, через 5 секунд придёт баннер."
                            : "Нет разрешения на уведомления. Проверьте Настройки iPhone."
                    }
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if let msg = notificationStatusMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(Color.accentColor)
            }

            Divider()

            Text("План разминки для спины")
                .font(.subheadline.weight(.semibold))

            ForEach(WellnessAnalyzer.defaultStretchRoutines) { routine in
                Button {
                    Haptics.impact(.light)
                    selectedRoutine = routine
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: routine.symbol)
                            .font(.title3)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(routine.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("\(routine.totalMinutes) мин · \(routine.exercises.count) упр. · \(routine.subtitle)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "play.circle.fill")
                            .font(.title2)
                            .foregroundStyle(Color.accentColor)
                    }
                    .padding(12)
                    .background(NutriTheme.tertiaryBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .nutriCard()
    }
}

private struct RatingPills: View {
    let selected: Int?
    let onSelect: (Int) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...5, id: \.self) { n in
                let isSelected = selected == n
                Button {
                    Haptics.impact(.light)
                    onSelect(n)
                } label: {
                    Text("\(n)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .frame(width: 28, height: 28)
                        .background(isSelected ? Color.accentColor : NutriTheme.tertiaryBackground)
                        .foregroundStyle(isSelected ? .white : .primary)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct WellbeingRatingRow: View {
    let title: String
    let symbol: String
    let selected: Int?
    let onSelect: (Int) -> Void

    var body: some View {
        HStack {
            Label(title, systemImage: symbol)
                .font(.subheadline)
            Spacer()
            RatingPills(selected: selected, onSelect: onSelect)
        }
    }
}

private struct WatchShortcutsGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    private let shortcutURLTemplate = "nutripulse://health-sync?steps=ШАГИ&active_kcal=АКТИВ_ККАЛ&sleep_h=СОН_ЧАСЫ&rhr=ПУЛЬС"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Как подключить Apple Watch")
                        .font(.title3.bold())

                    Text("Прямой доступ к Apple HealthKit требует платного аккаунта Apple Developer ($99/год), но с бесплатным Apple ID можно синхронизировать часы за 1 минуту через встроенное приложение «Команды» (Shortcuts) на iPhone:")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("1. Откройте «Команды» → Автоматизация (например, каждое утро в 09:00 или при открытии NutriPulse).")
                        Text("2. Добавьте действия «Найти образцы здоровья»: Шаги, Активная энергия, Сон и Пульс покоя за сегодня.")
                        Text("3. Добавьте действие «Открыть URL» со ссылкой формата:")
                    }
                    .font(.subheadline)
                    .nutriCard()

                    VStack(alignment: .leading, spacing: 8) {
                        Text(shortcutURLTemplate)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                        Button {
                            #if canImport(UIKit)
                            UIPasteboard.general.string = "nutripulse://health-sync?steps=10000&active_kcal=600&sleep_h=7.5&rhr=58"
                            #endif
                            Haptics.notify(.success)
                            copied = true
                        } label: {
                            Label(copied ? "Пример ссылки скопирован" : "Скопировать пример ссылки", systemImage: copied ? "checkmark" : "doc.on.doc")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .nutriCard()

                    Text("Также шаги с iPhone подтягиваются автоматически кнопкой «Обновить шаги с iPhone», а калории с Apple Watch можно вбить за 2 секунды вручную.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .background(NutriTheme.groupedBackground)
            .navigationTitle("Apple Watch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}

private struct StretchRoutinePlayerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let routine: StretchRoutine
    let onCompleted: () -> Void

    @State private var currentIndex = 0
    @State private var secondsLeft: Int
    @State private var timerRunning = false
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(routine: StretchRoutine, onCompleted: @escaping () -> Void) {
        self.routine = routine
        self.onCompleted = onCompleted
        _secondsLeft = State(initialValue: routine.exercises.first?.durationSeconds ?? 45)
    }

    private var exercise: StretchExercise {
        routine.exercises[min(currentIndex, max(0, routine.exercises.count - 1))]
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                ProgressView(value: Double(currentIndex + 1), total: Double(max(1, routine.exercises.count)))
                    .tint(.accentColor)

                Text("Упражнение \(currentIndex + 1) из \(routine.exercises.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                VStack(spacing: 12) {
                    Image(systemName: exercise.symbol)
                        .font(.system(size: 46))
                        .foregroundStyle(Color.accentColor)

                    Text(exercise.title)
                        .font(.title3.bold())
                        .multilineTextAlignment(.center)

                    Text(exercise.repsHint)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.accentColor)

                    Text(exercise.instructions)
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)

                    Label(exercise.safetyCue, systemImage: "shield.checkmark.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .padding(10)
                        .background(Color.orange.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .nutriCard()

                VStack(spacing: 10) {
                    Text("\(secondsLeft) сек")
                        .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())

                    HStack(spacing: 14) {
                        Button(timerRunning ? "Пауза" : "Старт таймера") {
                            Haptics.impact(.light)
                            timerRunning.toggle()
                        }
                        .buttonStyle(.borderedProminent)

                        Button("Сброс") {
                            timerRunning = false
                            secondsLeft = exercise.durationSeconds
                        }
                        .buttonStyle(.bordered)
                    }
                }

                Spacer()

                HStack {
                    if currentIndex > 0 {
                        Button("Назад") {
                            move(to: currentIndex - 1)
                        }
                        .buttonStyle(.bordered)
                    }
                    Spacer()
                    if currentIndex < routine.exercises.count - 1 {
                        Button("Следующее") {
                            move(to: currentIndex + 1)
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button("Завершить разминку ✓") {
                            onCompleted()
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }
            .padding()
            .background(NutriTheme.groupedBackground)
            .navigationTitle(routine.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .onReceive(ticker) { _ in
                guard timerRunning else { return }
                if secondsLeft > 0 {
                    secondsLeft -= 1
                } else {
                    timerRunning = false
                    Haptics.notify(.success)
                }
            }
        }
    }

    private func move(to index: Int) {
        timerRunning = false
        currentIndex = index
        secondsLeft = routine.exercises[index].durationSeconds
    }
}
