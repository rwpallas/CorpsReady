import Foundation
import SwiftData

public enum BiologicalSex: String, Codable, CaseIterable, Identifiable {
    case male = "Male"
    case female = "Female"
    public var id: String { rawValue }
}

public enum OperationalTempo: String, Codable, CaseIterable, Identifiable {
    case garrison = "Garrison"
    case fieldOps = "Field / FTX"
    case highOptempo = "High OPTEMPO / Deployment"

    public var id: String { rawValue }

    /// Activity multiplier used alongside wearable active calories for TDEE estimation.
    public var baseActivityFactor: Double {
        switch self {
        case .garrison: return 1.55
        case .fieldOps: return 1.75
        case .highOptempo: return 1.90
        }
    }
}

public enum BCPStatus: String, Codable {
    case withinStandards = "Within BCP Standards"
    case exemptHighPerformance = "Exempt (285+ PFT & CFT)"
    case tapeRequired = "Tape / Body Fat Check Required"
}

@Model
public final class MarineProfile {
    /// OPSEC-safe local alias only (never requires EDIPI, unit, or full legal name).
    public var callsign: String
    public var age: Int
    public var biologicalSexRaw: String
    /// Height in inches (USMC BCP standard unit).
    public var heightInches: Double
    /// Weight in pounds.
    public var weightLbs: Double
    /// Optional estimated or taped body fat percentage.
    public var bodyFatPercent: Double?
    public var tempoRaw: String
    public var latestPFTScore: Int
    public var latestCFTScore: Int
    /// OPSEC defaults: strip GPS coordinates and keep data on-device unless user enables OAuth sync.
    public var stripGPSMetadata: Bool
    public var offlineOnlyMode: Bool
    public var requireFaceIDLock: Bool
    public var updatedAt: Date

    public init(
        callsign: String = "Devil Dog",
        age: Int = 25,
        biologicalSex: BiologicalSex = .male,
        heightInches: Double = 70,
        weightLbs: Double = 182,
        bodyFatPercent: Double? = 14.5,
        tempo: OperationalTempo = .garrison,
        latestPFTScore: Int = 278,
        latestCFTScore: Int = 286,
        stripGPSMetadata: Bool = true,
        offlineOnlyMode: Bool = false,
        requireFaceIDLock: Bool = true
    ) {
        self.callsign = callsign
        self.age = age
        self.biologicalSexRaw = biologicalSex.rawValue
        self.heightInches = heightInches
        self.weightLbs = weightLbs
        self.bodyFatPercent = bodyFatPercent
        self.tempoRaw = tempo.rawValue
        self.latestPFTScore = latestPFTScore
        self.latestCFTScore = latestCFTScore
        self.stripGPSMetadata = stripGPSMetadata
        self.offlineOnlyMode = offlineOnlyMode
        self.requireFaceIDLock = requireFaceIDLock
        self.updatedAt = Date()
    }

    public var biologicalSex: BiologicalSex {
        get { BiologicalSex(rawValue: biologicalSexRaw) ?? .male }
        set { biologicalSexRaw = newValue.rawValue }
    }

    public var tempo: OperationalTempo {
        get { OperationalTempo(rawValue: tempoRaw) ?? .garrison }
        set { tempoRaw = newValue.rawValue }
    }

    /// Reference USMC MCO 6110.3A max weight lookup (lbs) for height (rounded to nearest inch, 58–80 in).
    public var bcpMaxWeightLbs: Double {
        let h = Int(heightInches.rounded())
        return USMCBCPStandards.maxWeightLbs(heightInches: h, sex: biologicalSex)
    }

    /// Maximum allowable body fat % by age bracket and biological sex per MCO 6110.3A w/CH-3.
    public var bcpMaxBodyFatPercent: Double {
        let base = USMCBCPStandards.maxBodyFatPercent(age: age, sex: biologicalSex)
        // Marines scoring 250+ on both PFT and CFT receive an additional +1% body fat allowance.
        let bonus = (latestPFTScore >= 250 && latestCFTScore >= 250) ? 1.0 : 0.0
        return base + bonus
    }

    public var bcpStatus: BCPStatus {
        if latestPFTScore >= 285 && latestCFTScore >= 285 {
            return .exemptHighPerformance
        }
        if weightLbs <= bcpMaxWeightLbs {
            return .withinStandards
        }
        if let bf = bodyFatPercent, bf <= bcpMaxBodyFatPercent {
            return .withinStandards
        }
        return .tapeRequired
    }

    public var weightMarginLbs: Double {
        bcpMaxWeightLbs - weightLbs
    }

    public var bmi: Double {
        guard heightInches > 0 else { return 0 }
        return (weightLbs / (heightInches * heightInches)) * 703.0
    }

    /// Mifflin-St Jeor Basal Metabolic Rate (kcal/day).
    public var bmrCalories: Double {
        let weightKg = weightLbs * 0.45359237
        let heightCm = heightInches * 2.54
        let sexOffset = biologicalSex == .male ? 5.0 : -161.0
        return (10.0 * weightKg) + (6.25 * heightCm) - (5.0 * Double(age)) + sexOffset
    }

    /// Baseline Total Daily Energy Expenditure before wearable strain override.
    public var baselineTDEE: Double {
        bmrCalories * tempo.baseActivityFactor
    }
}

public enum USMCBCPStandards {
    /// Male height-weight maximums (height in inches -> max weight in lbs, MCO 6110.3A).
    private static let maleMaxWeightTable: [Int: Double] = [
        58: 132, 59: 136, 60: 141, 61: 145, 62: 150, 63: 155,
        64: 160, 65: 165, 66: 170, 67: 175, 68: 181, 69: 186,
        70: 192, 71: 197, 72: 203, 73: 208, 74: 214, 75: 220,
        76: 226, 77: 232, 78: 238, 79: 244, 80: 250
    ]

    /// Female height-weight maximums (height in inches -> max weight in lbs, MCO 6110.3A).
    private static let femaleMaxWeightTable: [Int: Double] = [
        58: 120, 59: 124, 60: 128, 61: 132, 62: 137, 63: 141,
        64: 146, 65: 150, 66: 155, 67: 160, 68: 165, 69: 170,
        70: 175, 71: 180, 72: 185, 73: 190, 74: 195, 75: 201,
        76: 206, 77: 212, 78: 217, 79: 223, 80: 228
    ]

    public static func maxWeightLbs(heightInches: Int, sex: BiologicalSex) -> Double {
        let clamped = min(max(heightInches, 58), 80)
        switch sex {
        case .male: return maleMaxWeightTable[clamped] ?? 192
        case .female: return femaleMaxWeightTable[clamped] ?? 165
        }
    }

    public static func maxBodyFatPercent(age: Int, sex: BiologicalSex) -> Double {
        switch sex {
        case .male:
            switch age {
            case ...20: return 18.0
            case 21...25: return 18.0
            case 26...30: return 19.0
            case 31...35: return 19.0
            case 36...40: return 20.0
            case 41...45: return 20.0
            default: return 21.0
            }
        case .female:
            switch age {
            case ...20: return 26.0
            case 21...25: return 26.0
            case 26...30: return 27.0
            case 31...35: return 27.0
            case 36...40: return 28.0
            case 41...45: return 28.0
            default: return 29.0
            }
        }
    }
}
