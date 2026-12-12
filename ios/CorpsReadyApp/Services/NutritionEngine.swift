import Foundation

/// Computes individualized daily calories, macronutrients, hydration, and electrolytes
/// tailored to a Marine's anthropometrics, BCP margin, active mission goal, and live wearable strain.
public enum NutritionEngine {
    public static func calculateTargets(
        profile: MarineProfile,
        goal: MissionGoal,
        biometrics: BiometricSnapshot,
        constraints: TrainingConstraints? = nil
    ) -> MacroTargets {
        // Combine BMR + wearable active calories with thermal effect of food (~10%)
        let wearableTDEE = (profile.bmrCalories * 1.22) + biometrics.activeCalories
        let blendedTDEE = (profile.baselineTDEE * 0.35) + (wearableTDEE * 0.65)

        var calorieAdjustment = 0.0
        var proteinPerLb = 1.0
        var fatShare = 0.25
        var sodiumBase = 2400

        switch goal {
        case .pftPeak, .cftPeak:
            calorieAdjustment = 100
            proteinPerLb = 1.0
            fatShare = 0.25
        case .heavyHike15:
            calorieAdjustment = 350
            proteinPerLb = 1.0
            fatShare = 0.24
            sodiumBase = 3400
        case .marathon:
            calorieAdjustment = 400
            proteinPerLb = 0.9
            fatShare = 0.22
            sodiumBase = 3200
        case .ultra50K:
            calorieAdjustment = 550
            proteinPerLb = 0.92
            fatShare = 0.22
            sodiumBase = 4200
        case .triathlonLong:
            calorieAdjustment = 650
            proteinPerLb = 0.95
            fatShare = 0.22
            sodiumBase = 4000
        case .tacticalSelection:
            calorieAdjustment = 450
            proteinPerLb = 1.05
            fatShare = 0.24
            sodiumBase = 3600
        case .bcpRecomp:
            calorieAdjustment = -400
            proteinPerLb = 1.1
            fatShare = 0.26
        case .custom:
            switch constraints?.customFocus ?? .hybrid {
            case .endurance:
                calorieAdjustment = 400; proteinPerLb = 0.92; fatShare = 0.22; sodiumBase = 3400
            case .strength:
                calorieAdjustment = 220; proteinPerLb = 1.1; fatShare = 0.26; sodiumBase = 2600
            case .speedRecomp:
                calorieAdjustment = -250; proteinPerLb = 1.1; fatShare = 0.25; sodiumBase = 2500
            case .hybrid:
                calorieAdjustment = 180; proteinPerLb = 1.0; fatShare = 0.24; sodiumBase = 3000
            }
        }

        // Guardrail: If Marine requires tape check and isn't explicitly on long-course triathlon/selection, trim surplus
        if profile.bcpStatus == .tapeRequired && goal != .bcpRecomp {
            calorieAdjustment = min(calorieAdjustment, -200)
            proteinPerLb = max(proteinPerLb, 1.05)
        }

        // Strain-reactive fueling bump for extreme field/endurance output
        if biometrics.dailyStrain >= 16.0 {
            calorieAdjustment += 250
            sodiumBase += 600
        }

        let targetCalories = max(1650, Int((blendedTDEE + calorieAdjustment).rounded()))
        let proteinGrams = Int((profile.weightLbs * proteinPerLb).rounded())
        let fatGrams = Int(((Double(targetCalories) * fatShare) / 9.0).rounded())
        let remainingCarbCals = max(400, targetCalories - (proteinGrams * 4) - (fatGrams * 9))
        let carbsGrams = remainingCarbCals / 4

        // Hydration: 0.6 oz per lb bodyweight + strain bonus
        let hydrationOz = Int((profile.weightLbs * 0.6 + (biometrics.dailyStrain * 2.2)).rounded())

        let rationale = "Calibrated for \(Int(profile.weightLbs)) lb, \(goal.rawValue), and \(String(format: "%.1f", biometrics.dailyStrain)) wearable strain (\(Int(biometrics.activeCalories)) active kcal)."

        return MacroTargets(
            calories: targetCalories,
            proteinGrams: proteinGrams,
            carbsGrams: carbsGrams,
            fatGrams: fatGrams,
            hydrationOunces: hydrationOz,
            sodiumMg: sodiumBase,
            rationale: rationale
        )
    }
}
