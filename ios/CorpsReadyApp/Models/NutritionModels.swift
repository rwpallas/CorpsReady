import Foundation

public struct MacroTargets: Codable {
    public let calories: Int
    public let proteinGrams: Int
    public let carbsGrams: Int
    public let fatGrams: Int
    public let hydrationOunces: Int
    public let sodiumMg: Int
    public let rationale: String
}

public enum MealCategory: String, Codable, CaseIterable, Identifiable {
    case breakfast = "Breakfast"
    case lunch = "Lunch / Chow"
    case dinner = "Dinner"
    case fieldFuel = "Field / Intra-Training"

    public var id: String { rawValue }
}

public struct MealEntry: Identifiable, Codable {
    public let id: UUID
    public let name: String
    public let category: MealCategory
    public let calories: Int
    public let proteinGrams: Int
    public let carbsGrams: Int
    public let fatGrams: Int
    public let loggedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        category: MealCategory,
        calories: Int,
        proteinGrams: Int,
        carbsGrams: Int,
        fatGrams: Int,
        loggedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.calories = calories
        self.proteinGrams = proteinGrams
        self.carbsGrams = carbsGrams
        self.fatGrams = fatGrams
        self.loggedAt = loggedAt
    }

    public static let militaryPresets: [MealEntry] = [
        MealEntry(name: "DFAC Grilled Chicken, Rice & Broccoli", category: .lunch, calories: 640, proteinGrams: 54, carbsGrams: 72, fatGrams: 12),
        MealEntry(name: "Chow Hall 4-Egg Omelet + Oatmeal", category: .breakfast, calories: 690, proteinGrams: 42, carbsGrams: 64, fatGrams: 28),
        MealEntry(name: "MRE Menu #1 (Chili w/ Beans, Full Ration)", category: .fieldFuel, calories: 1250, proteinGrams: 44, carbsGrams: 165, fatGrams: 45),
        MealEntry(name: "Ruck Fuel: Carb Gel + Electrolyte Drink", category: .fieldFuel, calories: 220, proteinGrams: 0, carbsGrams: 54, fatGrams: 0),
        MealEntry(name: "Post-PT Whey Isolate + Banana + PB", category: .breakfast, calories: 410, proteinGrams: 36, carbsGrams: 42, fatGrams: 11),
        MealEntry(name: "Lean Steak, Sweet Potato & Greens", category: .dinner, calories: 720, proteinGrams: 58, carbsGrams: 68, fatGrams: 22)
    ]
}
