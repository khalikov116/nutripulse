import SwiftUI
import NutriCore

struct TodayDashboardView: View {
    @Environment(AppStore.self) private var store
    @State private var showAddMeal = false
    @State private var addMealInitialMode: AddMealInitialMode = .textOrPhoto
    @State private var selectedPatternForQuickAdd: FoodPattern?
    @State private var quickMealType: MealType = .lunch

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    dateSwitcher
                    connectionPill

                    MacroRingsCard(
                        consumed: store.totalsForSelectedDate,
                        target: store.dailyPlan.targetMacros,
                        adherence: store.adherenceForSelectedDate,
                        streakDays: store.streakDays
                    )

                    let tracked = store.vitaminProgressForSelectedDate.filter { $0.status != .normal }
                    VitaminAlertBanner(
                        warnings: store.vitaminWarningsForSelectedDate,
                        trackedProgress: tracked
                    )

                    if !store.patterns.isEmpty {
                        frequentPatternsStrip
                    }

                    mealsSection
                }
                .padding()
            }
            .background(NutriTheme.groupedBackground)
            .navigationTitle("Сегодня")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        addMealInitialMode = .textOrPhoto
                        selectedPatternForQuickAdd = nil
                        showAddMeal = true
                    } label: {
                        Label("Добавить", systemImage: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
            .refreshable {
                await store.refreshAllFromServer()
            }
            .sheet(isPresented: $showAddMeal) {
                AddMealSheet(
                    initialMode: addMealInitialMode,
                    preselectedPattern: selectedPatternForQuickAdd,
                    defaultMealType: quickMealType
                )
                .environment(store)
            }
        }
    }

    private var dateSwitcher: some View {
        HStack {
            Button {
                Haptics.impact(.light)
                let prev = Calendar.current.date(byAdding: .day, value: -1, to: store.selectedDate) ?? store.selectedDate
                store.selectDate(prev)
            } label: {
                Image(systemName: "chevron.left.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(formattedSelectedDate)
                .font(.headline)

            Spacer()

            Button {
                Haptics.impact(.light)
                let next = Calendar.current.date(byAdding: .day, value: 1, to: store.selectedDate) ?? store.selectedDate
                store.selectDate(next)
            } label: {
                Image(systemName: "chevron.right.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .disabled(Calendar.current.isDateInToday(store.selectedDate))
        }
        .nutriCard(padding: 12)
    }

    @ViewBuilder
    private var connectionPill: some View {
        switch store.connectionState {
        case .connected(let gemini):
            HStack(spacing: 6) {
                Circle().fill(.green).frame(width: 8, height: 8)
                Text(gemini ? "Сервер онлайн · Gemini AI готов" : "Сервер онлайн · локальный расчёт (добавьте GEMINI_API_KEY для фото)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 4)
        case .offline:
            Button {
                Task { await store.reconnectIfNeeded() }
            } label: {
                HStack(spacing: 6) {
                    Circle().fill(.orange).frame(width: 8, height: 8)
                    Text("Автономный режим (\(store.serverURL)) · нажмите для повтора")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                }
                .padding(.horizontal, 4)
            }
            .buttonStyle(.plain)
        default:
            EmptyView()
        }
    }

    private var frequentPatternsStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Частые блюда и привычки")
                    .font(.headline)
                Spacer()
                Button("Все") {
                    addMealInitialMode = .patterns
                    selectedPatternForQuickAdd = nil
                    showAddMeal = true
                }
                .font(.subheadline)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(store.patterns.prefix(10)) { pattern in
                        Button {
                            Haptics.impact(.light)
                            addMealInitialMode = .patterns
                            selectedPatternForQuickAdd = pattern
                            showAddMeal = true
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(pattern.name)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                HStack(spacing: 6) {
                                    if let price = pattern.defaultPriceRub {
                                        Text("\(Int(price)) ₽ · \(Int(pattern.defaultGrams)) г")
                                    } else {
                                        Text("\(Int(pattern.defaultGrams)) г")
                                    }
                                    Text("·")
                                    Text("\(Int(pattern.macros(forGrams: pattern.defaultGrams).calories)) ккал")
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(NutriTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var mealsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Дневник питания")
                    .font(.headline)
                Spacer()
                Button {
                    addMealInitialMode = .textOrPhoto
                    selectedPatternForQuickAdd = nil
                    showAddMeal = true
                } label: {
                    Label("Записать еду", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                }
            }

            if store.mealsForSelectedDate.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "fork.knife.circle")
                        .font(.system(size: 42))
                        .foregroundStyle(.secondary)
                    Text("Пока нет записей за этот день")
                        .font(.headline)
                    Text("Напишите блюдо словами (например: «курица на 350₽ и гречка 150г») или загрузите фото.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Добавить первый приём пищи") {
                        addMealInitialMode = .textOrPhoto
                        showAddMeal = true
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
                .nutriCard(padding: 24)
            } else {
                ForEach(MealType.allCases) { type in
                    let groupMeals = store.mealsForSelectedDate.filter { $0.mealType == type }
                    if !groupMeals.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label(type.titleRu, systemImage: type.symbol)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button {
                                    quickMealType = type
                                    addMealInitialMode = .textOrPhoto
                                    selectedPatternForQuickAdd = nil
                                    showAddMeal = true
                                } label: {
                                    Image(systemName: "plus.circle")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 4)

                            ForEach(groupMeals) { meal in
                                MealRowCard(meal: meal) {
                                    Task { await store.deleteMeal(meal) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var formattedSelectedDate: String {
        if Calendar.current.isDateInToday(store.selectedDate) {
            return "Сегодня"
        }
        if Calendar.current.isDateInYesterday(store.selectedDate) {
            return "Вчера"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "d MMMM, E"
        return formatter.string(from: store.selectedDate)
    }
}

private struct MealRowCard: View {
    let meal: MealLog
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(meal.items.map { $0.name }.joined(separator: ", "))
                        .font(.body.weight(.semibold))
                    HStack(spacing: 8) {
                        Text("Б \(Int(meal.totals.protein.rounded()))")
                            .foregroundStyle(NutriTheme.proteinColor)
                        Text("Ж \(Int(meal.totals.fat.rounded()))")
                            .foregroundStyle(NutriTheme.fatColor)
                        Text("У \(Int(meal.totals.carbs.rounded()))")
                            .foregroundStyle(NutriTheme.carbsColor)
                        Text("Кл \(Int(meal.totals.fiber.rounded()))")
                            .foregroundStyle(NutriTheme.fiberColor)
                    }
                    .font(.caption.monospacedDigit())
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(Int(meal.totals.calories.rounded())) ккал")
                        .font(.headline.monospacedDigit())
                    Button(role: .destructive, action: onDelete) {
                        Image(systemName: "trash")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if !meal.warnings.isEmpty {
                ForEach(meal.warnings, id: \.self) { warn in
                    Label(warn, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .nutriCard(padding: 14)
    }
}
