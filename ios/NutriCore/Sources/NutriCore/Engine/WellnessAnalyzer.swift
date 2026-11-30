import Foundation

public enum WellnessAnalyzer {
    public static func baselineMetrics(for level: ActivityLevel) -> (activeCalories: Double, steps: Int) {
        switch level {
        case .sedentary: (250, 4000)
        case .light: (400, 6500)
        case .moderate: (550, 8500)
        case .active: (750, 11000)
        case .veryActive: (950, 13500)
        }
    }

    public static func evaluateActivity(
        log: DailyWellnessLog,
        profile: UserProfile,
        plan: DailyNutritionPlan
    ) -> ActivityAdvice {
        let base = baselineMetrics(for: profile.activityLevel)
        let effectiveBurn: Double
        if log.activeCalories > 0 {
            effectiveBurn = log.activeCalories.rounded()
        } else if log.steps > 0 {
            effectiveBurn = (Double(log.steps) * 0.042).rounded()
        } else {
            effectiveBurn = 0
        }

        let extra = (effectiveBurn - base.activeCalories).rounded()

        if effectiveBurn == 0 && log.steps == 0 {
            return ActivityAdvice(
                shouldIncreaseCalories: false,
                recommendedDeltaKcal: 0,
                baselineActiveCalories: base.activeCalories,
                baselineSteps: base.steps,
                effectiveActiveCalories: 0,
                extraActiveCalories: 0,
                headline: "Подтяните шаги или данные часов",
                explanation: "Базовая норма \(Int(plan.targetMacros.calories)) ккал уже учитывает ваш уровень активности (~\(base.steps) шагов / \(Int(base.activeCalories)) активных ккал)."
            )
        }

        if extra >= 150 {
            let factor: Double
            let maxCap: Double
            switch profile.goal {
            case .cut:
                factor = 0.40
                maxCap = 350
            case .recomp:
                factor = 0.60
                maxCap = 400
            case .maintain:
                factor = 0.85
                maxCap = 550
            case .bulk:
                factor = 1.00
                maxCap = 700
            }

            let rawBonus = min(maxCap, extra * factor)
            var roundedBonus = Int((rawBonus / 50.0).rounded()) * 50
            if roundedBonus < 100 && extra >= 220 {
                roundedBonus = 100
            }

            if roundedBonus >= 50 {
                return ActivityAdvice(
                    shouldIncreaseCalories: true,
                    recommendedDeltaKcal: roundedBonus,
                    baselineActiveCalories: base.activeCalories,
                    baselineSteps: base.steps,
                    effectiveActiveCalories: effectiveBurn,
                    extraActiveCalories: extra,
                    headline: "Стоит добавить +\(roundedBonus) ккал сегодня",
                    explanation: "Вы сожгли на \(Int(extra)) активных ккал больше обычного уровня (\(Int(base.activeCalories)) ккал). Для цели «\(profile.goal.titleRu)» лучше добрать +\(roundedBonus) ккал (в основном углеводами и белком)."
                )
            }
        }

        if extra <= -200 {
            return ActivityAdvice(
                shouldIncreaseCalories: false,
                recommendedDeltaKcal: 0,
                baselineActiveCalories: base.activeCalories,
                baselineSteps: base.steps,
                effectiveActiveCalories: effectiveBurn,
                extraActiveCalories: extra,
                headline: "Увеличивать норму не нужно",
                explanation: "Сегодня активность ниже вашей привычной базы (\(Int(effectiveBurn)) из \(Int(base.activeCalories)) ккал). Держитесь в рамках нормы без добора."
            )
        }

        return ActivityAdvice(
            shouldIncreaseCalories: false,
            recommendedDeltaKcal: 0,
            baselineActiveCalories: base.activeCalories,
            baselineSteps: base.steps,
            effectiveActiveCalories: effectiveBurn,
            extraActiveCalories: extra,
            headline: "Норму увеличивать не стоит — активность в базе",
            explanation: "Ваши \(Int(effectiveBurn)) активных ккал и \(log.steps) шагов уже заложены в дневной расход \(Int(plan.tdee)) ккал."
        )
    }

    public static func evaluateWaterRetention(
        log: DailyWellnessLog,
        profile: UserProfile
    ) -> WaterRetentionRisk {
        var score = 10
        var reasons: [String] = []

        if let sleep = log.sleepHours {
            if sleep < 5.5 {
                score += 35
                reasons.append("Короткий сон (\(String(format: "%.1f", sleep)) ч) повышает кортизол и задержку жидкости")
            } else if sleep < 6.5 {
                score += 22
                reasons.append("Недосып (\(String(format: "%.1f", sleep)) ч) может дать водный плюс утром")
            } else if sleep < 7.0 {
                score += 10
                reasons.append("Сон чуть ниже 7 ч (\(String(format: "%.1f", sleep)) ч)")
            }
        }

        if let quality = log.sleepQuality, quality <= 2 {
            score += 10
            reasons.append("Низкое качество сна (\(quality)/5)")
        }

        if let stress = log.stressLevel {
            if stress >= 4 {
                score += 20
                reasons.append("Высокий стресс (\(stress)/5) задерживает натрий и воду")
            } else if stress == 3 {
                score += 8
                reasons.append("Умеренный стресс (\(stress)/5)")
            }
        }

        if log.muscleSoreness {
            score += 20
            reasons.append("Крепатура / тяжёлая тренировка (микровоспаление удерживает воду в мышцах)")
        } else {
            let base = baselineMetrics(for: profile.activityLevel).activeCalories
            let burn = log.activeCalories > 0 ? log.activeCalories : Double(log.steps) * 0.042
            if burn - base >= 300 {
                score += 15
                reasons.append("Повышенная нагрузка сегодня (+\(Int(burn - base)) ккал к базе)")
            }
        }

        if log.saltyOrLateMeal {
            score += 22
            reasons.append("Солёный или поздний приём пищи накапливает гликоген и воду")
        }

        if let rhr = log.restingHr, rhr >= 78 {
            score += 10
            reasons.append("Повышенный пульс покоя (\(rhr) уд/мин)")
        }

        let clamped = max(5, min(95, score))
        let level: String
        let shiftRange: String
        let advice: String

        if clamped >= 65 {
            level = "high"
            shiftRange = "+0.8…+1.6 кг"
            advice = "Если завтра на весах будет плюс \(shiftRange) — это вода, а не жир. Пейте достаточно чистой воды, не урезайте жёстко калории и постарайтесь выспаться."
        } else if clamped >= 35 {
            level = "moderate"
            shiftRange = "+0.4…+0.8 кг"
            advice = "Вероятен небольшой утренний отёк (\(shiftRange)). Поможет спокойная прогулка, вода и меньше соли вечером."
        } else {
            level = "low"
            shiftRange = "+0.0…+0.3 кг"
            advice = "Фон спокойный — утреннее взвешивание с высокой вероятностью покажет ваш реальный вес без лишней воды."
        }

        if reasons.isEmpty {
            reasons.append("Сон, стресс и нагрузка в спокойном диапазоне")
        }

        return WaterRetentionRisk(
            chancePercent: clamped,
            level: level,
            estimatedShiftRangeKg: shiftRange,
            reasons: reasons,
            advice: advice
        )
    }

    public static func parseHealthSyncURL(_ url: URL) -> DailyWellnessLog? {
        guard url.scheme?.lowercased() == "nutripulse" else { return nil }
        let hostOrPath = (url.host ?? "") + url.path
        guard hostOrPath.contains("health-sync") else { return nil }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }

        let items = Dictionary(
            uniqueKeysWithValues: (components.queryItems ?? []).compactMap { item -> (String, String)? in
                guard let v = item.value else { return nil }
                return (item.name.lowercased(), v)
            }
        )

        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let dateStr = items["date"].flatMap { $0.count == 10 ? $0 : nil } ?? formatter.string(from: Date())

        func parseDouble(_ key: String) -> Double? {
            guard let raw = items[key]?.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces),
                  let val = Double(raw) else { return nil }
            return val
        }

        func parseInt(_ key: String) -> Int? {
            if let raw = items[key]?.trimmingCharacters(in: .whitespaces), let val = Int(raw) {
                return val
            }
            if let d = parseDouble(key) {
                return Int(d.rounded())
            }
            return nil
        }

        return DailyWellnessLog(
            logDate: dateStr,
            steps: max(0, parseInt("steps") ?? 0),
            activeCalories: max(0, parseDouble("active_kcal") ?? parseDouble("active_calories") ?? 0),
            sleepHours: parseDouble("sleep_h").map { min(24, max(0, $0)).rounded(toPlaces: 2) },
            restingHr: parseInt("rhr").map { min(220, max(30, $0)) },
            source: "watch_shortcut"
        )
    }

    public static let defaultStretchRoutines: [StretchRoutine] = [
        StretchRoutine(
            id: "desk_reset",
            title: "Перерыв за столом",
            subtitle: "Быстрое снятие зажима в грудном отделе и шее",
            totalMinutes: 3,
            symbol: "desktopcomputer",
            exercises: [
                StretchExercise(
                    id: "desk_breath",
                    title: "Вытяжение макушкой + дыхание",
                    durationSeconds: 40,
                    repsHint: "5 глубоких вдохов",
                    instructions: "Сядьте симметрично на обе седалищные кости, опустите плечи вниз и потянитесь макушкой вверх. На вдохе расширяйте рёбра в стороны.",
                    safetyCue: "Без прогиба в пояснице, подбородок слегка подобран.",
                    symbol: "lungs.fill"
                ),
                StretchExercise(
                    id: "wall_angels",
                    title: "Ангелы у стены (или стоя)",
                    durationSeconds: 50,
                    repsHint: "10 плавных подъёмов",
                    instructions: "Прижмите затылок, лопатки и крестец к стене (колени слегка согнуты). Плавно скользите руками вверх и вниз, сводя лопатки к центру.",
                    safetyCue: "Симметрично для обеих рук; если поясница отрывается — уменьшите амплитуду.",
                    symbol: "figure.arms.open"
                ),
                StretchExercise(
                    id: "chin_tucks",
                    title: "Ретракция шеи (подбородок назад)",
                    durationSeconds: 40,
                    repsHint: "8–10 повторений",
                    instructions: "Мягко сдвиньте подбородок горизонтально назад, вытягивая заднюю поверхность шеи, задержитесь на 2 секунды и расслабьтесь.",
                    safetyCue: "Движение строго горизонтальное, без наклона головы вниз.",
                    symbol: "figure.stand"
                ),
                StretchExercise(
                    id: "chest_opener",
                    title: "Раскрытие грудных мышц в проёме",
                    durationSeconds: 50,
                    repsHint: "по 25 сек на сторону",
                    instructions: "Упритесь предплечьем в дверной косяк под углом 90° и мягко подайте корпус вперёд до комфортного натяжения груди и передней дельты.",
                    safetyCue: "Обязательно одинаково мягко проработайте левую и правую стороны.",
                    symbol: "figure.walk"
                )
            ]
        ),
        StretchRoutine(
            id: "morning_spine",
            title: "Утренняя мобилизация спины",
            subtitle: "Мягкая симметричная разминка на коврике",
            totalMinutes: 7,
            symbol: "sunrise.fill",
            exercises: [
                StretchExercise(
                    id: "cat_cow",
                    title: "Кошка–корова (плавная волна)",
                    durationSeconds: 60,
                    repsHint: "10–12 спокойных циклов",
                    instructions: "На четвереньках: на выдохе мягко округляйте спину вверх, на вдохе плавно возвращайтесь в нейтральный или лёгкий прогиб грудного отдела.",
                    safetyCue: "Двигайтесь в комфортной амплитуде без боли и резких рывков.",
                    symbol: "figure.mind.and.body"
                ),
                StretchExercise(
                    id: "child_pose",
                    title: "Поза ребёнка с вытяжением",
                    durationSeconds: 60,
                    repsHint: "6 глубоких вдохов",
                    instructions: "Опустите таз на пятки, вытяните руки вперёд по коврику и дышите в заднюю часть спины и рёбер.",
                    safetyCue: "Держите руки строго симметрично по центру.",
                    symbol: "bed.double.fill"
                ),
                StretchExercise(
                    id: "bird_dog",
                    title: "Птица–собака (стабилизация кора)",
                    durationSeconds: 80,
                    repsHint: "по 6 раз на сторону",
                    instructions: "Из упора на четвереньках медленно вытяните противоположные руку и ногу до одной линии с корпусом, удерживая 2 секунды.",
                    safetyCue: "Таз и плечи остаются ровными, без завала на бок.",
                    symbol: "figure.core.training"
                ),
                StretchExercise(
                    id: "glute_bridge",
                    title: "Ягодичный мостик",
                    durationSeconds: 60,
                    repsHint: "12–15 подъёмов",
                    instructions: "Лёжа на спине с согнутыми коленями, подкрутите таз и поднимите его за счёт ягодиц, не переразгибая поясницу.",
                    safetyCue: "Стопы симметрично на ширине таза, шея расслаблена.",
                    symbol: "figure.strengthtraining.functional"
                ),
                StretchExercise(
                    id: "thoracic_open",
                    title: "Раскрытие грудного отдела лёжа на боку",
                    durationSeconds: 80,
                    repsHint: "по 5 раз в обе стороны",
                    instructions: "Лёжа на боку, согните верхнее колено на полу перед собой и плавно отведите верхнюю руку назад, провожая её взглядом.",
                    safetyCue: "Колено остаётся прижатым к полу; вращение идёт в грудном отделе.",
                    symbol: "arrow.triangle.2.circlepath"
                )
            ]
        ),
        StretchRoutine(
            id: "evening_decompression",
            title: "Вечерняя разгрузка поясницы",
            subtitle: "Снятие усталости после сидячего дня или тренировки",
            totalMinutes: 6,
            symbol: "moon.stars.fill",
            exercises: [
                StretchExercise(
                    id: "legs_up",
                    title: "Декомпрессия 90/90 (голени на стул)",
                    durationSeconds: 90,
                    repsHint: "8 спокойных циклов дыхания",
                    instructions: "Лягте на спину, положите голени на диван или стул под углом 90° в коленях и тазобедренных суставах, расслабьте поясницу.",
                    safetyCue: "Отлично снимает нагрузку с позвоночника перед сном.",
                    symbol: "moon.zzz.fill"
                ),
                StretchExercise(
                    id: "dead_bug",
                    title: "Мёртвый жук (глубокий кор)",
                    durationSeconds: 80,
                    repsHint: "по 6–8 раз на сторону",
                    instructions: "Лёжа на спине с прижатой поясницей, поочерёдно опускайте противоположные руку и ногу, контролируя пресс.",
                    safetyCue: "Если поясница отрывается от пола — не опускайте ногу слишком низко.",
                    symbol: "figure.core.training"
                ),
                StretchExercise(
                    id: "knees_to_chest",
                    title: "Мягкое подтягивание коленей к груди",
                    durationSeconds: 60,
                    repsHint: "удерживайте с ровным дыханием",
                    instructions: "Обхватите оба колена руками, прижав крестец к полу, и слегка покачайтесь из стороны в сторону.",
                    safetyCue: "Плечи лежат на полу, не тянитесь головой к коленям.",
                    symbol: "heart.fill"
                ),
                StretchExercise(
                    id: "prone_cobra",
                    title: "Лёгкое разгибание лёжа на животе",
                    durationSeconds: 60,
                    repsHint: "8 спокойных повторений",
                    instructions: "Лёжа на животе с руками вдоль тела, приподнимите грудь на 3–5 см, сведя лопатки и глядя в пол.",
                    safetyCue: "Без резких прогибов; укрепляет симметричный мышечный корсет спины.",
                    symbol: "figure.mind.and.body"
                )
            ]
        )
    ]
}
