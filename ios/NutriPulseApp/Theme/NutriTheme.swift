import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum NutriTheme {
    static let caloriesColor = Color.green
    static let proteinColor = Color.blue
    static let fatColor = Color.orange
    static let carbsColor = Color.purple
    static let fiberColor = Color.teal
    static let warningColor = Color.orange
    static let alertColor = Color.red

    static var groupedBackground: Color {
        #if canImport(UIKit)
        Color(.systemGroupedBackground)
        #else
        Color.gray.opacity(0.1)
        #endif
    }

    static var cardBackground: Color {
        #if canImport(UIKit)
        Color(.secondarySystemGroupedBackground)
        #else
        Color.white
        #endif
    }

    static var tertiaryBackground: Color {
        #if canImport(UIKit)
        Color(.tertiarySystemGroupedBackground)
        #else
        Color.gray.opacity(0.15)
        #endif
    }
}

struct NutriCardModifier: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(NutriTheme.cardBackground)
            )
    }
}

extension View {
    func nutriCard(padding: CGFloat = 16) -> some View {
        modifier(NutriCardModifier(padding: padding))
    }
}

enum Haptics {
    static func impact(_ style: ImpactStyle = .light) {
        #if canImport(UIKit)
        let uiStyle: UIImpactFeedbackGenerator.FeedbackStyle = switch style {
        case .light: .light
        case .medium: .medium
        case .soft: .soft
        }
        UIImpactFeedbackGenerator(style: uiStyle).impactOccurred()
        #endif
    }

    static func notify(_ type: NotifyType) {
        #if canImport(UIKit)
        let uiType: UINotificationFeedbackGenerator.FeedbackType = switch type {
        case .success: .success
        case .warning: .warning
        case .error: .error
        }
        UINotificationFeedbackGenerator().notificationOccurred(uiType)
        #endif
    }

    enum ImpactStyle { case light, medium, soft }
    enum NotifyType { case success, warning, error }
}
