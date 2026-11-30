import SwiftUI
import NutriCore

struct PatternsListView: View {
    @Environment(AppStore.self) private var store
    @State private var showNewSheet = false

    var body: some View {
        List {
            if store.patterns.isEmpty {
                ContentUnavailableView(
                    "Пока нет сохранённых паттернов",
                    systemImage: "tray",
                    description: Text("Добавьте частое блюдо здесь или при записи приёма пищи, чтобы считать порции по цене в рублях или одним тапом.")
                )
            } else {
                ForEach(store.patterns) { pattern in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(pattern.name)
                                .font(.headline)
                            Spacer()
                            Text("×\(pattern.useCount)")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.15))
                                .foregroundStyle(Color.accentColor)
                                .clipShape(Capsule())
                        }
                        if let price = pattern.defaultPriceRub {
                            Text("По цене: \(Int(price))₽ ≈ \(Int(pattern.defaultGrams))г · \(Int(pattern.caloriesPer100g)) ккал/100г")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Порция: \(Int(pattern.defaultGrams))г · \(Int(pattern.caloriesPer100g)) ккал/100г")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            Task { await store.deletePattern(pattern) }
                        } label: {
                            Label("Удалить", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle("Мои паттерны еды")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showNewSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showNewSheet) {
            NewPatternSheet()
                .environment(store)
        }
    }
}

private struct NewPatternSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var pricingMode: PatternPricingMode = .byPrice
    @State private var defaultGrams = 350.0
    @State private var defaultPriceRub = 350.0
    @State private var caloriesPer100g = 115.0
    @State private var proteinPer100g = 23.0
    @State private var fatPer100g = 2.0
    @State private var carbsPer100g = 0.5
    @State private var fiberPer100g = 0.0

    var body: some View {
        NavigationStack {
            Form {
                Section("Блюдо") {
                    TextField("Название (например: Курица из столовой)", text: $name)
                    Picker("Учёт", selection: $pricingMode) {
                        ForEach(PatternPricingMode.allCases) { m in
                            Text(m.titleRu).tag(m)
                        }
                    }
                }

                Section("Обычная порция") {
                    HStack {
                        Text("Граммы")
                        Spacer()
                        TextField("350", value: $defaultGrams, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    if pricingMode == .byPrice {
                        HStack {
                            Text("Цена (₽)")
                            Spacer()
                            TextField("350", value: $defaultPriceRub, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                }

                Section("КБЖУ на 100 г") {
                    MacroInputRow(title: "Калории", value: $caloriesPer100g)
                    MacroInputRow(title: "Белки", value: $proteinPer100g)
                    MacroInputRow(title: "Жиры", value: $fatPer100g)
                    MacroInputRow(title: "Углеводы", value: $carbsPer100g)
                    MacroInputRow(title: "Клетчатка", value: $fiberPer100g)
                }
            }
            .navigationTitle("Новый паттерн")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        let input = FoodPatternInput(
                            name: name.trimmingCharacters(in: .whitespaces),
                            aliases: [name.lowercased()],
                            pricingMode: pricingMode,
                            defaultGrams: defaultGrams,
                            defaultPriceRub: pricingMode == .byPrice ? defaultPriceRub : nil,
                            caloriesPer100g: caloriesPer100g,
                            proteinPer100g: proteinPer100g,
                            fatPer100g: fatPer100g,
                            carbsPer100g: carbsPer100g,
                            fiberPer100g: fiberPer100g
                        )
                        Task {
                            await store.createPattern(input)
                            dismiss()
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

private struct MacroInputRow: View {
    let title: String
    @Binding var value: Double

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: $value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
        }
    }
}
