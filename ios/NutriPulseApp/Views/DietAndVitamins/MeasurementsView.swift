import SwiftUI
import Charts
import NutriCore

private enum MeasurementChartMetric: Int, CaseIterable, Identifiable {
    case weight = 0
    case bodyFat = 1
    case waist = 2

    var id: Int { rawValue }

    var titleRu: String {
        switch self {
        case .weight: "Вес"
        case .bodyFat: "% жира"
        case .waist: "Талия"
        }
    }

    var color: Color {
        switch self {
        case .weight: .blue
        case .bodyFat: .orange
        case .waist: .purple
        }
    }
}

struct MeasurementsSectionCard: View {
    @Environment(AppStore.self) private var store
    @State private var showAddSheet = false
    @State private var showAllEntries = false
    @State private var selectedMetric: MeasurementChartMetric = .weight

    private var chronological: [BodyMeasurement] {
        MeasurementAnalyzer.sortedChronological(store.measurements)
    }

    private var summary: MeasurementProgressSummary? {
        MeasurementAnalyzer.summarize(store.measurements)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Промежуточные замеры", systemImage: "ruler.fill")
                    .font(.headline)
                Spacer()
                Button {
                    showAddSheet = true
                } label: {
                    Label("Замер", systemImage: "plus.circle.fill")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            if store.measurements.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Фиксируйте вес, % жира, обхваты и отёки раз в 1–2 недели.")
                        .font(.subheadline)
                    Text("Если есть отёк, солёный ужин или взвешивание не натощак — приложение учтёт водную поправку, чтобы скачки воды не сбивали прогресс.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                if let summary {
                    deltaPillsRow(summary)
                    chartSection
                } else {
                    Text("Добавьте ещё один замер позже — здесь появятся динамика и график чистого веса без водных скачков.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()

                let visible = showAllEntries ? store.measurements : Array(store.measurements.prefix(6))
                ForEach(visible) { item in
                    MeasurementRow(item: item) {
                        Task { await store.deleteMeasurement(item) }
                    }
                    if item.id != visible.last?.id {
                        Divider()
                    }
                }

                if store.measurements.count > 6 {
                    Button(showAllEntries ? "Свернуть" : "Показать все (\(store.measurements.count))") {
                        withAnimation { showAllEntries.toggle() }
                    }
                    .font(.caption.weight(.semibold))
                }
            }
        }
        .nutriCard()
        .sheet(isPresented: $showAddSheet) {
            AddMeasurementSheet()
                .environment(store)
        }
    }

    @ViewBuilder
    private func deltaPillsRow(_ summary: MeasurementProgressSummary) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if summary.hasWaterAdjustedEntries {
                    DeltaPill(
                        title: "Чистый вес",
                        value: String(format: "%+.1f кг", summary.adjustedWeightDeltaKg),
                        color: .blue
                    )
                } else {
                    DeltaPill(
                        title: "Вес",
                        value: String(format: "%+.1f кг", summary.weightDeltaKg),
                        color: .blue
                    )
                }
                if let bfDelta = summary.bodyFatDeltaPercent {
                    DeltaPill(
                        title: "Жир",
                        value: String(format: "%+.1f%%", bfDelta),
                        color: bfDelta <= 0 ? .green : .orange
                    )
                }
                if let lbmDelta = summary.leanMassDeltaKg {
                    DeltaPill(
                        title: "Мышцы",
                        value: String(format: "%+.1f кг", lbmDelta),
                        color: lbmDelta >= 0 ? .teal : .orange
                    )
                }
                if let waistDelta = summary.waistDeltaCm {
                    DeltaPill(
                        title: "Талия",
                        value: String(format: "%+.1f см", waistDelta),
                        color: waistDelta <= 0 ? .green : .orange
                    )
                }
            }
        }
    }

    @ViewBuilder
    private var chartSection: some View {
        let series: [(date: String, value: Double, rawWeight: Double, hasWater: Bool)] = chronological.compactMap { m in
            switch selectedMetric {
            case .weight:
                return (m.measuredDate, m.adjustedWeightKg, m.weightKg, m.estimatedWaterOffsetKg > 0)
            case .bodyFat:
                guard let bf = m.bodyFatPercent else { return nil }
                return (m.measuredDate, bf, bf, false)
            case .waist:
                guard let w = m.waistCm else { return nil }
                return (m.measuredDate, w, w, false)
            }
        }

        VStack(alignment: .leading, spacing: 8) {
            Picker("Метрика", selection: $selectedMetric) {
                ForEach(MeasurementChartMetric.allCases) { metric in
                    Text(metric.titleRu).tag(metric)
                }
            }
            .pickerStyle(.segmented)

            if series.count >= 2 {
                Chart {
                    ForEach(Array(series.enumerated()), id: \.offset) { _, pt in
                        if selectedMetric == .weight && pt.hasWater {
                            PointMark(
                                x: .value("Дата", shortDate(pt.date)),
                                y: .value("На весах", pt.rawWeight)
                            )
                            .foregroundStyle(Color.cyan.opacity(0.6))
                            .symbolSize(36)
                        }

                        LineMark(
                            x: .value("Дата", shortDate(pt.date)),
                            y: .value(selectedMetric.titleRu, pt.value)
                        )
                        .foregroundStyle(selectedMetric.color)
                        .interpolationMethod(.catmullRom)

                        PointMark(
                            x: .value("Дата", shortDate(pt.date)),
                            y: .value(selectedMetric.titleRu, pt.value)
                        )
                        .foregroundStyle(selectedMetric.color)
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 150)

                if selectedMetric == .weight && chronological.contains(where: { $0.estimatedWaterOffsetKg > 0 }) {
                    Text("Синяя линия — чистый вес без отёков и воды; голубые точки — вес на весах.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Для графика «\(selectedMetric.titleRu)» нужно минимум 2 замера с этим параметром.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            }
        }
    }

    private func shortDate(_ iso: String) -> String {
        let parts = iso.split(separator: "-")
        guard parts.count == 3 else { return iso }
        return "\(parts[2]).\(parts[1])"
    }
}

private struct DeltaPill: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(color)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct MeasurementRow: View {
    let item: BodyMeasurement
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(formattedDate(item.measuredDate))
                        .font(.subheadline.weight(.semibold))
                    Text("\(String(format: "%.1f", item.weightKg)) кг")
                        .font(.subheadline.bold().monospacedDigit())
                    if let bf = item.bodyFatPercent {
                        Text("· \(String(format: "%.1f", bf))% жира")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.orange)
                    }
                    if let lbm = item.leanBodyMassKg {
                        Text("· сух. \(String(format: "%.1f", lbm)) кг")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.blue)
                    }
                }

                if item.estimatedWaterOffsetKg > 0 {
                    let tagTitles = item.conditionTags.compactMap { MeasurementConditionTag(rawValue: $0)?.titleRu }
                    let parts = ([item.edemaLevel != .none ? item.edemaLevel.titleRu : nil] + tagTitles.map { Optional($0) }).compactMap { $0 }
                    Text("💧 \(parts.joined(separator: " · ")) → чистый ~\(String(format: "%.1f", item.adjustedWeightKg)) кг")
                        .font(.caption)
                        .foregroundStyle(.cyan)
                }

                let girths = [
                    item.waistCm.map { "Талия \(String(format: "%.1f", $0))" },
                    item.chestCm.map { "Грудь \(String(format: "%.1f", $0))" },
                    item.armCm.map { "Рука \(String(format: "%.1f", $0))" },
                    item.hipCm.map { "Бёдра \(String(format: "%.1f", $0))" }
                ].compactMap { $0 }

                if !girths.isEmpty {
                    Text(girths.joined(separator: " · ") + " см")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if !item.note.isEmpty {
                    Text(item.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private func formattedDate(_ iso: String) -> String {
        let p = DateFormatter()
        p.calendar = Calendar(identifier: .gregorian)
        p.locale = Locale(identifier: "en_US_POSIX")
        p.dateFormat = "yyyy-MM-dd"
        guard let d = p.date(from: iso) else { return iso }
        let out = DateFormatter()
        out.locale = Locale(identifier: "ru_RU")
        out.dateFormat = "d MMM yyyy"
        return out.string(from: d)
    }
}

struct AddMeasurementSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var measuredDate = Date()
    @State private var weightText = ""
    @State private var bodyFatText = ""
    @State private var waistText = ""
    @State private var chestText = ""
    @State private var armText = ""
    @State private var hipText = ""
    @State private var edemaLevel: EdemaLevel = .none
    @State private var selectedTags: Set<String> = []
    @State private var note = ""
    @State private var syncProfile = true

    private var parsedWeight: Double? {
        let cleaned = weightText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let v = Double(cleaned), (30.0...300.0).contains(v) else { return nil }
        return v
    }

    private var waterOffsetPreview: Double {
        guard let w = parsedWeight else { return 0 }
        return MeasurementAnalyzer.estimateWaterOffsetKg(
            weightKg: w,
            edemaLevel: edemaLevel,
            conditionTags: Array(selectedTags)
        )
    }

    private func parseOptional(_ text: String, range: ClosedRange<Double>) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let v = Double(cleaned), range.contains(v) else { return nil }
        return v
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Основные показатели") {
                    DatePicker("Дата замера", selection: $measuredDate, in: ...Date(), displayedComponents: .date)
                    HStack {
                        Text("Вес (кг)")
                        Spacer()
                        TextField("76.0", text: $weightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 100)
                    }
                    HStack {
                        Text("Процент жира (%)")
                        Spacer()
                        TextField("необязательно", text: $bodyFatText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 120)
                    }
                }

                Section("Состояние и отёки") {
                    Picker("Отёчность", selection: $edemaLevel) {
                        ForEach(EdemaLevel.allCases) { level in
                            Text(level.shortTitleRu).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(MeasurementConditionTag.allCases) { tag in
                            let isSelected = selectedTags.contains(tag.rawValue)
                            Button {
                                Haptics.impact(.light)
                                if isSelected {
                                    selectedTags.remove(tag.rawValue)
                                } else {
                                    selectedTags.insert(tag.rawValue)
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: tag.symbol)
                                        .font(.caption)
                                    Text(tag.titleRu)
                                        .font(.caption.weight(.medium))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(isSelected ? Color.cyan.opacity(0.2) : NutriTheme.tertiaryBackground)
                                .foregroundStyle(isSelected ? .cyan : .primary)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)

                    if let w = parsedWeight, waterOffsetPreview > 0 {
                        let cleanWeight = max(30.0, (w - waterOffsetPreview).rounded(toPlaces: 1))
                        Label(
                            "Поправка на воду/отёки: ≈ −\(String(format: "%.1f", waterOffsetPreview)) кг → чистый вес ≈ \(String(format: "%.1f", cleanWeight)) кг",
                            systemImage: "drop.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(.cyan)
                    }
                }

                Section("Обхваты в см (необязательно)") {
                    GirthFieldRow(title: "Талия", text: $waistText)
                    GirthFieldRow(title: "Грудь", text: $chestText)
                    GirthFieldRow(title: "Бицепс / рука", text: $armText)
                    GirthFieldRow(title: "Бёдра", text: $hipText)
                }

                Section("Дополнительно") {
                    TextField("Заметка (например: после солёного ужина)", text: $note)
                    Toggle("Обновить вес в профиле (с учётом поправки)", isOn: $syncProfile)
                }
            }
            .navigationTitle("Новый замер")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        guard let w = parsedWeight else { return }
                        let input = BodyMeasurementInput(
                            measuredDate: AppStore.dateKey(for: measuredDate),
                            weightKg: w,
                            bodyFatPercent: parseOptional(bodyFatText, range: 3.0...65.0),
                            waistCm: parseOptional(waistText, range: 40.0...200.0),
                            chestCm: parseOptional(chestText, range: 50.0...200.0),
                            armCm: parseOptional(armText, range: 15.0...80.0),
                            hipCm: parseOptional(hipText, range: 50.0...200.0),
                            edemaLevel: edemaLevel,
                            conditionTags: Array(selectedTags),
                            note: note.trimmingCharacters(in: .whitespaces),
                            syncProfile: syncProfile
                        )
                        Task {
                            await store.addMeasurement(input)
                            dismiss()
                        }
                    }
                    .disabled(parsedWeight == nil)
                }
            }
            .onAppear {
                if weightText.isEmpty, let p = store.profile {
                    weightText = String(format: "%.1f", p.weightKg).replacingOccurrences(of: ".0", with: "")
                    if let bf = p.bodyFatPercent {
                        bodyFatText = String(format: "%.1f", bf).replacingOccurrences(of: ".0", with: "")
                    }
                }
            }
        }
    }
}

private struct GirthFieldRow: View {
    let title: String
    @Binding var text: String

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField("см", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 100)
        }
    }
}
