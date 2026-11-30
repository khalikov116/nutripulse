import Foundation
import Testing
@testable import NutriCore

struct LocalCacheStoreTests {
    @Test func atomicRoundTripSaveAndLoad() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("NutriCoreCacheTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = LocalCacheStore(directory: tempDir)
        let empty = await store.load()
        #expect(empty.profile == nil)

        let profile = UserProfile(
            displayName: "Тест",
            sex: .female,
            age: 25,
            heightCm: 168,
            weightKg: 58,
            activityLevel: .active,
            goal: .maintain,
            vitaminPreferences: [VitaminPreference(vitaminKey: "vitamin_a", status: .excess)]
        )
        let pattern = FoodPattern(
            name: "Курица",
            aliases: ["курица"],
            pricingMode: .byPrice,
            defaultGrams: 400,
            defaultPriceRub: 350,
            pricePerKgRub: 875,
            caloriesPer100g: 113,
            proteinPer100g: 23.6,
            fatPer100g: 1.9,
            carbsPer100g: 0.4
        )
        let snapshot = AppSnapshot(
            deviceToken: "tok-123",
            serverURL: "http://192.168.1.10:8000",
            profile: profile,
            mealsByDate: [:],
            patterns: [pattern],
            groups: []
        )

        try await store.save(snapshot)
        let reloaded = await store.load()
        #expect(reloaded.deviceToken == "tok-123")
        #expect(reloaded.serverURL == "http://192.168.1.10:8000")
        #expect(reloaded.profile?.displayName == "Тест")
        #expect(reloaded.patterns.count == 1)
        #expect(reloaded.patterns.first?.defaultPriceRub == 350)
    }
}
