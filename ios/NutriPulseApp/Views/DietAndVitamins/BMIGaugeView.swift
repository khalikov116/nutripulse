import SwiftUI
import NutriCore

struct BMIGaugeView: View {
    let bmi: BMIResult

    private var indicatorFraction: Double {
        let clamped = min(40.0, max(15.0, bmi.value))
        return (clamped - 15.0) / 25.0
    }

    private var badgeColor: Color {
        if bmi.value < 18.5 { return .blue }
        if bmi.value < 25.0 { return .green }
        if bmi.value < 30.0 { return .orange }
        return .red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Индекс массы тела (ИМТ)")
                        .font(.headline)
                    Text("Норма веса для вашего роста: \(String(format: "%.1f", bmi.healthyWeightMinKg))–\(String(format: "%.1f", bmi.healthyWeightMaxKg)) кг")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(String(format: "%.1f", bmi.value))
                        .font(.title.bold().monospacedDigit())
                    Text(bmi.category)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(badgeColor.opacity(0.16))
                        .foregroundStyle(badgeColor)
                        .clipShape(Capsule())
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    LinearGradient(
                        colors: [.blue, .green, .green, .orange, .red],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(height: 10)
                    .clipShape(Capsule())

                    Circle()
                        .fill(.white)
                        .frame(width: 18, height: 18)
                        .shadow(radius: 2)
                        .overlay(Circle().stroke(badgeColor, lineWidth: 3))
                        .offset(x: max(0, min(geo.size.width - 18, geo.size.width * indicatorFraction - 9)))
                }
            }
            .frame(height: 18)
        }
        .nutriCard()
    }
}
