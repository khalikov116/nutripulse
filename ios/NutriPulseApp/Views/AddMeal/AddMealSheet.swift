import SwiftUI
import PhotosUI
import CoreTransferable
import UniformTypeIdentifiers
import NutriCore
#if canImport(UIKit)
import UIKit

private struct PickedFoodPhoto: Transferable {
    let jpegData: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { rawData in
            if let image = UIImage(data: rawData),
               let jpeg = image.jpegData(compressionQuality: 0.85) {
                return PickedFoodPhoto(jpegData: jpeg)
            }
            return PickedFoodPhoto(jpegData: rawData)
        }
    }
}
#endif

enum AddMealInitialMode: Int {
    case textOrPhoto = 0
    case patterns = 1
}

struct AddMealSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let initialMode: AddMealInitialMode
    let preselectedPattern: FoodPattern?
    let defaultMealType: MealType

    @State private var mode: Int
    @State private var mealType: MealType
    @State private var inputText = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var attachedImageData: Data?
    @State private var isLoadingPhoto = false
    @State private var photoLoadError: String?
    @State private var showCamera = false
    @FocusState private var isInputFocused: Bool

    @State private var isAnalyzing = false
    @State private var analysisResult: AnalyzeMealResponse?
    @State private var editableItems: [MealItem] = []
    @State private var saveAsPattern = true

    // Pattern quick-entry state
    @State private var activePattern: FoodPattern?
    @State private var patternInputByPrice = true
    @State private var patternPriceText = ""
    @State private var patternGramsText = ""

    init(
        initialMode: AddMealInitialMode = .textOrPhoto,
        preselectedPattern: FoodPattern? = nil,
        defaultMealType: MealType = .lunch
    ) {
        self.initialMode = initialMode
        self.preselectedPattern = preselectedPattern
        self.defaultMealType = defaultMealType
        _mode = State(initialValue: preselectedPattern != nil ? 1 : initialMode.rawValue)
        _mealType = State(initialValue: defaultMealType)
        _activePattern = State(initialValue: preselectedPattern)
        if let p = preselectedPattern {
            _patternInputByPrice = State(initialValue: p.defaultPriceRub != nil)
            _patternPriceText = State(initialValue: p.defaultPriceRub.map { String(Int($0)) } ?? "")
            _patternGramsText = State(initialValue: String(Int(p.defaultGrams)))
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Приём пищи", selection: $mealType) {
                        ForEach(MealType.allCases) { type in
                            Text(type.titleRu).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("Способ", selection: $mode) {
                        Text("Текст / Фото").tag(0)
                        Text("Мои привычки").tag(1)
                    }
                    .pickerStyle(.segmented)

                    if mode == 0 {
                        textOrPhotoSection
                    } else {
                        patternsSection
                    }
                }
                .padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .background(NutriTheme.groupedBackground)
            .navigationTitle("Записать еду")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        dismissKeyboard()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isInputFocused {
                        Button("Готово") {
                            dismissKeyboard()
                        }
                        .fontWeight(.semibold)
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Скрыть клавиатуру") {
                        dismissKeyboard()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                dismissKeyboard()
                isLoadingPhoto = true
                photoLoadError = nil
                Task {
                    defer { isLoadingPhoto = false }
                    #if canImport(UIKit)
                    if let picked = try? await newItem.loadTransferable(type: PickedFoodPhoto.self) {
                        attachedImageData = picked.jpegData
                        return
                    }
                    #endif
                    if let data = try? await newItem.loadTransferable(type: Data.self) {
                        attachedImageData = data
                    } else {
                        photoLoadError = "Не удалось загрузить это фото (проверьте загрузку из iCloud или сделайте снимок камерой)."
                    }
                }
            }
            #if canImport(UIKit)
            .sheet(isPresented: $showCamera) {
                CameraPicker { data in
                    photoLoadError = nil
                    attachedImageData = data
                }
            }
            #endif
        }
    }

    private var textOrPhotoSection: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Опишите еду и/или прикрепите фото")
                    .font(.headline)

                TextField(
                    "Например: грудка на 12¥, рис 200г (можно вместе с фото)",
                    text: $inputText,
                    axis: .vertical
                )
                .lineLimit(2...5)
                .textFieldStyle(.roundedBorder)
                .focused($isInputFocused)

                HStack(spacing: 10) {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label(attachedImageData == nil ? "Галерея" : "Заменить фото", systemImage: "photo.on.rectangle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    #if canImport(UIKit)
                    if CameraPicker.isCameraAvailable {
                        Button {
                            dismissKeyboard()
                            showCamera = true
                        } label: {
                            Label("Камера", systemImage: "camera")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                    #endif
                }

                if isLoadingPhoto {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Загружаем фото...")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let photoLoadError {
                    Label(photoLoadError, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                if let data = attachedImageData {
                    #if canImport(UIKit)
                    if let uiImage = UIImage(data: data) {
                        VStack(alignment: .leading, spacing: 6) {
                            ZStack(alignment: .topTrailing) {
                                Color.clear
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 180)
                                    .overlay {
                                        Image(uiImage: uiImage)
                                            .resizable()
                                            .scaledToFill()
                                    }
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .contentShape(RoundedRectangle(cornerRadius: 14))

                                Button {
                                    attachedImageData = nil
                                    selectedPhotoItem = nil
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.title2)
                                        .padding(8)
                                        .foregroundStyle(.white, .black.opacity(0.65))
                                }
                                .buttonStyle(.plain)
                            }
                            Text(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                 ? "Фото прикреплено. Можете также дописать вес или цену (например «окорочка на 16.4¥») в поле выше."
                                 : "Фото + ваше текстовое уточнение будут отправлены в ИИ вместе.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    #endif
                }

                if case .offline = store.connectionState {
                    Label(
                        "Нет связи с \(store.serverURL). Укажите актуальный адрес в Профиль → Сервер, иначе сработает офлайн-расчёт без ИИ.",
                        systemImage: "wifi.exclamationmark"
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)
                }

                Button {
                    dismissKeyboard()
                    Task { await runAnalysis() }
                } label: {
                    HStack {
                        if isAnalyzing {
                            ProgressView()
                                .tint(.white)
                        }
                        Text(isAnalyzing ? "Считаем КБЖУ..." : "Рассчитать с ИИ")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isAnalyzing || (inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && attachedImageData == nil))
            }
            .nutriCard()

            if let result = analysisResult {
                reviewAnalysisSection(result)
            }
        }
    }

    private func reviewAnalysisSection(_ result: AnalyzeMealResponse) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Результат расчёта")
                    .font(.headline)
                Spacer()
                Text(modeLabel(result.analysisMode))
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background((result.analysisMode == "fallback" ? Color.orange : Color.accentColor).opacity(0.15))
                    .foregroundStyle(result.analysisMode == "fallback" ? .orange : Color.accentColor)
                    .clipShape(Capsule())
            }

            if !result.notes.isEmpty {
                Text(result.notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !result.warnings.isEmpty {
                ForEach(result.warnings) { warning in
                    Label(warning.message, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(warning.level == "alert" ? .red : .orange)
                }
            }

            ForEach($editableItems) { $item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(item.name)
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(Int(item.calories.rounded())) ккал")
                            .font(.subheadline.bold().monospacedDigit())
                    }
                    HStack(spacing: 10) {
                        Text("Граммы:")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField(
                            "г",
                            value: Binding(
                                get: { item.grams },
                                set: { newGrams in item.scale(toGrams: newGrams) }
                            ),
                            format: .number
                        )
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)

                        if let price = item.priceRub {
                            Text("(\(Int(price.rounded())) ₽)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("Б \(Int(item.protein)) · Ж \(Int(item.fat)) · У \(Int(item.carbs))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                Divider()
            }

            Toggle("Запомнить как частое блюдо / паттерн", isOn: $saveAsPattern)
                .font(.subheadline)

            let totalCal = Int(editableItems.reduce(0) { $0 + $1.calories }.rounded())
            Button {
                Task {
                    await store.logMeal(
                        mealType: mealType,
                        rawText: inputText,
                        inputSource: result.inputSource,
                        items: editableItems,
                        notes: result.notes,
                        warnings: result.warnings.map { $0.message },
                        savePatterns: saveAsPattern
                    )
                    dismiss()
                }
            } label: {
                Text("Добавить в дневник · \(totalCal) ккал")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(editableItems.isEmpty)
        }
        .nutriCard()
    }

    private var patternsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if store.patterns.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("Паттернов пока нет")
                        .font(.headline)
                    Text("Когда вы добавите блюдо с ценой (например «курица на 350₽») или граммами, приложение запомнит его здесь.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .nutriCard(padding: 24)
            } else {
                ForEach(store.patterns) { pattern in
                    Button {
                        Haptics.impact(.light)
                        activePattern = pattern
                        patternInputByPrice = pattern.defaultPriceRub != nil || pattern.pricePerKgRub != nil
                        patternPriceText = pattern.defaultPriceRub.map { String(Int($0)) } ?? ""
                        patternGramsText = String(Int(pattern.defaultGrams))
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(pattern.name)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text(patternSubtitle(pattern))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if activePattern?.id == pattern.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                        .nutriCard(padding: 12)
                    }
                    .buttonStyle(.plain)
                }

                if let selected = activePattern {
                    patternQuickLogCard(selected)
                }
            }
        }
    }

    private func patternQuickLogCard(_ pattern: FoodPattern) -> some View {
        let resolvedGrams: Double = {
            if patternInputByPrice, let price = Double(patternPriceText.replacingOccurrences(of: ",", with: ".")), price > 0 {
                return pattern.grams(forPriceRub: price)
            }
            if let grams = Double(patternGramsText.replacingOccurrences(of: ",", with: ".")), grams > 0 {
                return grams
            }
            return pattern.defaultGrams
        }()
        let resolvedPrice: Double? = patternInputByPrice
            ? Double(patternPriceText.replacingOccurrences(of: ",", with: "."))
            : nil
        let macros = pattern.macros(forGrams: resolvedGrams)

        return VStack(alignment: .leading, spacing: 12) {
            Text("Быстрая запись: \(pattern.name)")
                .font(.headline)

            if pattern.defaultPriceRub != nil || pattern.pricePerKgRub != nil {
                Picker("Режим", selection: $patternInputByPrice) {
                    Text("По цене (₽)").tag(true)
                    Text("По граммам").tag(false)
                }
                .pickerStyle(.segmented)
            }

            if patternInputByPrice {
                HStack {
                    Text("Сумма (₽):")
                    TextField("350", text: $patternPriceText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                    Text("≈ \(Int(resolvedGrams.rounded())) г")
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)
                }
            } else {
                HStack {
                    Text("Вес (г):")
                    TextField("150", text: $patternGramsText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                }
            }

            Text("\(Int(macros.calories)) ккал · Б \(Int(macros.protein))г · Ж \(Int(macros.fat))г · У \(Int(macros.carbs))г")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)

            Button {
                let item = pattern.buildMealItem(grams: resolvedGrams, priceRub: resolvedPrice)
                Task {
                    await store.logMeal(
                        mealType: mealType,
                        rawText: pattern.name,
                        inputSource: .pattern,
                        items: [item],
                        savePatterns: true
                    )
                    dismiss()
                }
            } label: {
                Text("Добавить · \(Int(macros.calories)) ккал")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
        }
        .nutriCard()
    }

    private func dismissKeyboard() {
        isInputFocused = false
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }

    private func runAnalysis() async {
        isAnalyzing = true
        defer { isAnalyzing = false }
        let res = await store.analyzeMeal(text: inputText, imageData: attachedImageData, mealType: mealType)
        analysisResult = res
        editableItems = res.items
        Haptics.impact(.light)
    }

    private func patternSubtitle(_ p: FoodPattern) -> String {
        let base = "\(Int(p.caloriesPer100g)) ккал / 100г"
        if let price = p.defaultPriceRub {
            return "\(base) · обычно \(Int(price))₽ (\(Int(p.defaultGrams))г)"
        }
        return "\(base) · обычно \(Int(p.defaultGrams))г"
    }

    private func modeLabel(_ mode: String) -> String {
        switch mode {
        case "gemini": "Gemini AI"
        case "pattern": "Паттерн"
        default: "⚠️ Без ИИ (офлайн)"
        }
    }
}
