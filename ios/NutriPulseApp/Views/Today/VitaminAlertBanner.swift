import SwiftUI
import NutriCore

struct VitaminAlertBanner: View {
    let warnings: [MealWarning]
    let trackedProgress: [VitaminProgress]

    var body: some View {
        if !warnings.isEmpty || !trackedProgress.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: warnings.isEmpty ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(warnings.isEmpty ? .green : .orange)
                    Text("Контроль витаминов")
                        .font(.headline)
                    Spacer()
                }

                ForEach(warnings) { warning in
                    Text(warning.message)
                        .font(.subheadline)
                        .foregroundStyle(warning.level == "alert" ? .red : .orange)
                        .fixedSize(horizontal: false, vertical: true)
                }

                ForEach(trackedProgress) { vit in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("\(vit.titleRu) · \(vit.status.shortTagRu)")
                                .font(.caption.weight(.semibold))
                            Spacer()
                            Text("\(String(format: "%.0f", vit.consumed)) / \(String(format: "%.0f", vit.targetAmount)) \(vit.unit)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(vit.isOverLimit ? .red : .secondary)
                        }
                        ProgressView(value: min(1.0, max(0.0, vit.ratio)))
                            .tint(vit.isOverLimit ? .red : (vit.status == .excess ? .orange : .blue))
                    }
                }
            }
            .nutriCard()
        }
    }
}
