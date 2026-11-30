import Foundation

public enum EdemaLevel: String, Codable, Sendable, CaseIterable, Identifiable {
    case none
    case mild
    case moderate
    case strong

    public var id: String { rawValue }

    public var titleRu: String {
        switch self {
        case .none: "Нет отёков"
        case .mild: "Лёгкие отёки"
        case .moderate: "Заметные отёки"
        case .strong: "Сильные отёки"
        }
    }

    public var shortTitleRu: String {
        switch self {
        case .none: "Нет"
        case .mild: "Лёгкие"
        case .moderate: "Заметные"
        case .strong: "Сильные"
        }
    }

    public var baseOffsetKg: Double {
        switch self {
        case .none: 0.0
        case .mild: 0.5
        case .moderate: 1.0
        case .strong: 1.7
        }
    }
}

public enum MeasurementConditionTag: String, Codable, Sendable, CaseIterable, Identifiable {
    case notFasted = "not_fasted"
    case saltyFood = "salty_food"
    case hardWorkout = "hard_workout"
    case poorSleep = "poor_sleep"
    case alcohol = "alcohol"
    case creatine = "creatine"
    case cycle = "cycle"
    case illness = "illness"

    public var id: String { rawValue }

    public var titleRu: String {
        switch self {
        case .notFasted: "Не натощак"
        case .saltyFood: "Солёное / угли"
        case .hardWorkout: "Тяжёлая трен."
        case .poorSleep: "Недосып / стресс"
        case .alcohol: "Алкоголь"
        case .creatine: "Креатин"
        case .cycle: "Цикл / гормоны"
        case .illness: "Болезнь / отёк"
        }
    }

    public var symbol: String {
        switch self {
        case .notFasted: "fork.knife"
        case .saltyFood: "takeoutbag.and.cup.and.straw.fill"
        case .hardWorkout: "dumbbell.fill"
        case .poorSleep: "bed.double.fill"
        case .alcohol: "wineglass.fill"
        case .creatine: "bolt.fill"
        case .cycle: "drop.circle.fill"
        case .illness: "cross.case.fill"
        }
    }

    public var offsetKg: Double {
        switch self {
        case .notFasted: 0.5
        case .saltyFood: 0.4
        case .hardWorkout: 0.4
        case .poorSleep: 0.3
        case .alcohol: 0.5
        case .creatine: 0.7
        case .cycle: 0.7
        case .illness: 0.4
        }
    }
}

public struct BodyMeasurement: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var measuredDate: String
    public var measuredAt: Date
    public var weightKg: Double
    public var bodyFatPercent: Double?
    public var leanBodyMassKg: Double?
    public var waistCm: Double?
    public var chestCm: Double?
    public var armCm: Double?
    public var hipCm: Double?
    public var edemaLevel: EdemaLevel
    public var conditionTags: [String]
    public var estimatedWaterOffsetKg: Double
    public var adjustedWeightKg: Double
    public var note: String

    enum CodingKeys: String, CodingKey {
        case id
        case measuredDate = "measured_date"
        case measuredAt = "measured_at"
        case weightKg = "weight_kg"
        case bodyFatPercent = "body_fat_percent"
        case leanBodyMassKg = "lean_body_mass_kg"
        case waistCm = "waist_cm"
        case chestCm = "chest_cm"
        case armCm = "arm_cm"
        case hipCm = "hip_cm"
        case edemaLevel = "edema_level"
        case conditionTags = "condition_tags"
        case estimatedWaterOffsetKg = "estimated_water_offset_kg"
        case adjustedWeightKg = "adjusted_weight_kg"
        case note
    }

    public init(
        id: String = UUID().uuidString,
        measuredDate: String,
        measuredAt: Date = Date(),
        weightKg: Double,
        bodyFatPercent: Double? = nil,
        leanBodyMassKg: Double? = nil,
        waistCm: Double? = nil,
        chestCm: Double? = nil,
        armCm: Double? = nil,
        hipCm: Double? = nil,
        edemaLevel: EdemaLevel = .none,
        conditionTags: [String] = [],
        estimatedWaterOffsetKg: Double? = nil,
        adjustedWeightKg: Double? = nil,
        note: String = ""
    ) {
        self.id = id
        self.measuredDate = measuredDate
        self.measuredAt = measuredAt
        let roundedWeight = weightKg.rounded(toPlaces: 1)
        self.weightKg = roundedWeight
        self.bodyFatPercent = bodyFatPercent?.rounded(toPlaces: 1)
        self.edemaLevel = edemaLevel
        self.conditionTags = conditionTags

        let offset = (estimatedWaterOffsetKg ?? MeasurementAnalyzer.estimateWaterOffsetKg(
            weightKg: roundedWeight,
            edemaLevel: edemaLevel,
            conditionTags: conditionTags
        )).rounded(toPlaces: 1)
        self.estimatedWaterOffsetKg = offset

        let cleanWeight = (adjustedWeightKg ?? max(30.0, roundedWeight - offset)).rounded(toPlaces: 1)
        self.adjustedWeightKg = cleanWeight

        if let leanBodyMassKg {
            self.leanBodyMassKg = leanBodyMassKg.rounded(toPlaces: 1)
        } else if let bf = bodyFatPercent {
            self.leanBodyMassKg = (cleanWeight * (1.0 - bf / 100.0)).rounded(toPlaces: 1)
        } else {
            self.leanBodyMassKg = nil
        }

        self.waistCm = waistCm?.rounded(toPlaces: 1)
        self.chestCm = chestCm?.rounded(toPlaces: 1)
        self.armCm = armCm?.rounded(toPlaces: 1)
        self.hipCm = hipCm?.rounded(toPlaces: 1)
        self.note = note
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        self.measuredDate = try c.decode(String.self, forKey: .measuredDate)
        self.measuredAt = try c.decodeIfPresent(Date.self, forKey: .measuredAt) ?? Date()
        let rawWeight = try c.decode(Double.self, forKey: .weightKg)
        self.weightKg = rawWeight
        self.bodyFatPercent = try c.decodeIfPresent(Double.self, forKey: .bodyFatPercent)
        self.waistCm = try c.decodeIfPresent(Double.self, forKey: .waistCm)
        self.chestCm = try c.decodeIfPresent(Double.self, forKey: .chestCm)
        self.armCm = try c.decodeIfPresent(Double.self, forKey: .armCm)
        self.hipCm = try c.decodeIfPresent(Double.self, forKey: .hipCm)
        let edema = try c.decodeIfPresent(EdemaLevel.self, forKey: .edemaLevel) ?? .none
        let tags = try c.decodeIfPresent([String].self, forKey: .conditionTags) ?? []
        self.edemaLevel = edema
        self.conditionTags = tags
        let offset = try c.decodeIfPresent(Double.self, forKey: .estimatedWaterOffsetKg)
            ?? MeasurementAnalyzer.estimateWaterOffsetKg(weightKg: rawWeight, edemaLevel: edema, conditionTags: tags)
        self.estimatedWaterOffsetKg = offset
        let clean = try c.decodeIfPresent(Double.self, forKey: .adjustedWeightKg)
            ?? max(30.0, (rawWeight - offset).rounded(toPlaces: 1))
        self.adjustedWeightKg = clean
        if let lbm = try c.decodeIfPresent(Double.self, forKey: .leanBodyMassKg) {
            self.leanBodyMassKg = lbm
        } else if let bf = self.bodyFatPercent {
            self.leanBodyMassKg = (clean * (1.0 - bf / 100.0)).rounded(toPlaces: 1)
        } else {
            self.leanBodyMassKg = nil
        }
        self.note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }
}

public struct BodyMeasurementInput: Codable, Sendable, Equatable {
    public var measuredDate: String
    public var weightKg: Double
    public var bodyFatPercent: Double?
    public var waistCm: Double?
    public var chestCm: Double?
    public var armCm: Double?
    public var hipCm: Double?
    public var edemaLevel: EdemaLevel
    public var conditionTags: [String]
    public var note: String
    public var syncProfile: Bool

    enum CodingKeys: String, CodingKey {
        case measuredDate = "measured_date"
        case weightKg = "weight_kg"
        case bodyFatPercent = "body_fat_percent"
        case waistCm = "waist_cm"
        case chestCm = "chest_cm"
        case armCm = "arm_cm"
        case hipCm = "hip_cm"
        case edemaLevel = "edema_level"
        case conditionTags = "condition_tags"
        case note
        case syncProfile = "sync_profile"
    }

    public init(
        measuredDate: String,
        weightKg: Double,
        bodyFatPercent: Double? = nil,
        waistCm: Double? = nil,
        chestCm: Double? = nil,
        armCm: Double? = nil,
        hipCm: Double? = nil,
        edemaLevel: EdemaLevel = .none,
        conditionTags: [String] = [],
        note: String = "",
        syncProfile: Bool = true
    ) {
        self.measuredDate = measuredDate
        self.weightKg = weightKg
        self.bodyFatPercent = bodyFatPercent
        self.waistCm = waistCm
        self.chestCm = chestCm
        self.armCm = armCm
        self.hipCm = hipCm
        self.edemaLevel = edemaLevel
        self.conditionTags = conditionTags
        self.note = note
        self.syncProfile = syncProfile
    }
}

public struct MeasurementProgressSummary: Sendable, Equatable {
    public var count: Int
    public var weightDeltaKg: Double
    public var adjustedWeightDeltaKg: Double
    public var hasWaterAdjustedEntries: Bool
    public var bodyFatDeltaPercent: Double?
    public var leanMassDeltaKg: Double?
    public var waistDeltaCm: Double?
    public var daysSpan: Int

    public init(
        count: Int,
        weightDeltaKg: Double,
        adjustedWeightDeltaKg: Double,
        hasWaterAdjustedEntries: Bool,
        bodyFatDeltaPercent: Double?,
        leanMassDeltaKg: Double?,
        waistDeltaCm: Double?,
        daysSpan: Int
    ) {
        self.count = count
        self.weightDeltaKg = weightDeltaKg
        self.adjustedWeightDeltaKg = adjustedWeightDeltaKg
        self.hasWaterAdjustedEntries = hasWaterAdjustedEntries
        self.bodyFatDeltaPercent = bodyFatDeltaPercent
        self.leanMassDeltaKg = leanMassDeltaKg
        self.waistDeltaCm = waistDeltaCm
        self.daysSpan = daysSpan
    }
}

public enum MeasurementAnalyzer {
    public static func estimateWaterOffsetKg(
        weightKg: Double,
        edemaLevel: EdemaLevel,
        conditionTags: [String]
    ) -> Double {
        var total = edemaLevel.baseOffsetKg
        let damping = edemaLevel != .none ? 0.5 : 1.0
        var seen = Set<String>()
        for rawTag in conditionTags where !seen.contains(rawTag) {
            seen.insert(rawTag)
            guard let tag = MeasurementConditionTag(rawValue: rawTag) else { continue }
            if tag == .notFasted {
                total += tag.offsetKg
            } else {
                total += tag.offsetKg * damping
            }
        }
        let cap = min(2.8, (weightKg * 0.04).rounded(toPlaces: 1))
        return min(cap, total).rounded(toPlaces: 1)
    }

    public static func sortedChronological(_ measurements: [BodyMeasurement]) -> [BodyMeasurement] {
        measurements.sorted {
            if $0.measuredDate != $1.measuredDate {
                return $0.measuredDate < $1.measuredDate
            }
            return $0.measuredAt < $1.measuredAt
        }
    }

    public static func summarize(_ measurements: [BodyMeasurement]) -> MeasurementProgressSummary? {
        let ordered = sortedChronological(measurements)
        guard let first = ordered.first, let last = ordered.last, ordered.count >= 2 else {
            return nil
        }

        let weightDelta = (last.weightKg - first.weightKg).rounded(toPlaces: 1)
        let adjustedDelta = (last.adjustedWeightKg - first.adjustedWeightKg).rounded(toPlaces: 1)
        let hasWater = ordered.contains { $0.estimatedWaterOffsetKg > 0 }

        let bfValues = ordered.compactMap { $0.bodyFatPercent }
        let bodyFatDelta: Double? = (bfValues.count >= 2)
            ? (bfValues.last! - bfValues.first!).rounded(toPlaces: 1)
            : nil

        let lbmValues = ordered.compactMap { $0.leanBodyMassKg }
        let leanDelta: Double? = (lbmValues.count >= 2)
            ? (lbmValues.last! - lbmValues.first!).rounded(toPlaces: 1)
            : nil

        let waistValues = ordered.compactMap { $0.waistCm }
        let waistDelta: Double? = (waistValues.count >= 2)
            ? (waistValues.last! - waistValues.first!).rounded(toPlaces: 1)
            : nil

        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let daysSpan: Int
        if let d1 = formatter.date(from: first.measuredDate), let d2 = formatter.date(from: last.measuredDate) {
            daysSpan = max(0, Calendar(identifier: .gregorian).dateComponents([.day], from: d1, to: d2).day ?? 0)
        } else {
            daysSpan = 0
        }

        return MeasurementProgressSummary(
            count: ordered.count,
            weightDeltaKg: weightDelta,
            adjustedWeightDeltaKg: adjustedDelta,
            hasWaterAdjustedEntries: hasWater,
            bodyFatDeltaPercent: bodyFatDelta,
            leanMassDeltaKg: leanDelta,
            waistDeltaCm: waistDelta,
            daysSpan: daysSpan
        )
    }
}
