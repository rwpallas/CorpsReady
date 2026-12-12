import Foundation
import SwiftData

public enum ServiceBranch: String, Codable, CaseIterable, Identifiable {
    case usmc = "U.S. Marine Corps"
    case army = "U.S. Army"
    case navy = "U.S. Navy"
    case airForce = "U.S. Air Force"
    case spaceForce = "U.S. Space Force"
    case coastGuard = "U.S. Coast Guard"

    public var id: String { rawValue }

    public var shortName: String {
        switch self {
        case .usmc: return "USMC"
        case .army: return "Army"
        case .navy: return "Navy"
        case .airForce: return "USAF"
        case .spaceForce: return "USSF"
        case .coastGuard: return "USCG"
        }
    }

    public var memberTitle: String {
        switch self {
        case .usmc: return "Marine"
        case .army: return "Soldier"
        case .navy: return "Sailor"
        case .airForce: return "Airman"
        case .spaceForce: return "Guardian"
        case .coastGuard: return "Coast Guardsman"
        }
    }

    public var primaryTestName: String {
        switch self {
        case .usmc: return "USMC PFT & CFT"
        case .army: return "Army Fitness Test (AFT)"
        case .navy: return "Navy PRT"
        case .airForce: return "Air Force PFRA"
        case .spaceForce: return "Space Force HPA"
        case .coastGuard: return "Coast Guard PFT"
        }
    }

    public var orderReference: String {
        switch self {
        case .usmc: return "MCO 6100.13A w/ Admin CH-5"
        case .army: return "Army Directive 2025-06 (Jun 2025)"
        case .navy: return "Navy PRT Guide-5A (Dec 2025)"
        case .airForce: return "AFMAN 36-2905 (Mar 2026)"
        case .spaceForce: return "SPFMAN 36-2905 (Jan 2026)"
        case .coastGuard: return "COMDTINST 6100.1 (Jul 2026)"
        }
    }

    public var bodyCompPolicyName: String {
        switch self {
        case .usmc: return "USMC BCP (MCO 6110.3A)"
        case .army: return "Army Body Composition (AR 600-9)"
        case .navy: return "Navy BCA (WHtR < 0.55)"
        case .airForce: return "Air Force PFRA WHtR (20 pts)"
        case .spaceForce: return "Space Force WHtR (< 0.55)"
        case .coastGuard: return "Coast Guard Body Comp (COMDTINST 1020.8I)"
        }
    }

    public var maxCompositeScore: Int {
        switch self {
        case .usmc: return 300
        case .army: return 500
        case .navy, .airForce, .spaceForce, .coastGuard: return 100
        }
    }

    public var minPassingScore: Int {
        switch self {
        case .usmc: return 150
        case .army: return 300
        case .navy, .coastGuard: return 45
        case .airForce, .spaceForce: return 75
        }
    }

    public var defaultGoalScore: Int {
        switch self {
        case .usmc: return 285
        case .army: return 450
        case .navy, .airForce, .spaceForce, .coastGuard: return 90
        }
    }
}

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
    case withinStandards = "Within Body Comp Standards"
    case exemptHighPerformance = "Exempt (285+ PFT & CFT)"
    case tapeRequired = "Tape / Body Fat Check Required"
}

@Model
public final class MarineProfile {
    /// OPSEC-safe local alias only (never requires EDIPI, DoD ID, unit, or full legal name).
    public var callsign: String
    public var serviceBranchRaw: String
    public var age: Int
    public var biologicalSexRaw: String
    /// Height in inches.
    public var heightInches: Double
    /// Weight in pounds.
    public var weightLbs: Double
    /// Waist circumference in inches (for WHtR & tape screening across USAF/USSF/USN/USCG).
    public var waistInches: Double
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
        callsign: String = "Sentinel-01",
        serviceBranch: ServiceBranch = .usmc,
        age: Int = 25,
        biologicalSex: BiologicalSex = .male,
        heightInches: Double = 70,
        weightLbs: Double = 182,
        waistInches: Double = 33.5,
        bodyFatPercent: Double? = 14.5,
        tempo: OperationalTempo = .garrison,
        latestPFTScore: Int = 278,
        latestCFTScore: Int = 286,
        stripGPSMetadata: Bool = true,
        offlineOnlyMode: Bool = false,
        requireFaceIDLock: Bool = true
    ) {
        self.callsign = callsign
        self.serviceBranchRaw = serviceBranch.rawValue
        self.age = age
        self.biologicalSexRaw = biologicalSex.rawValue
        self.heightInches = heightInches
        self.weightLbs = weightLbs
        self.waistInches = waistInches
        self.bodyFatPercent = bodyFatPercent
        self.tempoRaw = tempo.rawValue
        self.latestPFTScore = latestPFTScore
        self.latestCFTScore = latestCFTScore
        self.stripGPSMetadata = stripGPSMetadata
        self.offlineOnlyMode = offlineOnlyMode
        self.requireFaceIDLock = requireFaceIDLock
        self.updatedAt = Date()
    }

    public var serviceBranch: ServiceBranch {
        get { ServiceBranch(rawValue: serviceBranchRaw) ?? .usmc }
        set { serviceBranchRaw = newValue.rawValue }
    }

    public var biologicalSex: BiologicalSex {
        get { BiologicalSex(rawValue: biologicalSexRaw) ?? .male }
        set { biologicalSexRaw = newValue.rawValue }
    }

    public var tempo: OperationalTempo {
        get { OperationalTempo(rawValue: tempoRaw) ?? .garrison }
        set { tempoRaw = newValue.rawValue }
    }

    /// Waist-to-Height Ratio truncated to 2 decimals per AFMAN 36-2905 / SPFMAN 36-2905.
    public var waistToHeightRatio: Double {
        guard heightInches > 0 else { return 0 }
        return floor((waistInches / heightInches) * 100.0) / 100.0
    }

    /// Reference height-weight maximum (lbs) for height (rounded to nearest inch, 58–80 in).
    public var bcpMaxWeightLbs: Double {
        let h = Int(heightInches.rounded())
        if serviceBranch == .coastGuard {
            // USCG COMDTINST 1020.8I screening max weight follows BMI 27.5
            return (27.5 * Double(h * h) / 703.0).rounded()
        }
        return USMCBCPStandards.maxWeightLbs(heightInches: h, sex: biologicalSex)
    }

    /// Maximum allowable body fat % by service, age bracket, and biological sex.
    public var bcpMaxBodyFatPercent: Double {
        switch serviceBranch {
        case .usmc:
            let base = USMCBCPStandards.maxBodyFatPercent(age: age, sex: biologicalSex)
            let bonus = (latestPFTScore >= 250 && latestCFTScore >= 250) ? 1.0 : 0.0
            return base + bonus
        case .army:
            switch biologicalSex {
            case .male:
                if age <= 20 { return 20.0 }
                if age <= 27 { return 22.0 }
                if age <= 39 { return 24.0 }
                return 26.0
            case .female:
                if age <= 20 { return 30.0 }
                if age <= 27 { return 32.0 }
                if age <= 39 { return 34.0 }
                return 36.0
            }
        case .coastGuard:
            switch biologicalSex {
            case .male:
                if age < 30 { return 22.0 }
                if age < 40 { return 24.0 }
                return 26.0
            case .female:
                if age < 30 { return 32.0 }
                if age < 40 { return 34.0 }
                return 36.0
            }
        case .navy, .airForce, .spaceForce:
            return biologicalSex == .male ? 26.0 : 36.0
        }
    }

    public var bcpStatus: BCPStatus {
        switch serviceBranch {
        case .usmc:
            if latestPFTScore >= 285 && latestCFTScore >= 285 {
                return .exemptHighPerformance
            }
            if weightLbs <= bcpMaxWeightLbs { return .withinStandards }
            if let bf = bodyFatPercent, bf <= bcpMaxBodyFatPercent { return .withinStandards }
            return .tapeRequired
        case .airForce, .spaceForce, .navy:
            if waistToHeightRatio < 0.55 { return .withinStandards }
            if let bf = bodyFatPercent, bf <= bcpMaxBodyFatPercent { return .withinStandards }
            return .tapeRequired
        case .army, .coastGuard:
            if weightLbs <= bcpMaxWeightLbs { return .withinStandards }
            if let bf = bodyFatPercent, bf <= bcpMaxBodyFatPercent { return .withinStandards }
            return .tapeRequired
        }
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
