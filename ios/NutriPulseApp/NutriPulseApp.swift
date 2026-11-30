import SwiftUI

@main
struct NutriPulseApp: App {
    @State private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            Group {
                if !store.isLoaded {
                    ProgressView("Загрузка NutriPulse...")
                } else if store.profile == nil {
                    OnboardingView()
                        .environment(store)
                } else {
                    MainTabView()
                        .environment(store)
                }
            }
        }
    }
}

struct MainTabView: View {
    @Environment(AppStore.self) private var store
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            TodayDashboardView()
                .tabItem {
                    Label("Сегодня", systemImage: "flame.fill")
                }
                .tag(0)

            DietPlanView()
                .tabItem {
                    Label("Диета", systemImage: "heart.text.square.fill")
                }
                .tag(1)

            MultiplayerView()
                .tabItem {
                    Label("Друзья", systemImage: "person.3.fill")
                }
                .tag(2)

            ProfileSettingsView()
                .tabItem {
                    Label("Профиль", systemImage: "person.crop.circle.fill")
                }
                .tag(3)
        }
    }
}
