import Foundation

nonisolated struct EcosystemAppItem: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let taglineKey: String
    let iconSymbol: String
    let accentHex: String
    let appStoreURL: URL
}

nonisolated enum EcosystemAppsCatalog {
    static let yogaAppStoreID = "6795662863"
    static let developerProfileURL = makeAppStoreURL("https://apps.apple.com/developer/id6774895109")

    static let apps: [EcosystemAppItem] = [
        EcosystemAppItem(
            id: "6774895106",
            name: "AI Workout Coach & Gym Tracker",
            taglineKey: "ecosystem.workout.tagline",
            iconSymbol: "dumbbell.fill",
            accentHex: "#C47B5B",
            appStoreURL: makeAppStoreURL("https://apps.apple.com/app/ai-workout-coach-gym-tracker/id6774895106")
        ),
        EcosystemAppItem(
            id: "6778506345",
            name: "FoodTracker: AI Calorie & Diet",
            taglineKey: "ecosystem.food.tagline",
            iconSymbol: "fork.knife",
            accentHex: "#6B8E67",
            appStoreURL: makeAppStoreURL("https://apps.apple.com/app/foodtracker-ai-calorie-diet/id6778506345")
        ),
        EcosystemAppItem(
            id: "6785639478",
            name: "FitRPG: Fitness Workout RPG",
            taglineKey: "ecosystem.fitrpg.tagline",
            iconSymbol: "shield.lefthalf.filled",
            accentHex: "#7A6BB5",
            appStoreURL: makeAppStoreURL("https://apps.apple.com/app/fitrpg-fitness-workout-rpg/id6785639478")
        )
    ]

    private static func makeAppStoreURL(_ string: String) -> URL {
        guard let url = URL(string: string) else {
            preconditionFailure("Invalid App Store URL: \(string)")
        }
        return url
    }
}
