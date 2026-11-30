import Foundation

public struct VitaminSpec: Sendable {
    public let key: VitaminKey
    public let rdiMale: Double
    public let rdiFemale: Double
    public let upperLimit: Double
    public let excessRatio: Double
    public let deficientRatio: Double
    public let avoidOnExcess: [String]
    public let preferOnExcess: [String]
    public let preferOnDeficient: [String]
    public let noteNormal: String
    public let noteExcess: String
    public let noteDeficient: String
}

public enum NutritionCalculator {
    public static let vitaminSpecs: [VitaminSpec] = [
        VitaminSpec(
            key: .vitaminA,
            rdiMale: 900,
            rdiFemale: 700,
            upperLimit: 3000,
            excessRatio: 0.61,
            deficientRatio: 1.30,
            avoidOnExcess: [
                "Говяжья и куриная печень, паштеты",
                "Морковь, батат, тыква в больших объёмах",
                "Шпинат, щавель и концентрированный рыбий жир / БАДы с ретинолом"
            ],
            preferOnExcess: [
                "Куриная грудка, индейка, белая рыба (треска, минтай)",
                "Гречка, белый/бурый рис, овсянка",
                "Огурцы, цветная капуста, кабачки, яблоки, творог 2–5%"
            ],
            preferOnDeficient: [
                "Морковь, тыква, батат, шпинат",
                "Яичный желток, сливочное масло, печень трески (умеренно)"
            ],
            noteNormal: "Поддерживайте стандартную дневную норму ретинола и бета-каротина.",
            noteExcess: "Потолок снижен: исключаем печень и ярко-оранжевые овощи с высоким каротином, делаем упор на птицу, крупы и светлые овощи.",
            noteDeficient: "Добавьте источники бета-каротина (морковь, тыква, шпинат) с каплей масла для усвоения."
        ),
        VitaminSpec(
            key: .vitaminD,
            rdiMale: 15,
            rdiFemale: 15,
            upperLimit: 100,
            excessRatio: 0.60,
            deficientRatio: 1.50,
            avoidOnExcess: [
                "Добавки с D3 и рыбий жир",
                "Жирная морская рыба и печень трески каждый день",
                "Обогащённые молочные продукты"
            ],
            preferOnExcess: [
                "Нежирное мясо (курица, индейка), белая рыба",
                "Крупы, овощи, фрукты, бобовые"
            ],
            preferOnDeficient: [
                "Лосось, скумбрия, сельдь",
                "Яичный желток, обогащённое молоко и йогурт"
            ],
            noteNormal: "Стандартная профилактическая норма 15 мкг (600 МЕ) в сутки.",
            noteExcess: "Ограничьте добавки D3, печень трески и ежедневную жирную рыбу.",
            noteDeficient: "Включите жирную морскую рыбу 2–3 раза в неделю и яйца."
        ),
        VitaminSpec(
            key: .vitaminC,
            rdiMale: 90,
            rdiFemale: 75,
            upperLimit: 2000,
            excessRatio: 0.70,
            deficientRatio: 1.40,
            avoidOnExcess: [
                "Шиповник, облепиха, болгарский перец в больших порциях",
                "Цитрусовые соки и шипучие таблетки с аскорбинкой"
            ],
            preferOnExcess: [
                "Бананы, груши, огурцы, кабачки",
                "Крупы, птица, молочные продукты"
            ],
            preferOnDeficient: [
                "Болгарский перец, киви, брокколи, чёрная смородина",
                "Апельсины, клубника, свежая зелень"
            ],
            noteNormal: "Антиоксидантная поддержка иммунитета и синтеза коллагена.",
            noteExcess: "Сократите цитрусовые, сладкий перец и витаминные комплексы.",
            noteDeficient: "Добавьте свежий болгарский перец, киви, брокколи или ягоды."
        ),
        VitaminSpec(
            key: .vitaminE,
            rdiMale: 15,
            rdiFemale: 15,
            upperLimit: 1000,
            excessRatio: 0.65,
            deficientRatio: 1.35,
            avoidOnExcess: [
                "Подсолнечное масло, семечки, миндаль, фундук в избытке",
                "Зародыши пшеницы и капсулы с токоферолом"
            ],
            preferOnExcess: [
                "Постное мясо, рыба, творог",
                "Крупы, яблоки, огурцы, томаты"
            ],
            preferOnDeficient: [
                "Миндаль, грецкий орех, авокадо",
                "Оливковое масло первого отжима, шпинат"
            ],
            noteNormal: "Стандартная норма токоферола из орехов и растительных масел.",
            noteExcess: "Уменьшите порции орехов, семечек и рафинированных масел.",
            noteDeficient: "Добавьте горсть орехов, авокадо или 1 ст. л. оливкового масла."
        ),
        VitaminSpec(
            key: .vitaminB12,
            rdiMale: 2.4,
            rdiFemale: 2.4,
            upperLimit: 50,
            excessRatio: 0.70,
            deficientRatio: 1.50,
            avoidOnExcess: [
                "Печень, почки и морепродукты (мидии, устрицы)",
                "Энергетики и комплексы группы B"
            ],
            preferOnExcess: [
                "Растительные гарниры, бобовые, овощи",
                "Куриная грудка умеренными порциями, крупы"
            ],
            preferOnDeficient: [
                "Говядина, лосось, тунец, скумбрия",
                "Яйца, сыр, творог, кисломолочные продукты"
            ],
            noteNormal: "Необходим для нервной системы и кроветворения.",
            noteExcess: "Временно откажитесь от субпродуктов, энергетиков и добавок B12.",
            noteDeficient: "Увеличьте долю рыбы, мяса, яиц и молочных продуктов."
        ),
        VitaminSpec(
            key: .folate,
            rdiMale: 400,
            rdiFemale: 400,
            upperLimit: 1000,
            excessRatio: 0.70,
            deficientRatio: 1.35,
            avoidOnExcess: [
                "Печень, обогащённые сухие завтраки и добавки фолиевой кислоты",
                "Большие порции шпината и нута"
            ],
            preferOnExcess: [
                "Рис, картофель, курица, белая рыба",
                "Огурцы, яблоки, творог"
            ],
            preferOnDeficient: [
                "Шпинат, руккола, брокколи, спаржа",
                "Чечевица, нут, авокадо"
            ],
            noteNormal: "Поддерживает деление клеток и обмен аминокислот.",
            noteExcess: "Уберите синтетические добавки B9 и обогащённые хлопья.",
            noteDeficient: "Ешьте больше тёмно-зелёных салатов, брокколи и чечевицы."
        ),
        VitaminSpec(
            key: .iron,
            rdiMale: 8,
            rdiFemale: 18,
            upperLimit: 45,
            excessRatio: 0.65,
            deficientRatio: 1.30,
            avoidOnExcess: [
                "Красное мясо, говяжья печень, кровяная колбаса",
                "Витамин C в момент приёма мяса (усиливает всасывание)",
                "Добавки железа и гематоген"
            ],
            preferOnExcess: [
                "Куриная грудка, белая рыба, творог, сыр",
                "Чай или кофе после еды слегка снижают усвоение железа"
            ],
            preferOnDeficient: [
                "Говядина, индейка, гречка, чечевица",
                "Сочетайте с витамином C (перец, зелень) для лучшего усвоения"
            ],
            noteNormal: "Баланс гемового и растительного железа для транспорта кислорода.",
            noteExcess: "Ограничьте красное мясо и субпродукты, отдайте предпочтение птице, рыбе и молочным продуктам.",
            noteDeficient: "Добавьте говядину, гречку и чечевицу в сочетании со свежими овощами."
        ),
        VitaminSpec(
            key: .calcium,
            rdiMale: 1000,
            rdiFemale: 1000,
            upperLimit: 2500,
            excessRatio: 0.65,
            deficientRatio: 1.25,
            avoidOnExcess: [
                "Твёрдые сыры, творог и молоко в больших объёмах",
                "Антациды и добавки с кальцием"
            ],
            preferOnExcess: [
                "Мясо, птица, рыба, крупы, овощи и фрукты",
                "Достаточное питьё воды в течение дня"
            ],
            preferOnDeficient: [
                "Творог, натуральный йогурт, кефир, пармезан",
                "Сардины, брокколи, кунжут, миндаль"
            ],
            noteNormal: "Оптимальный уровень для здоровья костей и мышечных сокращений.",
            noteExcess: "Снизьте долю твёрдых сыров и молочки, уберите добавки кальция.",
            noteDeficient: "Добавьте творог, кефир, брокколи или рыбу с мягкими костями."
        ),
        VitaminSpec(
            key: .magnesium,
            rdiMale: 420,
            rdiFemale: 320,
            upperLimit: 750,
            excessRatio: 0.70,
            deficientRatio: 1.30,
            avoidOnExcess: [
                "Добавки магния (цитрат/малат) и минеральная вода с высоким Mg"
            ],
            preferOnExcess: [
                "Обычный сбалансированный рацион без БАДов магния"
            ],
            preferOnDeficient: [
                "Гречка, овсянка, тыквенные семечки, миндаль",
                "Шпинат, авокадо, тёмный шоколад 70%+"
            ],
            noteNormal: "Поддерживает нервную систему, сон и восстановление мышц.",
            noteExcess: "Отмените добавки магния; из обычной пищи избыток возникает редко.",
            noteDeficient: "Включите гречку, овсянку, орехи, тыквенные семечки и зелень."
        ),
        VitaminSpec(
            key: .zinc,
            rdiMale: 11,
            rdiFemale: 8,
            upperLimit: 40,
            excessRatio: 0.70,
            deficientRatio: 1.35,
            avoidOnExcess: [
                "Устрицы, красное мясо и печень ежедневно",
                "Таблетки с цинком"
            ],
            preferOnExcess: [
                "Белая рыба, птица, крупы, овощи"
            ],
            preferOnDeficient: [
                "Говядина, индейка, тыквенные семечки, нут",
                "Яйца, цельнозерновой хлеб, сыр"
            ],
            noteNormal: "Участвует в иммунитете и синтезе белка.",
            noteExcess: "Уберите добавки цинка и ограничьте морепродукты/печень.",
            noteDeficient: "Добавьте тыквенные семечки, индейку, яйца или нут."
        ),
        VitaminSpec(
            key: .potassium,
            rdiMale: 3400,
            rdiFemale: 2600,
            upperLimit: 6000,
            excessRatio: 0.65,
            deficientRatio: 1.20,
            avoidOnExcess: [
                "Сухофрукты (курага, изюм), бананы, печёный картофель с кожурой",
                "Томатная паста, авокадо и заменители соли с калием"
            ],
            preferOnExcess: [
                "Белый рис, макароны, огурцы, яблоки, груши",
                "Курица, индейка, яйца, творог"
            ],
            preferOnDeficient: [
                "Картофель, бананы, авокадо, шпинат",
                "Фасоль, лосось, курага"
            ],
            noteNormal: "Важен для водно-солевого баланса и работы сердца.",
            noteExcess: "Ограничьте бананы, картофель, сухофрукты и томатные соусы; выбирайте рис, яблоки, огурцы и птицу.",
            noteDeficient: "Добавьте бананы, запечённый картофель, авокадо и зелень."
        ),
        VitaminSpec(
            key: .omega3,
            rdiMale: 1.6,
            rdiFemale: 1.1,
            upperLimit: 5.0,
            excessRatio: 0.65,
            deficientRatio: 1.40,
            avoidOnExcess: [
                "Капсулы рыбьего жира, льняное масло в больших дозах"
            ],
            preferOnExcess: [
                "Постное мясо и белая рыба (треска, хек)"
            ],
            preferOnDeficient: [
                "Лосось, скумбрия, сельдь, форель",
                "Грецкие орехи, семена чиа и льна"
            ],
            noteNormal: "Поддерживает сосуды, мозг и снижает воспаление.",
            noteExcess: "Приостановите приём рыбьего жира и масляных капсул.",
            noteDeficient: "Добавьте жирную рыбу 2–3 раза в неделю или семена чиа/грецкий орех."
        )
    ]

    public static func calculateBMI(weightKg: Double, heightCm: Double) -> BMIResult {
        let heightM = max(0.5, heightCm / 100.0)
        let bmi = (weightKg / (heightM * heightM)).rounded(toPlaces: 1)
        let category: String
        if bmi < 18.5 {
            category = "Дефицит массы"
        } else if bmi < 25.0 {
            category = "Норма"
        } else if bmi < 30.0 {
            category = "Избыточная масса"
        } else if bmi < 35.0 {
            category = "Ожирение I степени"
        } else if bmi < 40.0 {
            category = "Ожирение II степени"
        } else {
            category = "Ожирение III степени"
        }
        return BMIResult(
            value: bmi,
            category: category,
            healthyWeightMinKg: (18.5 * heightM * heightM).rounded(toPlaces: 1),
            healthyWeightMaxKg: (24.9 * heightM * heightM).rounded(toPlaces: 1)
        )
    }

    public static func buildVitaminTargets(
        sex: Sex,
        preferences: [VitaminPreference]
    ) -> [VitaminTarget] {
        let prefMap = Dictionary(uniqueKeysWithValues: preferences.map { ($0.vitaminKey, $0) })
        return vitaminSpecs.map { spec in
            let baseRDI = sex == .male ? spec.rdiMale : spec.rdiFemale
            let pref = prefMap[spec.key.rawValue]
            let status = pref?.status ?? .normal

            let targetAmount: Double
            let upperLimit: Double
            let note: String
            let avoid: [String]
            let prefer: [String]

            switch status {
            case .excess:
                if let custom = pref?.customLimit, custom > 0 {
                    targetAmount = custom.rounded(toPlaces: 1)
                } else {
                    targetAmount = (baseRDI * spec.excessRatio).rounded(toPlaces: 1)
                }
                upperLimit = targetAmount
                note = spec.noteExcess
                avoid = spec.avoidOnExcess
                prefer = spec.preferOnExcess
            case .deficient:
                targetAmount = min(spec.upperLimit * 0.8, baseRDI * spec.deficientRatio).rounded(toPlaces: 1)
                upperLimit = spec.upperLimit
                note = spec.noteDeficient
                avoid = []
                prefer = spec.preferOnDeficient
            case .normal:
                targetAmount = baseRDI.rounded(toPlaces: 1)
                upperLimit = spec.upperLimit
                note = spec.noteNormal
                avoid = []
                prefer = Array(spec.preferOnDeficient.prefix(1))
            }

            return VitaminTarget(
                vitaminKey: spec.key.rawValue,
                titleRu: spec.key.titleRu,
                unit: spec.key.unit,
                symbol: spec.key.symbol,
                status: status,
                baseRDI: baseRDI,
                targetAmount: targetAmount,
                upperLimit: upperLimit,
                dietaryNote: note,
                foodsToAvoid: avoid,
                foodsToPrefer: prefer
            )
        }
    }

    public static func calculateGoalForecast(
        weightKg: Double,
        tdee: Double,
        targetCalories: Double,
        goal: NutritionGoal,
        bodyComposition: BodyComposition? = nil,
        targetWeightKg: Double? = nil,
        referenceDate: Date = Date()
    ) -> GoalForecast {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let calendar = Calendar(identifier: .gregorian)

        let dailyDelta = (targetCalories - tdee).rounded()
        let rawWeeklyKg = ((dailyDelta * 7.0) / 7700.0).rounded(toPlaces: 2)

        let weeklyMuscle: Double
        let weeklyFat: Double
        let weeklyWeight: Double

        if goal == .recomp && dailyDelta >= -450 && dailyDelta <= 50 {
            weeklyMuscle = 0.12
            weeklyFat = min(-0.15, rawWeeklyKg - 0.08).rounded(toPlaces: 2)
            weeklyWeight = (weeklyFat + weeklyMuscle).rounded(toPlaces: 2)
        } else if dailyDelta > 0 {
            weeklyMuscle = min(0.25, rawWeeklyKg * 0.55).rounded(toPlaces: 2)
            weeklyFat = max(0.0, rawWeeklyKg - weeklyMuscle).rounded(toPlaces: 2)
            weeklyWeight = rawWeeklyKg
        } else {
            weeklyMuscle = 0.0
            weeklyFat = rawWeeklyKg
            weeklyWeight = rawWeeklyKg
        }

        // Case A: Body fat % target
        if let comp = bodyComposition, let targetBF = comp.targetBodyFatPercent {
            let currentBF = comp.bodyFatPercent
            if abs(currentBF - targetBF) <= 0.3 {
                return GoalForecast(
                    status: "achieved",
                    headline: "Цель \(String(format: "%.1f", targetBF))% жира уже достигнута!",
                    estimatedWeeks: 0,
                    estimatedDate: formatter.string(from: referenceDate),
                    weeklyWeightChangeKg: weeklyWeight,
                    weeklyFatChangeKg: weeklyFat,
                    weeklyMuscleChangeKg: weeklyMuscle,
                    dailyCalorieDelta: dailyDelta,
                    advice: "Поддерживайте текущую норму калорий и силовые тренировки для удержания формы."
                )
            }

            var fat = comp.fatMassKg
            var lean = comp.leanBodyMassKg
            let wantLowerBF = targetBF < currentBF
            var reachedWeeks: Double?
            for week in 1...156 {
                let prevBF = (fat / (fat + lean)) * 100.0
                fat = max(1.0, fat + weeklyFat)
                lean = max(20.0, lean + weeklyMuscle)
                let nextBF = (fat / (fat + lean)) * 100.0
                if (wantLowerBF && nextBF <= targetBF) || (!wantLowerBF && nextBF >= targetBF) {
                    let denom = abs(prevBF - nextBF)
                    let frac = denom > 1e-6 ? abs(prevBF - targetBF) / denom : 1.0
                    reachedWeeks = (Double(week - 1) + min(1.0, max(0.0, frac))).rounded(toPlaces: 1)
                    break
                }
            }

            guard let weeks = reachedWeeks else {
                let hint = wantLowerBF
                    ? "Чтобы снижать % жира, уменьшите норму на 200–350 ккал или выберите цель «Снижение» / «Рекомпозиция»."
                    : "Чтобы набрать массу и повысить % жира, добавьте +250–350 ккал к дневной норме."
                return GoalForecast(
                    status: "adjust_calories",
                    headline: "При текущих калориях цель по % жира не достигается",
                    weeklyWeightChangeKg: weeklyWeight,
                    weeklyFatChangeKg: weeklyFat,
                    weeklyMuscleChangeKg: weeklyMuscle,
                    dailyCalorieDelta: dailyDelta,
                    advice: hint
                )
            }

            let estDate = calendar.date(byAdding: .day, value: Int((weeks * 7).rounded()), to: referenceDate) ?? referenceDate
            let advice = goal == .recomp
                ? "При рекомпозиции с силовыми тренировками жир уходит, а мышцы растут (~+0.5 кг/мес) — срок короче, чем на обычной сушке."
                : "Держите высокий белок и темп без резких срывов, чтобы сохранить максимум мышц."
            return GoalForecast(
                status: "on_track",
                headline: "До \(String(format: "%.1f", targetBF))% жира: ~\(Int(weeks.rounded())) нед.",
                estimatedWeeks: weeks,
                estimatedDate: formatter.string(from: estDate),
                weeklyWeightChangeKg: weeklyWeight,
                weeklyFatChangeKg: weeklyFat,
                weeklyMuscleChangeKg: weeklyMuscle,
                dailyCalorieDelta: dailyDelta,
                advice: advice
            )
        }

        // Case B: Target weight
        if let tw = targetWeightKg {
            let deltaKg = (tw - weightKg).rounded(toPlaces: 1)
            if abs(deltaKg) <= 0.3 {
                return GoalForecast(
                    status: "achieved",
                    headline: "Целевой вес \(String(format: "%.1f", tw)) кг достигнут!",
                    estimatedWeeks: 0,
                    estimatedDate: formatter.string(from: referenceDate),
                    weeklyWeightChangeKg: weeklyWeight,
                    weeklyFatChangeKg: weeklyFat,
                    weeklyMuscleChangeKg: weeklyMuscle,
                    dailyCalorieDelta: dailyDelta,
                    advice: "Переходите в режим поддержания или рекомпозиции, чтобы зафиксировать результат."
                )
            }

            if (deltaKg < 0 && weeklyWeight >= -0.04) || (deltaKg > 0 && weeklyWeight <= 0.04) {
                let hint = deltaKg < 0
                    ? "Для снижения веса нужен дефицит хотя бы −200…−400 ккал от TDEE."
                    : "Для набора веса нужен профицит +200…+400 ккал к TDEE."
                return GoalForecast(
                    status: "adjust_calories",
                    headline: "Калорийность не ведёт к целевому весу",
                    weeklyWeightChangeKg: weeklyWeight,
                    weeklyFatChangeKg: weeklyFat,
                    weeklyMuscleChangeKg: weeklyMuscle,
                    dailyCalorieDelta: dailyDelta,
                    advice: hint
                )
            }

            let weeks = min(156.0, abs(deltaKg) / abs(weeklyWeight)).rounded(toPlaces: 1)
            let estDate = calendar.date(byAdding: .day, value: Int((weeks * 7).rounded()), to: referenceDate) ?? referenceDate
            let advice = deltaKg > 0
                ? "При наборе с профицитом ~10–12% и силовыми тренировками ~50–55% прироста приходится на мышцы."
                : "Комфортный темп снижения веса — около 0.3–0.6 кг в неделю без потери мышц."
            return GoalForecast(
                status: "on_track",
                headline: "До \(String(format: "%.1f", tw)) кг: ~\(Int(weeks.rounded())) нед.",
                estimatedWeeks: weeks,
                estimatedDate: formatter.string(from: estDate),
                weeklyWeightChangeKg: weeklyWeight,
                weeklyFatChangeKg: weeklyFat,
                weeklyMuscleChangeKg: weeklyMuscle,
                dailyCalorieDelta: dailyDelta,
                advice: advice
            )
        }

        // Case C: No explicit target yet
        let headline: String
        let advice: String
        if goal == .recomp {
            headline = String(format: "Рекомпозиция: %.2f кг жира и +%.2f кг мышц/нед", weeklyFat, weeklyMuscle)
            advice = "Укажите желаемый % жира в Профиле, чтобы увидеть точную дату достижения цели."
        } else if abs(weeklyWeight) < 0.05 {
            headline = "Режим поддержания текущей формы"
            advice = "Укажите желаемый % жира или целевой вес в Профиле для расчёта срока."
        } else {
            let monthly = (weeklyWeight * 4.3).rounded(toPlaces: 1)
            let sign = monthly > 0 ? "+" : ""
            headline = "Прогноз темпа: \(sign)\(String(format: "%.1f", monthly)) кг за месяц"
            advice = "Укажите желаемый % жира или целевой вес в Профиле, чтобы увидеть дату достижения цели."
        }

        return GoalForecast(
            status: "no_target",
            headline: headline,
            weeklyWeightChangeKg: weeklyWeight,
            weeklyFatChangeKg: weeklyFat,
            weeklyMuscleChangeKg: weeklyMuscle,
            dailyCalorieDelta: dailyDelta,
            advice: advice
        )
    }

    public static func calculateDailyPlan(profile: UserProfile, referenceDate: Date = Date()) -> DailyNutritionPlan {
        let bmi = calculateBMI(weightKg: profile.weightKg, heightCm: profile.heightCm)

        let bmr: Double
        let bmrFormula: String
        let bodyComposition: BodyComposition?
        if let bf = profile.bodyFatPercent, (3.0...65.0).contains(bf) {
            let fatMass = (profile.weightKg * (bf / 100.0)).rounded(toPlaces: 1)
            let leanMass = max(20.0, (profile.weightKg - fatMass).rounded(toPlaces: 1))
            bmr = max(900.0, (370.0 + 21.6 * leanMass).rounded())
            bmrFormula = "katch_mcardle"

            var targetWeight: Double?
            var fatDelta: Double?
            var validTargetBF: Double?
            if let tbf = profile.targetBodyFatPercent, (3.0...65.0).contains(tbf) {
                let roundedTBF = tbf.rounded(toPlaces: 1)
                validTargetBF = roundedTBF
                let tw = (leanMass / (1.0 - roundedTBF / 100.0)).rounded(toPlaces: 1)
                targetWeight = tw
                fatDelta = (tw - profile.weightKg).rounded(toPlaces: 1)
            }

            bodyComposition = BodyComposition(
                bodyFatPercent: bf.rounded(toPlaces: 1),
                targetBodyFatPercent: validTargetBF,
                fatMassKg: fatMass,
                leanBodyMassKg: leanMass,
                targetWeightKg: targetWeight,
                fatDeltaKg: fatDelta
            )
        } else {
            let bmrBase = (10.0 * profile.weightKg) + (6.25 * profile.heightCm) - (5.0 * Double(profile.age))
            bmr = max(900.0, (bmrBase + (profile.sex == .male ? 5.0 : -161.0)).rounded())
            bmrFormula = "mifflin_st_jeor"
            bodyComposition = nil
        }

        let tdee = (bmr * profile.activityLevel.multiplier).rounded()

        let autoTargetCalories: Double
        switch profile.goal {
        case .cut:
            autoTargetCalories = max((bmr * 1.05).rounded(), (tdee * 0.82).rounded())
        case .recomp:
            autoTargetCalories = max((bmr * 1.05).rounded(), (tdee * 0.92).rounded())
        case .maintain:
            autoTargetCalories = tdee
        case .bulk:
            autoTargetCalories = (tdee * 1.12).rounded()
        }

        let clampedAdj = max(-1500, min(1500, profile.calorieAdjustment))
        let targetCalories = max(1000.0, (autoTargetCalories + Double(clampedAdj)).rounded())

        let effectiveWeight: Double
        let proteinG: Double
        if let comp = bodyComposition {
            let lbm = comp.leanBodyMassKg
            let lbmFactor: Double = switch profile.goal {
            case .cut: 2.3
            case .recomp: 2.5
            case .maintain: 2.0
            case .bulk: 2.1
            }
            let maxProtPct = profile.goal == .recomp ? 0.40 : 0.38
            proteinG = min((lbm * lbmFactor).rounded(), ((targetCalories * maxProtPct) / 4.0).rounded())
            effectiveWeight = lbm / 0.82
        } else {
            let heightM = max(0.5, profile.heightCm / 100.0)
            let maxRefWeight = 25.0 * heightM * heightM
            var ew = profile.weightKg
            if bmi.value > 30.0 {
                ew = maxRefWeight + 0.35 * (profile.weightKg - maxRefWeight)
            }
            effectiveWeight = ew
            let proteinFactor: Double = switch profile.goal {
            case .cut: 2.0
            case .recomp: 2.2
            case .maintain: 1.6
            case .bulk: 1.8
            }
            let maxProtPct = profile.goal == .recomp ? 0.38 : 0.35
            proteinG = min((effectiveWeight * proteinFactor).rounded(), ((targetCalories * maxProtPct) / 4.0).rounded())
        }

        let fatFactor = profile.goal == .recomp ? 0.85 : 0.9
        let minFat = ((targetCalories * 0.20) / 9.0).rounded()
        let maxFat = ((targetCalories * (profile.goal == .recomp ? 0.32 : 0.35)) / 9.0).rounded()
        let fatG = max(minFat, min((effectiveWeight * fatFactor).rounded(), maxFat))

        let remainingKcal = max(200.0, targetCalories - (proteinG * 4.0) - (fatG * 9.0))
        let carbsG = max(50.0, (remainingKcal / 4.0).rounded())
        let fiberG = max(25.0, ((targetCalories / 1000.0) * 14.0).rounded(toPlaces: 1))

        let forecast = calculateGoalForecast(
            weightKg: profile.weightKg,
            tdee: tdee,
            targetCalories: targetCalories,
            goal: profile.goal,
            bodyComposition: bodyComposition,
            targetWeightKg: profile.targetWeightKg,
            referenceDate: referenceDate
        )

        let vitaminTargets = buildVitaminTargets(sex: profile.sex, preferences: profile.vitaminPreferences)
        return DailyNutritionPlan(
            bmi: bmi,
            bmr: bmr,
            tdee: tdee,
            autoTargetCalories: autoTargetCalories,
            calorieAdjustment: clampedAdj,
            bmrFormula: bmrFormula,
            bodyComposition: bodyComposition,
            goalForecast: forecast,
            targetMacros: MacroNutrients(
                calories: targetCalories,
                protein: proteinG,
                fat: fatG,
                carbs: carbsG,
                fiber: fiberG
            ),
            vitaminTargets: vitaminTargets
        )
    }

    public static func evaluateVitaminWarnings(
        itemMicronutrients: [String: Double],
        currentDaily: [String: Double],
        plan: DailyNutritionPlan
    ) -> [MealWarning] {
        var warnings: [MealWarning] = []
        for target in plan.vitaminTargets {
            let added = itemMicronutrients[target.vitaminKey] ?? 0
            let before = currentDaily[target.vitaminKey] ?? 0
            let after = before + added

            if target.status == .excess {
                let cap = max(target.targetAmount, 0.001)
                if after > cap && (added > 0 || before > cap) {
                    let alt = target.foodsToPrefer.first ?? "лёгкие продукты"
                    warnings.append(
                        MealWarning(
                            level: "alert",
                            vitaminKey: target.vitaminKey,
                            message: "Превышение по «\(target.titleRu)» (режим снижения): \(after.rounded(toPlaces: 1)) / \(cap.rounded(toPlaces: 1)) \(target.unit). Лучше заменить часть порции на: \(alt)."
                        )
                    )
                } else if added >= cap * 0.30 {
                    let pct = Int((added / cap * 100).rounded())
                    warnings.append(
                        MealWarning(
                            level: "warning",
                            vitaminKey: target.vitaminKey,
                            message: "Высокое содержание «\(target.titleRu)» (+\(added.rounded(toPlaces: 1)) \(target.unit), \(pct)% от вашего сниженного лимита \(cap.rounded(toPlaces: 1)) \(target.unit))."
                        )
                    )
                }
            } else if after > target.upperLimit && added > 0 {
                warnings.append(
                    MealWarning(
                        level: "alert",
                        vitaminKey: target.vitaminKey,
                        message: "Внимание: \(target.titleRu) выше безопасного верхнего порога (\(after.rounded(toPlaces: 1)) > \(target.upperLimit.rounded(toPlaces: 1)) \(target.unit))."
                    )
                )
            }
        }
        return warnings
    }

    public static func buildVitaminProgress(
        dailyMicros: [String: Double],
        plan: DailyNutritionPlan
    ) -> [VitaminProgress] {
        plan.vitaminTargets.map { target in
            let consumed = (dailyMicros[target.vitaminKey] ?? 0).rounded(toPlaces: 1)
            let denom = max(target.targetAmount, 0.001)
            let ratio = (consumed / denom).rounded(toPlaces: 3)
            let limit = target.status == .excess ? target.targetAmount : target.upperLimit
            return VitaminProgress(
                vitaminKey: target.vitaminKey,
                titleRu: target.titleRu,
                unit: target.unit,
                status: target.status,
                consumed: consumed,
                targetAmount: target.targetAmount,
                upperLimit: target.upperLimit,
                ratio: ratio,
                isOverLimit: consumed > limit
            )
        }
    }
}
