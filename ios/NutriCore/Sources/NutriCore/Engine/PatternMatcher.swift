import Foundation

public enum PatternMatcher {
    private struct BuiltinFood {
        let name: String
        let keywords: [String]
        let defaultGrams: Double
        let kcal: Double
        let protein: Double
        let fat: Double
        let carbs: Double
        let fiber: Double
        let micros: [String: Double]
    }

    private static let builtinFoods: [BuiltinFood] = [
        BuiltinFood(name: "Куриная грудка", keywords: ["курица", "куриная грудка", "филе куриное", "грудка"], defaultGrams: 180, kcal: 113, protein: 23.6, fat: 1.9, carbs: 0.4, fiber: 0, micros: ["vitamin_b12": 0.3, "potassium": 256, "magnesium": 29, "zinc": 1.0, "vitamin_a": 6]),
        BuiltinFood(name: "Курица на кости (окорочок / бедро)", keywords: ["окорочок", "окорочка", "на кости", "бедро куриное", "голень куриная", "крылья куриные"], defaultGrams: 200, kcal: 215, protein: 19.0, fat: 15.0, carbs: 0, fiber: 0, micros: ["vitamin_b12": 0.4, "zinc": 1.6, "iron": 1.0, "potassium": 220, "vitamin_a": 28]),
        BuiltinFood(name: "Индейка филе", keywords: ["индейка", "филе индейки"], defaultGrams: 180, kcal: 115, protein: 24.0, fat: 1.6, carbs: 0, fiber: 0, micros: ["zinc": 1.7, "potassium": 249, "iron": 0.9, "vitamin_a": 4]),
        BuiltinFood(name: "Говядина постная", keywords: ["говядина", "стейк", "мясо"], defaultGrams: 180, kcal: 187, protein: 18.9, fat: 12.4, carbs: 0, fiber: 0, micros: ["iron": 2.7, "zinc": 4.8, "vitamin_b12": 2.6, "potassium": 318]),
        BuiltinFood(name: "Печень говяжья", keywords: ["печень", "печенка"], defaultGrams: 150, kcal: 135, protein: 20.4, fat: 3.6, carbs: 3.9, fiber: 0, micros: ["vitamin_a": 4970, "iron": 6.5, "vitamin_b12": 59, "folate": 290, "zinc": 4]),
        BuiltinFood(name: "Лосось / сёмга", keywords: ["лосось", "семга", "форель", "красная рыба"], defaultGrams: 150, kcal: 208, protein: 20.4, fat: 13.4, carbs: 0, fiber: 0, micros: ["omega3": 2.2, "vitamin_d": 11, "vitamin_b12": 3.2, "potassium": 363, "vitamin_a": 12]),
        BuiltinFood(name: "Треска / белая рыба", keywords: ["треска", "минтай", "белая рыба", "хек"], defaultGrams: 170, kcal: 82, protein: 17.8, fat: 0.7, carbs: 0, fiber: 0, micros: ["vitamin_b12": 0.9, "potassium": 413, "magnesium": 32, "vitamin_a": 12]),
        BuiltinFood(name: "Яйца куриные", keywords: ["яйцо", "яйца", "яичница", "омлет"], defaultGrams: 120, kcal: 155, protein: 12.6, fat: 11.0, carbs: 0.7, fiber: 0, micros: ["vitamin_a": 160, "vitamin_d": 2.0, "vitamin_b12": 1.1, "iron": 1.8]),
        BuiltinFood(name: "Творог 5%", keywords: ["творог", "сырники"], defaultGrams: 180, kcal: 121, protein: 17.2, fat: 5.0, carbs: 1.8, fiber: 0, micros: ["calcium": 164, "vitamin_a": 35, "vitamin_b12": 0.4]),
        BuiltinFood(name: "Сыр твёрдый", keywords: ["сыр", "пармезан", "чеддер"], defaultGrams: 40, kcal: 350, protein: 25.0, fat: 27.0, carbs: 0, fiber: 0, micros: ["calcium": 720, "vitamin_a": 265, "zinc": 3.1]),
        BuiltinFood(name: "Гречка отварная", keywords: ["гречка", "гречневая каша"], defaultGrams: 200, kcal: 110, protein: 4.2, fat: 1.1, carbs: 21.3, fiber: 2.7, micros: ["magnesium": 51, "iron": 1.3, "potassium": 110]),
        BuiltinFood(name: "Рис отварной", keywords: ["рис", "рисовая каша"], defaultGrams: 200, kcal: 130, protein: 2.7, fat: 0.3, carbs: 28.2, fiber: 0.4, micros: ["magnesium": 12, "potassium": 35]),
        BuiltinFood(name: "Овсянка на воде", keywords: ["овсянка", "овсяная каша", "геркулес"], defaultGrams: 250, kcal: 68, protein: 2.4, fat: 1.4, carbs: 12.0, fiber: 1.7, micros: ["magnesium": 27, "iron": 0.9, "zinc": 0.8]),
        BuiltinFood(name: "Макароны отварные", keywords: ["макароны", "паста", "спагетти"], defaultGrams: 200, kcal: 131, protein: 5.0, fat: 1.1, carbs: 25.0, fiber: 1.8, micros: ["iron": 0.7, "magnesium": 18]),
        BuiltinFood(name: "Картофель отварной", keywords: ["картофель", "картошка", "пюре"], defaultGrams: 200, kcal: 86, protein: 2.0, fat: 0.1, carbs: 19.7, fiber: 1.8, micros: ["potassium": 379, "vitamin_c": 13, "magnesium": 22]),
        BuiltinFood(name: "Батат запечённый", keywords: ["батат", "сладкий картофель"], defaultGrams: 180, kcal: 90, protein: 2.0, fat: 0.2, carbs: 20.7, fiber: 3.3, micros: ["vitamin_a": 961, "potassium": 475, "vitamin_c": 19.6]),
        BuiltinFood(name: "Морковь свежая", keywords: ["морковь", "морковка"], defaultGrams: 100, kcal: 41, protein: 0.9, fat: 0.2, carbs: 9.6, fiber: 2.8, micros: ["vitamin_a": 835, "potassium": 320, "vitamin_c": 5.9]),
        BuiltinFood(name: "Тыква запечённая", keywords: ["тыква"], defaultGrams: 180, kcal: 26, protein: 1.0, fat: 0.1, carbs: 6.5, fiber: 0.5, micros: ["vitamin_a": 426, "potassium": 340, "vitamin_c": 9.0]),
        BuiltinFood(name: "Шпинат свежий", keywords: ["шпинат"], defaultGrams: 80, kcal: 23, protein: 2.9, fat: 0.4, carbs: 3.6, fiber: 2.2, micros: ["vitamin_a": 469, "folate": 194, "iron": 2.7, "magnesium": 79, "potassium": 558, "vitamin_c": 28]),
        BuiltinFood(name: "Огурец свежий", keywords: ["огурец", "огурцы"], defaultGrams: 150, kcal: 15, protein: 0.7, fat: 0.1, carbs: 3.0, fiber: 0.5, micros: ["potassium": 147, "vitamin_c": 2.8, "vitamin_a": 5]),
        BuiltinFood(name: "Помидор свежий", keywords: ["помидор", "помидоры", "томат", "томаты"], defaultGrams: 150, kcal: 18, protein: 0.9, fat: 0.2, carbs: 3.9, fiber: 1.2, micros: ["vitamin_c": 13.7, "potassium": 237, "vitamin_a": 42]),
        BuiltinFood(name: "Брокколи", keywords: ["брокколи"], defaultGrams: 150, kcal: 34, protein: 2.8, fat: 0.4, carbs: 6.6, fiber: 2.6, micros: ["vitamin_c": 89.2, "folate": 63, "potassium": 316, "calcium": 47, "vitamin_a": 31]),
        BuiltinFood(name: "Авокадо", keywords: ["авокадо"], defaultGrams: 100, kcal: 160, protein: 2.0, fat: 14.7, carbs: 8.5, fiber: 6.7, micros: ["potassium": 485, "folate": 81, "vitamin_e": 2.1, "magnesium": 29]),
        BuiltinFood(name: "Банан", keywords: ["банан", "бананы"], defaultGrams: 120, kcal: 89, protein: 1.1, fat: 0.3, carbs: 22.8, fiber: 2.6, micros: ["potassium": 358, "magnesium": 27, "vitamin_c": 8.7]),
        BuiltinFood(name: "Яблоко", keywords: ["яблоко", "яблоки"], defaultGrams: 160, kcal: 52, protein: 0.3, fat: 0.2, carbs: 13.8, fiber: 2.4, micros: ["potassium": 107, "vitamin_c": 4.6, "vitamin_a": 3]),
        BuiltinFood(name: "Протеин сывороточный", keywords: ["протеин", "шейк", "коктейль"], defaultGrams: 30, kcal: 390, protein: 78.0, fat: 4.5, carbs: 8.0, fiber: 0.5, micros: ["calcium": 420])
    ]

    public static func normalizeRu(_ text: String) -> String {
        text
            .lowercased()
            .replacingOccurrences(of: "ё", with: "е")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    public static func parsePriceRub(from text: String) -> Double? {
        let norm = normalizeRu(text)
        let pattern = #"(\d+(?:[.,]\d+)?)\s*(?:₽|руб(?:л(?:ей|я)?)?\.?|р\.?(?=\s|$|[,;.]))"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let range = NSRange(norm.startIndex..., in: norm)
        guard let match = regex.firstMatch(in: norm, range: range),
              let numRange = Range(match.range(at: 1), in: norm) else {
            return nil
        }
        let numStr = String(norm[numRange]).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(numStr), value > 0 else { return nil }
        return value
    }

    public static func parsePriceYuan(from text: String) -> Double? {
        let norm = normalizeRu(text)
        let pattern = #"(\d+(?:[.,]\d+)?)\s*(?:¥|юан(?:ей|я|ь)?|cny|rmb)(?=\s|$|[,;.])"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let range = NSRange(norm.startIndex..., in: norm)
        guard let match = regex.firstMatch(in: norm, range: range),
              let numRange = Range(match.range(at: 1), in: norm) else {
            return nil
        }
        let numStr = String(norm[numRange]).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(numStr), value > 0 else { return nil }
        return value
    }

    public static func estimateEdibleGramsFromYuan(text: String, yuan: Double) -> Double? {
        guard yuan > 0 else { return nil }
        let norm = normalizeRu(text)
        let boneInKeywords = ["на кости", "окороч", "голен", "крыл", "бедр", "ребр", "рульк"]
        if boneInKeywords.contains(where: { norm.contains($0) }) {
            let totalGrams = (yuan / 5.0) * 100.0
            return (totalGrams * 0.67).rounded(toPlaces: 1)
        }
        let breastKeywords = ["грудк", "филе", "индейк", "куриц", "мяс"]
        if breastKeywords.contains(where: { norm.contains($0) }) {
            return ((yuan / 4.0) * 100.0).rounded(toPlaces: 1)
        }
        return nil
    }

    public static func parseGrams(from text: String) -> Double? {
        let norm = normalizeRu(text)
        let kgPattern = #"(\d+(?:[.,]\d+)?)\s*кг"#
        if let kgRegex = try? NSRegularExpression(pattern: kgPattern, options: [.caseInsensitive]),
           let match = kgRegex.firstMatch(in: norm, range: NSRange(norm.startIndex..., in: norm)),
           let numRange = Range(match.range(at: 1), in: norm),
           let val = Double(String(norm[numRange]).replacingOccurrences(of: ",", with: ".")),
           val > 0 {
            return (val * 1000.0).rounded(toPlaces: 1)
        }

        let gPattern = #"(\d+(?:[.,]\d+)?)\s*(?:гр?\.?(?=\s|$|[,;.])|грамм(?:а|ов)?)"#
        guard let regex = try? NSRegularExpression(pattern: gPattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: norm, range: NSRange(norm.startIndex..., in: norm)),
              let numRange = Range(match.range(at: 1), in: norm) else {
            return nil
        }
        let numStr = String(norm[numRange]).replacingOccurrences(of: ",", with: ".")
        guard let val = Double(numStr), val > 0 else { return nil }
        return val.rounded(toPlaces: 1)
    }

    public static func match(segment: String, patterns: [FoodPattern]) -> MealItem? {
        let normSeg = normalizeRu(segment)
        let ordered = patterns.sorted {
            if $0.useCount != $1.useCount { return $0.useCount > $1.useCount }
            return $0.name.count > $1.name.count
        }
        for pattern in ordered {
            var keywords = [normalizeRu(pattern.name)] + pattern.aliases.map { normalizeRu($0) }
            if let first = normalizeRu(pattern.name).split(separator: " ").first, first.count >= 4 {
                keywords.append(String(first))
            }
            let matched = keywords.contains { kw in
                guard !kw.isEmpty else { return false }
                if normSeg.contains(kw) { return true }
                if kw.count >= 5 {
                    let stem = String(kw.dropLast())
                    return normSeg.contains(stem)
                }
                return false
            }
            if matched {
                let explicitGrams = parseGrams(from: segment)
                let price = parsePriceRub(from: segment)
                let grams: Double
                let resolvedPrice: Double?
                if let g = explicitGrams {
                    grams = g
                    resolvedPrice = price ?? pattern.pricePerKgRub.map { (($0 * g) / 1000.0).rounded(toPlaces: 1) }
                } else if let p = price {
                    grams = pattern.grams(forPriceRub: p)
                    resolvedPrice = p.rounded(toPlaces: 1)
                } else {
                    grams = pattern.defaultGrams
                    resolvedPrice = pattern.defaultPriceRub
                }
                return pattern.buildMealItem(grams: grams, priceRub: resolvedPrice)
            }
        }
        return nil
    }

    public static func estimateLocalFallback(
        text: String,
        patterns: [FoodPattern],
        plan: DailyNutritionPlan,
        currentDailyMicros: [String: Double] = [:]
    ) -> AnalyzeMealResponse {
        let splitRegex = try? NSRegularExpression(pattern: #"[,;\n+]+|\s+и\s+"#, options: [.caseInsensitive])
        let nsText = text as NSString
        var segments: [String] = []
        if let splitRegex {
            var lastEnd = 0
            for match in splitRegex.matches(in: text, range: NSRange(location: 0, length: nsText.length)) {
                let range = NSRange(location: lastEnd, length: match.range.location - lastEnd)
                let part = nsText.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines)
                if !part.isEmpty { segments.append(part) }
                lastEnd = match.range.location + match.range.length
            }
            let tail = nsText.substring(from: lastEnd).trimmingCharacters(in: .whitespacesAndNewlines)
            if !tail.isEmpty { segments.append(tail) }
        } else if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            segments = [text]
        }

        var items: [MealItem] = []
        var patternHits = 0

        for seg in segments {
            if let hit = match(segment: seg, patterns: patterns) {
                items.append(hit)
                patternHits += 1
                continue
            }
            let norm = normalizeRu(seg)
            var best: BuiltinFood?
            var bestLen = 0
            for entry in builtinFoods {
                for kw in entry.keywords where norm.contains(kw) && kw.count > bestLen {
                    best = entry
                    bestLen = kw.count
                }
            }
            if let entry = best {
                let price = parsePriceRub(from: seg)
                let yuanPrice = parsePriceYuan(from: seg)
                let grams: Double
                if let g = parseGrams(from: seg) {
                    grams = entry.name.hasPrefix("Курица на кости") ? (g * 0.67).rounded(toPlaces: 1) : g
                } else if let yp = yuanPrice, let resolved = estimateEdibleGramsFromYuan(text: seg, yuan: yp) {
                    grams = resolved
                } else if let p = price, norm.contains("кури") {
                    grams = ((p / 420.0) * 1000.0).rounded(toPlaces: 1)
                } else {
                    grams = entry.defaultGrams
                }
                let factor = grams / 100.0
                items.append(
                    MealItem(
                        name: entry.name,
                        grams: grams,
                        priceRub: price,
                        calories: (entry.kcal * factor).rounded(toPlaces: 1),
                        protein: (entry.protein * factor).rounded(toPlaces: 1),
                        fat: (entry.fat * factor).rounded(toPlaces: 1),
                        carbs: (entry.carbs * factor).rounded(toPlaces: 1),
                        fiber: (entry.fiber * factor).rounded(toPlaces: 1),
                        micronutrients: entry.micros.mapValues { ($0 * factor).rounded(toPlaces: 2) }
                    )
                )
            } else {
                let grams = parseGrams(from: seg) ?? 150
                let price = parsePriceRub(from: seg)
                items.append(
                    MealItem(
                        name: String(seg.prefix(60)),
                        grams: grams,
                        priceRub: price,
                        calories: (grams * 1.4).rounded(toPlaces: 1),
                        protein: (grams * 0.08).rounded(toPlaces: 1),
                        fat: (grams * 0.05).rounded(toPlaces: 1),
                        carbs: (grams * 0.15).rounded(toPlaces: 1),
                        fiber: (grams * 0.015).rounded(toPlaces: 1)
                    )
                )
            }
        }

        let totals = items.reduce(MacroNutrients.zero) { acc, item in
            acc + MacroNutrients(calories: item.calories, protein: item.protein, fat: item.fat, carbs: item.carbs, fiber: item.fiber)
        }
        var micros: [String: Double] = [:]
        for item in items {
            for (k, v) in item.micronutrients {
                micros[k] = ((micros[k] ?? 0) + v).rounded(toPlaces: 2)
            }
        }
        let warnings = NutritionCalculator.evaluateVitaminWarnings(
            itemMicronutrients: micros,
            currentDaily: currentDailyMicros,
            plan: plan
        )
        let mode = (patternHits > 0 && patternHits == items.count) ? "pattern" : "fallback"
        return AnalyzeMealResponse(
            items: items,
            totals: totals,
            micronutrients: micros,
            warnings: warnings,
            suggestedPatterns: [],
            notes: "Локальный оффлайн-расчёт",
            analysisMode: mode,
            inputSource: mode == "pattern" ? .pattern : .text
        )
    }
}
