import Foundation

public enum MissionGoal: String, Codable, CaseIterable, Identifiable {
    case pftPeak = "PFT 285+ / 300 Peak"
    case cftPeak = "CFT 300 Combat Readiness"
    case heavyHike15 = "15-Mile Heavy Pack Hike (65 lb)"
    case marathon = "Marathon (26.2 mi)"
    case ultra50K = "50K Ultramarathon (31.1 mi)"
    case triathlonLong = "Long-Course Triathlon (140.6 / 70.3)"
    case tacticalSelection = "Special Operations Selection Prep"
    case bcpRecomp = "BCP Lean Cut & Tape Margin"
    case custom = "Custom / Manual Goal"

    public var id: String { rawValue }

    public var durationWeeks: Int {
        switch self {
        case .pftPeak, .cftPeak, .bcpRecomp: return 8
        case .heavyHike15: return 10
        case .marathon, .tacticalSelection: return 16
        case .ultra50K: return 18
        case .triathlonLong: return 20
        case .custom: return 12
        }
    }

    public var nutritionFocus: String {
        switch self {
        case .pftPeak, .cftPeak:
            return "High-protein power & 3-mile aerobic fueling (1.0g/lb protein, moderate-high carbs on run days)."
        case .heavyHike15:
            return "Sustained glycogen loading & sodium/electrolyte replacement (60g carbs/hr during rucks >90m)."
        case .marathon:
            return "High-carbohydrate periodization (6–8 g/kg on long run days) with lean recovery protein."
        case .ultra50K:
            return "Ultra-trail glycogen & gut training: 70–90g carbs/hr + 800–1000mg sodium/hr on back-to-back long runs."
        case .triathlonLong:
            return "Ultra-endurance energy surplus on brick days, gut-trained 75–90g/hr intra-workout carbs."
        case .tacticalSelection:
            return "High-volume hybrid fueling: calorie surplus on ruck/swim days, joint & collagen recovery support."
        case .bcpRecomp:
            return "Controlled 350–450 kcal deficit with 1.1g/lb protein to preserve pull-up strength & lean mass."
        case .custom:
            return "Fueling dynamically matched to your custom goal focus, training time cap, and live wearable strain."
        }
    }
}

public enum CustomGoalFocus: String, Codable, CaseIterable, Identifiable {
    case endurance = "Endurance / Distance"
    case strength = "Strength & Power"
    case hybrid = "Hybrid / Tactical"
    case speedRecomp = "Speed & Body Comp"
    public var id: String { rawValue }
}

public enum EquipmentAccess: String, Codable, CaseIterable, Identifiable {
    case fullGym = "Full Gym + Track"
    case barracksMinimal = "Barracks / Pull-Up Bar + Pack"
    case fieldAustere = "Field / Austere (Bodyweight + Ruck)"
    public var id: String { rawValue }
}

public enum JointGuardrail: String, Codable, CaseIterable, Identifiable {
    case none = "None"
    case lowerLimbProtect = "Lower-Limb / Shin-Splint Guard"
    case shoulderFriendly = "Shoulder-Friendly"
    public var id: String { rawValue }
}

/// User-defined scheduling, recovery, and equipment constraints used to individualize every weekly plan.
public struct TrainingConstraints: Codable {
    public var customGoalTitle: String
    public var customFocus: CustomGoalFocus
    public var customWeeks: Int
    /// Maximum minutes available per regular training session (e.g., 45, 60, 75, 90).
    public var maxSessionMinutes: Int
    /// When true, Saturday long endurance/ruck sessions may exceed the weekday time cap; when false, strictly caps all sessions.
    public var allowWeekendLongSession: Bool
    /// Full rest days per week (0...3).
    public var restDaysPerWeek: Int
    /// Inserts one dedicated full mobility / yoga / tissue-recovery day per week.
    public var includeFullMobilityDay: Bool
    public var equipmentAccess: EquipmentAccess
    public var jointGuardrail: JointGuardrail
    /// Individualized USMC PFT target goal score (150...300).
    public var targetPFTScore: Int
    /// Individualized USMC CFT target goal score (150...300).
    public var targetCFTScore: Int
    /// Individualized target score for selected non-USMC service test (Army AFT 300-500, Navy/USAF/USSF/USCG 45-100).
    public var targetServiceScore: Int

    public init(
        customGoalTitle: String = "Sub-20:00 3-Mile + 20 Pull-Ups",
        customFocus: CustomGoalFocus = .hybrid,
        customWeeks: Int = 12,
        maxSessionMinutes: Int = 60,
        allowWeekendLongSession: Bool = true,
        restDaysPerWeek: Int = 1,
        includeFullMobilityDay: Bool = true,
        equipmentAccess: EquipmentAccess = .fullGym,
        jointGuardrail: JointGuardrail = .none,
        targetPFTScore: Int = 285,
        targetCFTScore: Int = 285,
        targetServiceScore: Int = 90
    ) {
        self.customGoalTitle = customGoalTitle
        self.customFocus = customFocus
        self.customWeeks = customWeeks
        self.maxSessionMinutes = maxSessionMinutes
        self.allowWeekendLongSession = allowWeekendLongSession
        self.restDaysPerWeek = restDaysPerWeek
        self.includeFullMobilityDay = includeFullMobilityDay
        self.equipmentAccess = equipmentAccess
        self.jointGuardrail = jointGuardrail
        self.targetPFTScore = targetPFTScore
        self.targetCFTScore = targetCFTScore
        self.targetServiceScore = targetServiceScore
    }
}

public struct PFTInput: Codable {
    public var pullUps: Int
    public var plankSeconds: Int
    public var threeMileRunSeconds: Int
    public var age: Int
    public var sex: BiologicalSex

    public init(pullUps: Int = 20, plankSeconds: Int = 225, threeMileRunSeconds: Int = 1170, age: Int = 25, sex: BiologicalSex = .male) {
        self.pullUps = pullUps
        self.plankSeconds = plankSeconds
        self.threeMileRunSeconds = threeMileRunSeconds
        self.age = age
        self.sex = sex
    }
}

public struct PFTScoreBreakdown: Codable {
    public let pullUpPoints: Int
    public let plankPoints: Int
    public let runPoints: Int
    public let totalScore: Int
    public let classification: String
    public let bcpExemptEligible: Bool
}

public struct CFTInput: Codable {
    public var mtcSeconds: Int          // 880-yard Movement to Contact
    public var ammoCanLifts: Int        // 30 lb lifts in 2 minutes
    public var mufSeconds: Int          // Maneuver Under Fire
    public var age: Int
    public var sex: BiologicalSex

    public init(mtcSeconds: Int = 168, ammoCanLifts: Int = 108, mufSeconds: Int = 138, age: Int = 25, sex: BiologicalSex = .male) {
        self.mtcSeconds = mtcSeconds
        self.ammoCanLifts = ammoCanLifts
        self.mufSeconds = mufSeconds
        self.age = age
        self.sex = sex
    }
}

public struct CFTScoreBreakdown: Codable {
    public let mtcPoints: Int
    public let ammoCanPoints: Int
    public let mufPoints: Int
    public let totalScore: Int
    public let classification: String
}

/// Event performance inputs for Army AFT, Navy PRT, Air Force PFRA, Space Force HPA, and Coast Guard PFT.
public struct MultiServiceTestInput: Codable {
    // Army AFT (5 events)
    public var aftDeadliftLbs: Int
    public var aftPushUps: Int
    public var aftSdcSeconds: Int
    public var aftPlankSeconds: Int
    public var aftTwoMileSeconds: Int
    // Navy PRT (3 events)
    public var navyPushUps2Min: Int
    public var navyPlankSeconds: Int
    public var navyRun15MiSeconds: Int
    // Air Force PFRA & Space Force HPA (shared DAF events)
    public var dafPushUps1Min: Int
    public var dafPlankSeconds: Int
    public var dafTwoMileSeconds: Int
    // Coast Guard PFT (3 events)
    public var uscgPushUps1Min: Int
    public var uscgPlankSeconds: Int
    public var uscgRun15MiSeconds: Int

    public init(
        aftDeadliftLbs: Int = 280,
        aftPushUps: Int = 44,
        aftSdcSeconds: Int = 112,
        aftPlankSeconds: Int = 185,
        aftTwoMileSeconds: Int = 920,
        navyPushUps2Min: Int = 60,
        navyPlankSeconds: Int = 165,
        navyRun15MiSeconds: Int = 640,
        dafPushUps1Min: Int = 45,
        dafPlankSeconds: Int = 175,
        dafTwoMileSeconds: Int = 920,
        uscgPushUps1Min: Int = 40,
        uscgPlankSeconds: Int = 165,
        uscgRun15MiSeconds: Int = 640
    ) {
        self.aftDeadliftLbs = aftDeadliftLbs
        self.aftPushUps = aftPushUps
        self.aftSdcSeconds = aftSdcSeconds
        self.aftPlankSeconds = aftPlankSeconds
        self.aftTwoMileSeconds = aftTwoMileSeconds
        self.navyPushUps2Min = navyPushUps2Min
        self.navyPlankSeconds = navyPlankSeconds
        self.navyRun15MiSeconds = navyRun15MiSeconds
        self.dafPushUps1Min = dafPushUps1Min
        self.dafPlankSeconds = dafPlankSeconds
        self.dafTwoMileSeconds = dafTwoMileSeconds
        self.uscgPushUps1Min = uscgPushUps1Min
        self.uscgPlankSeconds = uscgPlankSeconds
        self.uscgRun15MiSeconds = uscgRun15MiSeconds
    }
}

public struct ServiceEventScore: Identifiable, Codable {
    public var id: String { name }
    public let name: String
    public let points: Double
    public let maxPoints: Double
    public let passedMinimum: Bool
    public let standardLabel: String
}

public struct ServiceFitnessScoreBreakdown: Codable {
    public let branch: ServiceBranch
    public let testName: String
    public let orderReference: String
    public let bracketLabel: String
    public let totalScore: Int
    public let maxScore: Int
    public let classification: String
    public let passedAllMinimums: Bool
    public let events: [ServiceEventScore]
}

public struct PlannedSession: Identifiable, Codable {
    public let id: UUID
    public let dayLabel: String
    public let title: String
    public let modality: String
    public let durationMinutes: Int
    public let targetZone: String
    public let prescription: String
    public let nutritionNote: String
    public let packWeightLbs: Int?

    public init(
        id: UUID = UUID(),
        dayLabel: String,
        title: String,
        modality: String,
        durationMinutes: Int,
        targetZone: String,
        prescription: String,
        nutritionNote: String,
        packWeightLbs: Int? = nil
    ) {
        self.id = id
        self.dayLabel = dayLabel
        self.title = title
        self.modality = modality
        self.durationMinutes = durationMinutes
        self.targetZone = targetZone
        self.prescription = prescription
        self.nutritionNote = nutritionNote
        self.packWeightLbs = packWeightLbs
    }
}

public struct TailoredTrainingPlan: Identifiable, Codable {
    public let id: UUID
    public let goal: MissionGoal
    public let phaseTitle: String
    public let weekNumber: Int
    public let totalWeeks: Int
    public let readinessAdjustedNote: String
    public let weeklySessions: [PlannedSession]
}

public enum TrainingPhase: String, Codable, CaseIterable {
    case base = "BASE"
    case build = "BUILD"
    case peak = "PEAK"
    case taper = "TAPER"
}

public struct PeriodizedWeekSummary: Identifiable, Codable {
    public var id: Int { weekNumber }
    public let weekNumber: Int
    public let phase: TrainingPhase
    public let isDeloadWeek: Bool
    public let volumeMultiplier: Double
    public let focusTitle: String
    public let keyWorkout: String
    public let startDate: Date
}

public struct PeriodizedTrainingBlock: Codable {
    public let goal: MissionGoal
    public let targetDate: Date
    public let daysUntilEvent: Int
    public let totalWeeks: Int
    public let activeWeek: Int
    public let weeks: [PeriodizedWeekSummary]

    public var currentPhase: TrainingPhase {
        weeks[min(max(0, activeWeek - 1), max(0, weeks.count - 1))].phase
    }
}
