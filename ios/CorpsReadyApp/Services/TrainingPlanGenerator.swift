import Foundation

/// Official MCO 6100.13A (w/ Admin CH-5) event standards for a Marine's age bracket and sex.
/// Every max represents the 100-point ceiling; every min represents the passing floor (40 pts; 60 pts for female pull-ups).
public struct USMCAgeBracketStandards: Codable {
    public let bracketLabel: String
    // PFT
    public let pullUpsMax: Int
    public let pullUpsMin: Int
    public let pullUpsMinPoints: Int
    public let plankMaxSeconds: Int   // 3:45 (225s) universal
    public let plankMinSeconds: Int   // 1:10 (70s) universal
    public let runMaxSeconds: Int     // 100 pts (fastest cap)
    public let runMinSeconds: Int     // 40 pts (passing floor)
    // CFT
    public let mtcMaxSeconds: Int     // 100 pts (fastest cap)
    public let mtcMinSeconds: Int     // 40 pts (passing floor)
    public let ammoMaxReps: Int       // 100 pts
    public let ammoMinReps: Int       // 40 pts
    public let mufMaxSeconds: Int     // 100 pts (fastest cap)
    public let mufMinSeconds: Int     // 40 pts (passing floor)
}

/// USMC PFT/CFT scoring calculator (exact MCO 6100.13A w/ Admin CH-5 age-bracket limits)
/// and readiness-adjusted tailored training plan generator.
public enum TrainingPlanGenerator {
    public static func standards(age: Int, sex: BiologicalSex) -> USMCAgeBracketStandards {
        switch sex {
        case .male:
            switch age {
            case ...20:
                return USMCAgeBracketStandards(bracketLabel: "17–20", pullUpsMax: 20, pullUpsMin: 4, pullUpsMinPoints: 40, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1080, runMinSeconds: 1660, mtcMaxSeconds: 160, mtcMinSeconds: 225, ammoMaxReps: 106, ammoMinReps: 62, mufMaxSeconds: 127, mufMinSeconds: 197)
            case 21...25:
                return USMCAgeBracketStandards(bracketLabel: "21–25", pullUpsMax: 23, pullUpsMin: 5, pullUpsMinPoints: 40, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1080, runMinSeconds: 1660, mtcMaxSeconds: 158, mtcMinSeconds: 225, ammoMaxReps: 115, ammoMinReps: 67, mufMaxSeconds: 124, mufMinSeconds: 198)
            case 26...30:
                return USMCAgeBracketStandards(bracketLabel: "26–30", pullUpsMax: 23, pullUpsMin: 5, pullUpsMinPoints: 40, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1080, runMinSeconds: 1680, mtcMaxSeconds: 159, mtcMinSeconds: 228, ammoMaxReps: 116, ammoMinReps: 67, mufMaxSeconds: 125, mufMinSeconds: 202)
            case 31...35:
                return USMCAgeBracketStandards(bracketLabel: "31–35", pullUpsMax: 23, pullUpsMin: 5, pullUpsMinPoints: 40, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1080, runMinSeconds: 1700, mtcMaxSeconds: 162, mtcMinSeconds: 231, ammoMaxReps: 120, ammoMinReps: 67, mufMaxSeconds: 130, mufMinSeconds: 210)
            case 36...40:
                return USMCAgeBracketStandards(bracketLabel: "36–40", pullUpsMax: 21, pullUpsMin: 5, pullUpsMinPoints: 40, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1080, runMinSeconds: 1720, mtcMaxSeconds: 165, mtcMinSeconds: 238, ammoMaxReps: 110, ammoMinReps: 67, mufMaxSeconds: 136, mufMinSeconds: 222)
            case 41...45:
                return USMCAgeBracketStandards(bracketLabel: "41–45", pullUpsMax: 20, pullUpsMin: 5, pullUpsMinPoints: 40, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1110, runMinSeconds: 1760, mtcMaxSeconds: 172, mtcMinSeconds: 251, ammoMaxReps: 106, ammoMinReps: 66, mufMaxSeconds: 143, mufMinSeconds: 239)
            case 46...50:
                return USMCAgeBracketStandards(bracketLabel: "46–50", pullUpsMax: 19, pullUpsMin: 4, pullUpsMinPoints: 40, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1140, runMinSeconds: 1800, mtcMaxSeconds: 181, mtcMinSeconds: 268, ammoMaxReps: 100, ammoMinReps: 65, mufMaxSeconds: 160, mufMinSeconds: 254)
            default:
                return USMCAgeBracketStandards(bracketLabel: "51+", pullUpsMax: 18, pullUpsMin: 3, pullUpsMinPoints: 40, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1170, runMinSeconds: 1980, mtcMaxSeconds: 185, mtcMinSeconds: 307, ammoMaxReps: 95, ammoMinReps: 16, mufMaxSeconds: 172, mufMinSeconds: 369)
            }
        case .female:
            switch age {
            case ...20:
                return USMCAgeBracketStandards(bracketLabel: "17–20", pullUpsMax: 7, pullUpsMin: 1, pullUpsMinPoints: 60, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1260, runMinSeconds: 1850, mtcMaxSeconds: 199, mtcMinSeconds: 276, ammoMaxReps: 66, ammoMinReps: 30, mufMaxSeconds: 175, mufMinSeconds: 293)
            case 21...25:
                return USMCAgeBracketStandards(bracketLabel: "21–25", pullUpsMax: 11, pullUpsMin: 3, pullUpsMinPoints: 60, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1260, runMinSeconds: 1850, mtcMaxSeconds: 193, mtcMinSeconds: 281, ammoMaxReps: 74, ammoMinReps: 30, mufMaxSeconds: 165, mufMinSeconds: 274)
            case 26...30:
                return USMCAgeBracketStandards(bracketLabel: "26–30", pullUpsMax: 12, pullUpsMin: 4, pullUpsMinPoints: 60, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1260, runMinSeconds: 1870, mtcMaxSeconds: 190, mtcMinSeconds: 285, ammoMaxReps: 75, ammoMinReps: 30, mufMaxSeconds: 162, mufMinSeconds: 280)
            case 31...35:
                return USMCAgeBracketStandards(bracketLabel: "31–35", pullUpsMax: 11, pullUpsMin: 3, pullUpsMinPoints: 60, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1260, runMinSeconds: 1890, mtcMaxSeconds: 192, mtcMinSeconds: 286, ammoMaxReps: 72, ammoMinReps: 30, mufMaxSeconds: 169, mufMinSeconds: 284)
            case 36...40:
                return USMCAgeBracketStandards(bracketLabel: "36–40", pullUpsMax: 10, pullUpsMin: 3, pullUpsMinPoints: 60, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1260, runMinSeconds: 1910, mtcMaxSeconds: 198, mtcMinSeconds: 295, ammoMaxReps: 70, ammoMinReps: 30, mufMaxSeconds: 173, mufMinSeconds: 296)
            case 41...45:
                return USMCAgeBracketStandards(bracketLabel: "41–45", pullUpsMax: 8, pullUpsMin: 2, pullUpsMinPoints: 60, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1290, runMinSeconds: 1950, mtcMaxSeconds: 205, mtcMinSeconds: 298, ammoMaxReps: 62, ammoMinReps: 28, mufMaxSeconds: 177, mufMinSeconds: 301)
            case 46...50:
                return USMCAgeBracketStandards(bracketLabel: "46–50", pullUpsMax: 6, pullUpsMin: 2, pullUpsMinPoints: 60, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1320, runMinSeconds: 2010, mtcMaxSeconds: 219, mtcMinSeconds: 326, ammoMaxReps: 53, ammoMinReps: 26, mufMaxSeconds: 215, mufMinSeconds: 306)
            default:
                return USMCAgeBracketStandards(bracketLabel: "51+", pullUpsMax: 4, pullUpsMin: 2, pullUpsMinPoints: 60, plankMaxSeconds: 225, plankMinSeconds: 70, runMaxSeconds: 1350, runMinSeconds: 2160, mtcMaxSeconds: 235, mtcMinSeconds: 352, ammoMaxReps: 44, ammoMinReps: 6, mufMaxSeconds: 224, mufMinSeconds: 393)
            }
        }
    }

    public static func scorePFT(_ input: PFTInput) -> PFTScoreBreakdown {
        let std = standards(age: input.age, sex: input.sex)
        let clampedPullUps = min(input.pullUps, std.pullUpsMax)
        let pullUpPts: Int
        if clampedPullUps >= std.pullUpsMax {
            pullUpPts = 100
        } else if clampedPullUps < std.pullUpsMin {
            pullUpPts = 0
        } else {
            let span = Double(max(1, std.pullUpsMax - std.pullUpsMin))
            let ratio = Double(clampedPullUps - std.pullUpsMin) / span
            let minPts = Double(std.pullUpsMinPoints)
            pullUpPts = Int((minPts + ratio * (100.0 - minPts)).rounded())
        }

        // Plank: Universal standard — 3:45 (225s) = 100 pts, 1:10 (70s) = 40 pts
        let clampedPlank = min(input.plankSeconds, std.plankMaxSeconds)
        let plankPts: Int
        if clampedPlank >= std.plankMaxSeconds {
            plankPts = 100
        } else if clampedPlank < std.plankMinSeconds {
            plankPts = 0
        } else {
            let ratio = Double(clampedPlank - std.plankMinSeconds) / Double(std.plankMaxSeconds - std.plankMinSeconds)
            plankPts = Int((40.0 + ratio * 60.0).rounded())
        }

        // 3-Mile Run: Age & sex bracketed per MCO 6100.13A
        let runPts = linearInverseScore(seconds: input.threeMileRunSeconds, fast: std.runMaxSeconds, slow: std.runMinSeconds)

        let total = pullUpPts + plankPts + runPts
        let failedAnyEvent = (pullUpPts == 0 || plankPts == 0 || runPts == 0)
        let classification: String
        if failedAnyEvent || total < 150 {
            classification = "Below Minimum"
        } else if total >= 235 {
            classification = "1st Class"
        } else if total >= 200 {
            classification = "2nd Class"
        } else {
            classification = "3rd Class"
        }

        return PFTScoreBreakdown(
            pullUpPoints: pullUpPts,
            plankPoints: plankPts,
            runPoints: runPts,
            totalScore: total,
            classification: classification,
            bcpExemptEligible: !failedAnyEvent && total >= 285
        )
    }

    public static func scoreCFT(_ input: CFTInput) -> CFTScoreBreakdown {
        let std = standards(age: input.age, sex: input.sex)
        let mtcPts = linearInverseScore(seconds: input.mtcSeconds, fast: std.mtcMaxSeconds, slow: std.mtcMinSeconds)

        let clampedAmmo = min(input.ammoCanLifts, std.ammoMaxReps)
        let ammoPts: Int
        if clampedAmmo >= std.ammoMaxReps {
            ammoPts = 100
        } else if clampedAmmo < std.ammoMinReps {
            ammoPts = 0
        } else {
            let ratio = Double(clampedAmmo - std.ammoMinReps) / Double(max(1, std.ammoMaxReps - std.ammoMinReps))
            ammoPts = Int((40.0 + ratio * 60.0).rounded())
        }

        let mufPts = linearInverseScore(seconds: input.mufSeconds, fast: std.mufMaxSeconds, slow: std.mufMinSeconds)

        let total = mtcPts + ammoPts + mufPts
        let failedAnyEvent = (mtcPts == 0 || ammoPts == 0 || mufPts == 0)
        let classification: String
        if failedAnyEvent || total < 150 {
            classification = "Below Minimum"
        } else if total >= 235 {
            classification = "1st Class"
        } else if total >= 200 {
            classification = "2nd Class"
        } else {
            classification = "3rd Class"
        }

        return CFTScoreBreakdown(mtcPoints: mtcPts, ammoCanPoints: ammoPts, mufPoints: mufPts, totalScore: total, classification: classification)
    }

    // MARK: - Multi-Service Official Age & Sex Bracket Standards (Army AFT, Navy PRT, Air Force PFRA, Space Force HPA, Coast Guard PFT)

    public struct ArmyAFTStandards: Codable {
        public let bracketLabel: String
        public let deadliftMaxLbs: Int
        public let deadliftMinLbs: Int
        public let hrpMaxReps: Int
        public let hrpMinReps: Int
        public let sdcMaxSec: Int
        public let sdcMinSec: Int
        public let plankMaxSec: Int
        public let plankMinSec: Int
        public let run2MiMaxSec: Int
        public let run2MiMinSec: Int
    }

    public struct NavyCoastGuardStandards: Codable {
        public let bracketLabel: String
        public let pushUpsMax: Int
        public let pushUpsMin: Int
        public let plankMaxSec: Int
        public let plankMinSec: Int
        public let run15MiMaxSec: Int
        public let run15MiMinSec: Int
    }

    public struct DAFFitnessStandards: Codable {
        public let bracketLabel: String
        public let pushUpsMax: Int
        public let pushUpsMin: Int
        public let plankMaxSec: Int
        public let plankMinSec: Int
        public let run2MiMaxSec: Int
        public let run2MiMinSec: Int
    }

    /// Official Army Fitness Test (AFT, Army Directive 2025-06, effective June 1, 2025) age/sex limits.
    public static func armyAFTStandards(age: Int, sex: BiologicalSex) -> ArmyAFTStandards {
        switch sex {
        case .male:
            switch age {
            case ...21: return ArmyAFTStandards(bracketLabel: "17–21", deadliftMaxLbs: 340, deadliftMinLbs: 150, hrpMaxReps: 58, hrpMinReps: 15, sdcMaxSec: 89, sdcMinSec: 148, plankMaxSec: 220, plankMinSec: 90, run2MiMaxSec: 802, run2MiMinSec: 1197)
            case 22...26: return ArmyAFTStandards(bracketLabel: "22–26", deadliftMaxLbs: 350, deadliftMinLbs: 150, hrpMaxReps: 61, hrpMinReps: 14, sdcMaxSec: 90, sdcMinSec: 151, plankMaxSec: 215, plankMinSec: 85, run2MiMaxSec: 805, run2MiMinSec: 1185)
            case 27...31: return ArmyAFTStandards(bracketLabel: "27–31", deadliftMaxLbs: 350, deadliftMinLbs: 150, hrpMaxReps: 62, hrpMinReps: 14, sdcMaxSec: 90, sdcMinSec: 152, plankMaxSec: 210, plankMinSec: 80, run2MiMaxSec: 805, run2MiMinSec: 1185)
            case 32...36: return ArmyAFTStandards(bracketLabel: "32–36", deadliftMaxLbs: 350, deadliftMinLbs: 140, hrpMaxReps: 60, hrpMinReps: 13, sdcMaxSec: 93, sdcMinSec: 156, plankMaxSec: 205, plankMinSec: 75, run2MiMaxSec: 822, run2MiMinSec: 1244)
            case 37...41: return ArmyAFTStandards(bracketLabel: "37–41", deadliftMaxLbs: 350, deadliftMinLbs: 140, hrpMaxReps: 59, hrpMinReps: 12, sdcMaxSec: 96, sdcMinSec: 161, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 822, run2MiMinSec: 1244)
            case 42...46: return ArmyAFTStandards(bracketLabel: "42–46", deadliftMaxLbs: 350, deadliftMinLbs: 140, hrpMaxReps: 57, hrpMinReps: 11, sdcMaxSec: 100, sdcMinSec: 165, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 845, run2MiMinSec: 1324)
            case 47...51: return ArmyAFTStandards(bracketLabel: "47–51", deadliftMaxLbs: 340, deadliftMinLbs: 140, hrpMaxReps: 55, hrpMinReps: 11, sdcMaxSec: 105, sdcMinSec: 173, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 870, run2MiMinSec: 1324)
            case 52...56: return ArmyAFTStandards(bracketLabel: "52–56", deadliftMaxLbs: 330, deadliftMinLbs: 140, hrpMaxReps: 51, hrpMinReps: 10, sdcMaxSec: 112, sdcMinSec: 180, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 909, run2MiMinSec: 1370)
            case 57...61: return ArmyAFTStandards(bracketLabel: "57–61", deadliftMaxLbs: 250, deadliftMinLbs: 140, hrpMaxReps: 46, hrpMinReps: 10, sdcMaxSec: 118, sdcMinSec: 192, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 928, run2MiMinSec: 1416)
            default: return ArmyAFTStandards(bracketLabel: "62+", deadliftMaxLbs: 230, deadliftMinLbs: 140, hrpMaxReps: 43, hrpMinReps: 10, sdcMaxSec: 129, sdcMinSec: 196, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 928, run2MiMinSec: 1416)
            }
        case .female:
            switch age {
            case ...21: return ArmyAFTStandards(bracketLabel: "17–21", deadliftMaxLbs: 220, deadliftMinLbs: 120, hrpMaxReps: 53, hrpMinReps: 11, sdcMaxSec: 115, sdcMinSec: 195, plankMaxSec: 220, plankMinSec: 90, run2MiMaxSec: 960, run2MiMinSec: 1375)
            case 22...26: return ArmyAFTStandards(bracketLabel: "22–26", deadliftMaxLbs: 230, deadliftMinLbs: 120, hrpMaxReps: 50, hrpMinReps: 11, sdcMaxSec: 115, sdcMinSec: 195, plankMaxSec: 215, plankMinSec: 85, run2MiMaxSec: 930, run2MiMinSec: 1365)
            case 27...31: return ArmyAFTStandards(bracketLabel: "27–31", deadliftMaxLbs: 240, deadliftMinLbs: 120, hrpMaxReps: 48, hrpMinReps: 11, sdcMaxSec: 115, sdcMinSec: 195, plankMaxSec: 210, plankMinSec: 80, run2MiMaxSec: 930, run2MiMinSec: 1365)
            case 32...36: return ArmyAFTStandards(bracketLabel: "32–36", deadliftMaxLbs: 230, deadliftMinLbs: 120, hrpMaxReps: 47, hrpMinReps: 11, sdcMaxSec: 119, sdcMinSec: 202, plankMaxSec: 205, plankMinSec: 75, run2MiMaxSec: 948, run2MiMinSec: 1370)
            case 37...41: return ArmyAFTStandards(bracketLabel: "37–41", deadliftMaxLbs: 220, deadliftMinLbs: 120, hrpMaxReps: 43, hrpMinReps: 10, sdcMaxSec: 122, sdcMinSec: 207, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 951, run2MiMinSec: 1379)
            case 42...46: return ArmyAFTStandards(bracketLabel: "42–46", deadliftMaxLbs: 210, deadliftMinLbs: 120, hrpMaxReps: 40, hrpMinReps: 10, sdcMaxSec: 129, sdcMinSec: 222, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 960, run2MiMinSec: 1395)
            case 47...51: return ArmyAFTStandards(bracketLabel: "47–51", deadliftMaxLbs: 200, deadliftMinLbs: 120, hrpMaxReps: 38, hrpMinReps: 10, sdcMaxSec: 131, sdcMinSec: 231, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 990, run2MiMinSec: 1410)
            case 52...56: return ArmyAFTStandards(bracketLabel: "52–56", deadliftMaxLbs: 190, deadliftMinLbs: 120, hrpMaxReps: 36, hrpMinReps: 10, sdcMaxSec: 138, sdcMinSec: 243, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 1019, run2MiMinSec: 1440)
            case 57...61: return ArmyAFTStandards(bracketLabel: "57–61", deadliftMaxLbs: 170, deadliftMinLbs: 120, hrpMaxReps: 24, hrpMinReps: 10, sdcMaxSec: 146, sdcMinSec: 288, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 1038, run2MiMinSec: 1488)
            default: return ArmyAFTStandards(bracketLabel: "62+", deadliftMaxLbs: 170, deadliftMinLbs: 120, hrpMaxReps: 24, hrpMinReps: 10, sdcMaxSec: 146, sdcMinSec: 288, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 1038, run2MiMinSec: 1500)
            }
        }
    }

    /// Official Navy PRT (Guide-5A, Dec 2025) age/sex limits (2-min push-ups, forearm plank, 1.5-mile run).
    public static func navyPRTStandards(age: Int, sex: BiologicalSex) -> NavyCoastGuardStandards {
        switch sex {
        case .male:
            switch age {
            case ...19: return NavyCoastGuardStandards(bracketLabel: "17–19", pushUpsMax: 92, pushUpsMin: 42, plankMaxSec: 204, plankMinSec: 71, run15MiMaxSec: 495, run15MiMinSec: 765)
            case 20...24: return NavyCoastGuardStandards(bracketLabel: "20–24", pushUpsMax: 87, pushUpsMin: 37, plankMaxSec: 200, plankMinSec: 70, run15MiMaxSec: 510, run15MiMinSec: 810)
            case 25...29: return NavyCoastGuardStandards(bracketLabel: "25–29", pushUpsMax: 84, pushUpsMin: 34, plankMaxSec: 196, plankMinSec: 69, run15MiMaxSec: 535, run15MiMinSec: 840)
            case 30...34: return NavyCoastGuardStandards(bracketLabel: "30–34", pushUpsMax: 80, pushUpsMin: 31, plankMaxSec: 192, plankMinSec: 67, run15MiMaxSec: 560, run15MiMinSec: 870)
            case 35...39: return NavyCoastGuardStandards(bracketLabel: "35–39", pushUpsMax: 76, pushUpsMin: 27, plankMaxSec: 188, plankMinSec: 66, run15MiMaxSec: 565, run15MiMinSec: 900)
            case 40...44: return NavyCoastGuardStandards(bracketLabel: "40–44", pushUpsMax: 72, pushUpsMin: 24, plankMaxSec: 184, plankMinSec: 65, run15MiMaxSec: 570, run15MiMinSec: 930)
            case 45...49: return NavyCoastGuardStandards(bracketLabel: "45–49", pushUpsMax: 68, pushUpsMin: 21, plankMaxSec: 181, plankMinSec: 63, run15MiMaxSec: 573, run15MiMinSec: 968)
            case 50...54: return NavyCoastGuardStandards(bracketLabel: "50–54", pushUpsMax: 64, pushUpsMin: 19, plankMaxSec: 177, plankMinSec: 62, run15MiMaxSec: 575, run15MiMinSec: 1005)
            case 55...59: return NavyCoastGuardStandards(bracketLabel: "55–59", pushUpsMax: 60, pushUpsMin: 10, plankMaxSec: 174, plankMinSec: 61, run15MiMaxSec: 642, run15MiMinSec: 1029)
            case 60...64: return NavyCoastGuardStandards(bracketLabel: "60–64", pushUpsMax: 57, pushUpsMin: 8, plankMaxSec: 170, plankMinSec: 60, run15MiMaxSec: 681, run15MiMinSec: 1132)
            default: return NavyCoastGuardStandards(bracketLabel: "65+", pushUpsMax: 48, pushUpsMin: 4, plankMaxSec: 167, plankMinSec: 58, run15MiMaxSec: 701, run15MiMinSec: 1235)
            }
        case .female:
            switch age {
            case ...19: return NavyCoastGuardStandards(bracketLabel: "17–19", pushUpsMax: 51, pushUpsMin: 19, plankMaxSec: 194, plankMinSec: 61, run15MiMaxSec: 569, run15MiMinSec: 900)
            case 20...24: return NavyCoastGuardStandards(bracketLabel: "20–24", pushUpsMax: 48, pushUpsMin: 16, plankMaxSec: 190, plankMinSec: 60, run15MiMaxSec: 587, run15MiMinSec: 930)
            case 25...29: return NavyCoastGuardStandards(bracketLabel: "25–29", pushUpsMax: 46, pushUpsMin: 13, plankMaxSec: 186, plankMinSec: 59, run15MiMaxSec: 617, run15MiMinSec: 968)
            case 30...34: return NavyCoastGuardStandards(bracketLabel: "30–34", pushUpsMax: 44, pushUpsMin: 11, plankMaxSec: 182, plankMinSec: 58, run15MiMaxSec: 646, run15MiMinSec: 1005)
            case 35...39: return NavyCoastGuardStandards(bracketLabel: "35–39", pushUpsMax: 43, pushUpsMin: 9, plankMaxSec: 179, plankMinSec: 56, run15MiMaxSec: 651, run15MiMinSec: 1020)
            case 40...44: return NavyCoastGuardStandards(bracketLabel: "40–44", pushUpsMax: 41, pushUpsMin: 7, plankMaxSec: 175, plankMinSec: 55, run15MiMaxSec: 656, run15MiMinSec: 1035)
            case 45...49: return NavyCoastGuardStandards(bracketLabel: "45–49", pushUpsMax: 40, pushUpsMin: 5, plankMaxSec: 172, plankMinSec: 54, run15MiMaxSec: 658, run15MiMinSec: 1043)
            case 50...54: return NavyCoastGuardStandards(bracketLabel: "50–54", pushUpsMax: 38, pushUpsMin: 2, plankMaxSec: 168, plankMinSec: 53, run15MiMaxSec: 660, run15MiMinSec: 1050)
            case 55...59: return NavyCoastGuardStandards(bracketLabel: "55–59", pushUpsMax: 30, pushUpsMin: 2, plankMaxSec: 165, plankMinSec: 52, run15MiMaxSec: 743, run15MiMinSec: 1114)
            case 60...64: return NavyCoastGuardStandards(bracketLabel: "60–64", pushUpsMax: 26, pushUpsMin: 2, plankMaxSec: 162, plankMinSec: 51, run15MiMaxSec: 814, run15MiMinSec: 1183)
            default: return NavyCoastGuardStandards(bracketLabel: "65+", pushUpsMax: 22, pushUpsMin: 1, plankMaxSec: 158, plankMinSec: 50, run15MiMaxSec: 885, run15MiMinSec: 1252)
            }
        }
    }

    /// Official Coast Guard PFT (COMDTINST 6100.1, July 1, 2026) age/sex limits (1-min push-ups, forearm plank, 1.5-mile run).
    public static func coastGuardPFTStandards(age: Int, sex: BiologicalSex) -> NavyCoastGuardStandards {
        let base = navyPRTStandards(age: age, sex: sex)
        let (maxPU, minPU): (Int, Int)
        switch sex {
        case .male:
            switch age {
            case ...19: (maxPU, minPU) = (67, 30)
            case 20...24: (maxPU, minPU) = (67, 30)
            case 25...29: (maxPU, minPU) = (62, 27)
            case 30...34: (maxPU, minPU) = (57, 24)
            case 35...39: (maxPU, minPU) = (51, 21)
            case 40...44: (maxPU, minPU) = (44, 18)
            case 45...49: (maxPU, minPU) = (44, 15)
            case 50...54: (maxPU, minPU) = (36, 12)
            case 55...59: (maxPU, minPU) = (33, 12)
            case 60...64: (maxPU, minPU) = (30, 11)
            default: (maxPU, minPU) = (30, 11)
            }
        case .female:
            switch age {
            case ...19: (maxPU, minPU) = (47, 15)
            case 20...24: (maxPU, minPU) = (47, 15)
            case 25...29: (maxPU, minPU) = (47, 14)
            case 30...34: (maxPU, minPU) = (46, 11)
            case 35...39: (maxPU, minPU) = (42, 10)
            case 40...44: (maxPU, minPU) = (38, 8)
            case 45...49: (maxPU, minPU) = (37, 7)
            case 50...54: (maxPU, minPU) = (35, 6)
            case 55...59: (maxPU, minPU) = (28, 5)
            case 60...64: (maxPU, minPU) = (21, 4)
            default: (maxPU, minPU) = (21, 4)
            }
        }
        return NavyCoastGuardStandards(
            bracketLabel: base.bracketLabel,
            pushUpsMax: maxPU,
            pushUpsMin: minPU,
            plankMaxSec: base.plankMaxSec,
            plankMinSec: base.plankMinSec,
            run15MiMaxSec: base.run15MiMaxSec,
            run15MiMinSec: base.run15MiMinSec
        )
    }

    /// Official DAF (Air Force PFRA AFMAN 36-2905 Mar 2026 & Space Force HPA SPFMAN 36-2905 Jan 2026) age/sex limits.
    public static func dafStandards(age: Int, sex: BiologicalSex) -> DAFFitnessStandards {
        switch sex {
        case .male:
            switch age {
            case ...24: return DAFFitnessStandards(bracketLabel: "Under 25", pushUpsMax: 67, pushUpsMin: 30, plankMaxSec: 220, plankMinSec: 95, run2MiMaxSec: 805, run2MiMinSec: 1185)
            case 25...29: return DAFFitnessStandards(bracketLabel: "25–29", pushUpsMax: 63, pushUpsMin: 28, plankMaxSec: 215, plankMinSec: 90, run2MiMaxSec: 815, run2MiMinSec: 1195)
            case 30...34: return DAFFitnessStandards(bracketLabel: "30–34", pushUpsMax: 60, pushUpsMin: 26, plankMaxSec: 210, plankMinSec: 85, run2MiMaxSec: 822, run2MiMinSec: 1244)
            case 35...39: return DAFFitnessStandards(bracketLabel: "35–39", pushUpsMax: 56, pushUpsMin: 23, plankMaxSec: 205, plankMinSec: 80, run2MiMaxSec: 836, run2MiMinSec: 1276)
            case 40...44: return DAFFitnessStandards(bracketLabel: "40–44", pushUpsMax: 52, pushUpsMin: 21, plankMaxSec: 200, plankMinSec: 75, run2MiMaxSec: 845, run2MiMinSec: 1324)
            case 45...49: return DAFFitnessStandards(bracketLabel: "45–49", pushUpsMax: 49, pushUpsMin: 19, plankMaxSec: 195, plankMinSec: 70, run2MiMaxSec: 870, run2MiMinSec: 1347)
            case 50...54: return DAFFitnessStandards(bracketLabel: "50–54", pushUpsMax: 45, pushUpsMin: 17, plankMaxSec: 190, plankMinSec: 65, run2MiMaxSec: 909, run2MiMinSec: 1370)
            case 55...59: return DAFFitnessStandards(bracketLabel: "55–59", pushUpsMax: 42, pushUpsMin: 14, plankMaxSec: 185, plankMinSec: 60, run2MiMaxSec: 928, run2MiMinSec: 1416)
            default: return DAFFitnessStandards(bracketLabel: "60+", pushUpsMax: 38, pushUpsMin: 12, plankMaxSec: 180, plankMinSec: 55, run2MiMaxSec: 1018, run2MiMinSec: 1440)
            }
        case .female:
            switch age {
            case ...24: return DAFFitnessStandards(bracketLabel: "Under 25", pushUpsMax: 50, pushUpsMin: 15, plankMaxSec: 215, plankMinSec: 90, run2MiMaxSec: 930, run2MiMinSec: 1523)
            case 25...29: return DAFFitnessStandards(bracketLabel: "25–29", pushUpsMax: 47, pushUpsMin: 14, plankMaxSec: 210, plankMinSec: 85, run2MiMaxSec: 955, run2MiMinSec: 1540)
            case 30...34: return DAFFitnessStandards(bracketLabel: "30–34", pushUpsMax: 44, pushUpsMin: 12, plankMaxSec: 205, plankMinSec: 80, run2MiMaxSec: 970, run2MiMinSec: 1575)
            case 35...39: return DAFFitnessStandards(bracketLabel: "35–39", pushUpsMax: 42, pushUpsMin: 11, plankMaxSec: 200, plankMinSec: 75, run2MiMaxSec: 972, run2MiMinSec: 1590)
            case 40...44: return DAFFitnessStandards(bracketLabel: "40–44", pushUpsMax: 39, pushUpsMin: 10, plankMaxSec: 195, plankMinSec: 70, run2MiMaxSec: 1005, run2MiMinSec: 1612)
            case 45...49: return DAFFitnessStandards(bracketLabel: "45–49", pushUpsMax: 36, pushUpsMin: 8, plankMaxSec: 190, plankMinSec: 65, run2MiMaxSec: 1015, run2MiMinSec: 1635)
            case 50...54: return DAFFitnessStandards(bracketLabel: "50–54", pushUpsMax: 34, pushUpsMin: 7, plankMaxSec: 185, plankMinSec: 60, run2MiMaxSec: 1030, run2MiMinSec: 1685)
            case 55...59: return DAFFitnessStandards(bracketLabel: "55–59", pushUpsMax: 31, pushUpsMin: 5, plankMaxSec: 180, plankMinSec: 55, run2MiMaxSec: 1063, run2MiMinSec: 1720)
            default: return DAFFitnessStandards(bracketLabel: "60+", pushUpsMax: 28, pushUpsMin: 3, plankMaxSec: 175, plankMinSec: 50, run2MiMaxSec: 1100, run2MiMinSec: 1780)
            }
        }
    }

    public static func scoreWHtRPoints(ratio: Double) -> Double {
        let trunc = floor(ratio * 100.0) / 100.0
        if trunc <= 0.49 { return 20.0 }
        if trunc <= 0.54 { return max(15.0, 20.0 - ((trunc - 0.49) * 100.0)) }
        if trunc == 0.55 { return 12.5 }
        if trunc == 0.56 { return 10.0 }
        if trunc == 0.57 { return 7.5 }
        if trunc == 0.58 { return 5.0 }
        if trunc == 0.59 { return 2.5 }
        return 0.0
    }

    public static func scoreServiceTest(
        branch: ServiceBranch,
        age: Int,
        sex: BiologicalSex,
        waistToHeightRatio: Double,
        pftInput: PFTInput,
        multiInput: MultiServiceTestInput
    ) -> ServiceFitnessScoreBreakdown {
        switch branch {
        case .usmc:
            var p = pftInput
            p.age = age
            p.sex = sex
            let res = scorePFT(p)
            let std = standards(age: age, sex: sex)
            return ServiceFitnessScoreBreakdown(
                branch: .usmc,
                testName: "USMC PFT",
                orderReference: branch.orderReference,
                bracketLabel: std.bracketLabel,
                totalScore: res.totalScore,
                maxScore: 300,
                classification: res.classification,
                passedAllMinimums: res.pullUpPoints > 0 && res.plankPoints > 0 && res.runPoints > 0,
                events: [
                    ServiceEventScore(name: "Pull-Ups", points: Double(res.pullUpPoints), maxPoints: 100, passedMinimum: res.pullUpPoints > 0, standardLabel: "Min \(std.pullUpsMin) • Max \(std.pullUpsMax)"),
                    ServiceEventScore(name: "Forearm Plank", points: Double(res.plankPoints), maxPoints: 100, passedMinimum: res.plankPoints > 0, standardLabel: "Min 1:10 • Max 3:45"),
                    ServiceEventScore(name: "3-Mile Run", points: Double(res.runPoints), maxPoints: 100, passedMinimum: res.runPoints > 0, standardLabel: "Max \(fmtSec(std.runMaxSeconds)) • Floor \(fmtSec(std.runMinSeconds))")
                ]
            )
        case .army:
            let std = armyAFTStandards(age: age, sex: sex)
            let mdl = linearScoreHigherBetter(value: min(multiInput.aftDeadliftLbs, std.deadliftMaxLbs), minVal: std.deadliftMinLbs, maxVal: std.deadliftMaxLbs, minPts: 60, maxPts: 100)
            let hrp = linearScoreHigherBetter(value: min(multiInput.aftPushUps, std.hrpMaxReps), minVal: std.hrpMinReps, maxVal: std.hrpMaxReps, minPts: 60, maxPts: 100)
            let sdc = linearScoreLowerBetter(value: max(multiInput.aftSdcSeconds, std.sdcMaxSec), fastVal: std.sdcMaxSec, slowVal: std.sdcMinSec, minPts: 60, maxPts: 100)
            let plk = linearScoreHigherBetter(value: min(multiInput.aftPlankSeconds, std.plankMaxSec), minVal: std.plankMinSec, maxVal: std.plankMaxSec, minPts: 60, maxPts: 100)
            let run = linearScoreLowerBetter(value: max(multiInput.aftTwoMileSeconds, std.run2MiMaxSec), fastVal: std.run2MiMaxSec, slowVal: std.run2MiMinSec, minPts: 60, maxPts: 100)
            let events = [
                ServiceEventScore(name: "3RM Deadlift", points: mdl, maxPoints: 100, passedMinimum: mdl >= 60, standardLabel: "Min \(std.deadliftMinLbs) • Max \(std.deadliftMaxLbs) lb"),
                ServiceEventScore(name: "Hand-Release Push-Ups", points: hrp, maxPoints: 100, passedMinimum: hrp >= 60, standardLabel: "Min \(std.hrpMinReps) • Max \(std.hrpMaxReps) reps"),
                ServiceEventScore(name: "Sprint-Drag-Carry", points: sdc, maxPoints: 100, passedMinimum: sdc >= 60, standardLabel: "Max \(fmtSec(std.sdcMaxSec)) • Min \(fmtSec(std.sdcMinSec))"),
                ServiceEventScore(name: "Forearm Plank", points: plk, maxPoints: 100, passedMinimum: plk >= 60, standardLabel: "Min \(fmtSec(std.plankMinSec)) • Max \(fmtSec(std.plankMaxSec))"),
                ServiceEventScore(name: "2-Mile Run", points: run, maxPoints: 100, passedMinimum: run >= 60, standardLabel: "Max \(fmtSec(std.run2MiMaxSec)) • Min \(fmtSec(std.run2MiMinSec))")
            ]
            let total = Int((mdl + hrp + sdc + plk + run).rounded())
            let passed = events.allSatisfy { $0.passedMinimum }
            let cls = !passed ? "Below Standard" : (total >= 450 ? "Gold / High Performer" : (total >= 350 ? "Combat Pass" : "General Pass"))
            return ServiceFitnessScoreBreakdown(branch: .army, testName: "Army Fitness Test (AFT)", orderReference: branch.orderReference, bracketLabel: std.bracketLabel, totalScore: total, maxScore: 500, classification: cls, passedAllMinimums: passed, events: events)
        case .navy:
            let std = navyPRTStandards(age: age, sex: sex)
            let pu = linearScoreHigherBetter(value: min(multiInput.navyPushUps2Min, std.pushUpsMax), minVal: std.pushUpsMin, maxVal: std.pushUpsMax, minPts: 45, maxPts: 100)
            let plk = linearScoreHigherBetter(value: min(multiInput.navyPlankSeconds, std.plankMaxSec), minVal: std.plankMinSec, maxVal: std.plankMaxSec, minPts: 45, maxPts: 100)
            let run = linearScoreLowerBetter(value: max(multiInput.navyRun15MiSeconds, std.run15MiMaxSec), fastVal: std.run15MiMaxSec, slowVal: std.run15MiMinSec, minPts: 45, maxPts: 100)
            let events = [
                ServiceEventScore(name: "Push-Ups (2 min)", points: pu, maxPoints: 100, passedMinimum: pu >= 45, standardLabel: "Min \(std.pushUpsMin) • Max \(std.pushUpsMax)"),
                ServiceEventScore(name: "Forearm Plank", points: plk, maxPoints: 100, passedMinimum: plk >= 45, standardLabel: "Min \(fmtSec(std.plankMinSec)) • Max \(fmtSec(std.plankMaxSec))"),
                ServiceEventScore(name: "1.5-Mile Run", points: run, maxPoints: 100, passedMinimum: run >= 45, standardLabel: "Max \(fmtSec(std.run15MiMaxSec)) • Min \(fmtSec(std.run15MiMinSec))")
            ]
            let avg = Int(((pu + plk + run) / 3.0).rounded())
            let passed = events.allSatisfy { $0.passedMinimum }
            let cls = !passed ? "Fail" : (avg >= 90 ? "Outstanding" : (avg >= 75 ? "Excellent" : (avg >= 60 ? "Good" : (avg >= 50 ? "Satisfactory" : "Probationary"))))
            return ServiceFitnessScoreBreakdown(branch: .navy, testName: "Navy PRT", orderReference: branch.orderReference, bracketLabel: std.bracketLabel, totalScore: avg, maxScore: 100, classification: cls, passedAllMinimums: passed, events: events)
        case .airForce:
            let std = dafStandards(age: age, sex: sex)
            let pu = linearScoreHigherBetter(value: min(multiInput.dafPushUps1Min, std.pushUpsMax), minVal: std.pushUpsMin, maxVal: std.pushUpsMax, minPts: 2.5, maxPts: 15.0)
            let plk = linearScoreHigherBetter(value: min(multiInput.dafPlankSeconds, std.plankMaxSec), minVal: std.plankMinSec, maxVal: std.plankMaxSec, minPts: 2.5, maxPts: 15.0)
            let run = linearScoreLowerBetter(value: max(multiInput.dafTwoMileSeconds, std.run2MiMaxSec), fastVal: std.run2MiMaxSec, slowVal: std.run2MiMinSec, minPts: 35.0, maxPts: 50.0)
            let whtrPts = scoreWHtRPoints(ratio: waistToHeightRatio)
            let events = [
                ServiceEventScore(name: "Push-Ups (1 min)", points: pu, maxPoints: 15, passedMinimum: pu >= 2.5, standardLabel: "Min \(std.pushUpsMin) • Max \(std.pushUpsMax)"),
                ServiceEventScore(name: "Forearm Plank", points: plk, maxPoints: 15, passedMinimum: plk >= 2.5, standardLabel: "Min \(fmtSec(std.plankMinSec)) • Max \(fmtSec(std.plankMaxSec))"),
                ServiceEventScore(name: "2-Mile Run", points: run, maxPoints: 50, passedMinimum: run >= 35.0, standardLabel: "Max \(fmtSec(std.run2MiMaxSec)) • Min \(fmtSec(std.run2MiMinSec))"),
                ServiceEventScore(name: "Body Comp (WHtR)", points: whtrPts, maxPoints: 20, passedMinimum: true, standardLabel: String(format: "WHtR %.2f (≤0.49 = 20 pts)", waistToHeightRatio))
            ]
            let total = Int((pu + plk + run + whtrPts).rounded())
            let passed = (pu >= 2.5 && plk >= 2.5 && run >= 35.0 && total >= 75)
            let cls = !passed ? "Unsatisfactory" : (total >= 90 ? "Excellent" : "Satisfactory")
            return ServiceFitnessScoreBreakdown(branch: .airForce, testName: "Air Force PFRA", orderReference: branch.orderReference, bracketLabel: std.bracketLabel, totalScore: total, maxScore: 100, classification: cls, passedAllMinimums: passed, events: events)
        case .spaceForce:
            let std = dafStandards(age: age, sex: sex)
            let pu = linearScoreHigherBetter(value: min(multiInput.dafPushUps1Min, std.pushUpsMax), minVal: std.pushUpsMin, maxVal: std.pushUpsMax, minPts: 3.0, maxPts: 20.0)
            let plk = linearScoreHigherBetter(value: min(multiInput.dafPlankSeconds, std.plankMaxSec), minVal: std.plankMinSec, maxVal: std.plankMaxSec, minPts: 3.0, maxPts: 20.0)
            let run = linearScoreLowerBetter(value: max(multiInput.dafTwoMileSeconds, std.run2MiMaxSec), fastVal: std.run2MiMaxSec, slowVal: std.run2MiMinSec, minPts: 42.0, maxPts: 60.0)
            let events = [
                ServiceEventScore(name: "Push-Ups (1 min)", points: pu, maxPoints: 20, passedMinimum: pu >= 3.0, standardLabel: "Min \(std.pushUpsMin) • Max \(std.pushUpsMax)"),
                ServiceEventScore(name: "Forearm Plank", points: plk, maxPoints: 20, passedMinimum: plk >= 3.0, standardLabel: "Min \(fmtSec(std.plankMinSec)) • Max \(fmtSec(std.plankMaxSec))"),
                ServiceEventScore(name: "2-Mile Run", points: run, maxPoints: 60, passedMinimum: run >= 42.0, standardLabel: "Max \(fmtSec(std.run2MiMaxSec)) • Min \(fmtSec(std.run2MiMinSec))")
            ]
            let total = Int((pu + plk + run).rounded())
            let passed = (pu >= 3.0 && plk >= 3.0 && run >= 42.0 && total >= 75)
            let cls = !passed ? "Health Concern" : (total >= 90 ? "Fit to Fight" : "Health Maintenance")
            return ServiceFitnessScoreBreakdown(branch: .spaceForce, testName: "Space Force HPA", orderReference: branch.orderReference, bracketLabel: std.bracketLabel, totalScore: total, maxScore: 100, classification: cls, passedAllMinimums: passed, events: events)
        case .coastGuard:
            let std = coastGuardPFTStandards(age: age, sex: sex)
            let pu = linearScoreHigherBetter(value: min(multiInput.uscgPushUps1Min, std.pushUpsMax), minVal: std.pushUpsMin, maxVal: std.pushUpsMax, minPts: 45, maxPts: 100)
            let plk = linearScoreHigherBetter(value: min(multiInput.uscgPlankSeconds, std.plankMaxSec), minVal: std.plankMinSec, maxVal: std.plankMaxSec, minPts: 45, maxPts: 100)
            let run = linearScoreLowerBetter(value: max(multiInput.uscgRun15MiSeconds, std.run15MiMaxSec), fastVal: std.run15MiMaxSec, slowVal: std.run15MiMinSec, minPts: 45, maxPts: 100)
            let events = [
                ServiceEventScore(name: "Push-Ups (1 min)", points: pu, maxPoints: 100, passedMinimum: pu >= 45, standardLabel: "Min \(std.pushUpsMin) • Max \(std.pushUpsMax)"),
                ServiceEventScore(name: "Forearm Plank", points: plk, maxPoints: 100, passedMinimum: plk >= 45, standardLabel: "Min \(fmtSec(std.plankMinSec)) • Max \(fmtSec(std.plankMaxSec))"),
                ServiceEventScore(name: "1.5-Mile Run", points: run, maxPoints: 100, passedMinimum: run >= 45, standardLabel: "Max \(fmtSec(std.run15MiMaxSec)) • Min \(fmtSec(std.run15MiMinSec))")
            ]
            let avg = Int(((pu + plk + run) / 3.0).rounded())
            let passed = events.allSatisfy { $0.passedMinimum }
            let cls = !passed ? "Fail (Mark 1–3)" : (avg >= 90 ? "Superior (Mark 7)" : (avg >= 75 ? "Excellent (Mark 6)" : (avg >= 60 ? "Above Avg (Mark 5)" : "Average (Mark 4)")))
            return ServiceFitnessScoreBreakdown(branch: .coastGuard, testName: "Coast Guard PFT", orderReference: branch.orderReference, bracketLabel: std.bracketLabel, totalScore: avg, maxScore: 100, classification: cls, passedAllMinimums: passed, events: events)
        }
    }

    public static func generateWeeklyPlan(
        goal: MissionGoal,
        readiness: ReadinessAssessment,
        constraints: TrainingConstraints = TrainingConstraints(),
        branch: ServiceBranch = .usmc,
        currentPFT: PFTScoreBreakdown? = nil,
        currentCFT: CFTScoreBreakdown? = nil,
        serviceScore: ServiceFitnessScoreBreakdown? = nil
    ) -> TailoredTrainingPlan {
        let deload = readiness.band == .recovery
        let capMins = max(25, constraints.maxSessionMinutes)

        var rawSessions: [PlannedSession]
        switch goal {
        case .ultra50K:
            rawSessions = [
                PlannedSession(dayLabel: "MON", title: "Trail Durability & Service Strength Maintenance", modality: "Strength", durationMinutes: 50, targetZone: "RPE 7", prescription: "Compound upper/pull maintenance, Step-Ups 3x10/leg, Single-Leg RDL 3x8, Eccentric Calf Raises 3x15, Plank 3x2:15", nutritionNote: "1.0g/lb protein + collagen/vitamin C for tendon resilience"),
                PlannedSession(dayLabel: "TUE", title: "Uphill Tempo & Grade-Adjusted Threshold", modality: "Trail Running", durationMinutes: 55, targetZone: "HR Zone 3–4", prescription: deload ? "40 min Zone 2 easy trail flush" : "15m warmup, 4x8m steady uphill threshold (3m jog recovery), 10m cooldown", nutritionNote: "50g fast carbs pre-run + 500mg sodium"),
                PlannedSession(dayLabel: "WED", title: "Mid-Week Aerobic Volume Run", modality: "Running", durationMinutes: 60, targetZone: "HR Zone 2", prescription: "6–7 mi relaxed aerobic trail/road run; nasal breathing cadence check", nutritionNote: "Standard macro targets + electrolyte bottle"),
                PlannedSession(dayLabel: "FRI", title: "Back-to-Back Fatigue Prep Run", modality: "Trail Running", durationMinutes: 50, targetZone: "HR Zone 2", prescription: deload ? "35 min easy jog" : "5–6 mi easy aerobic miles on pre-loaded legs to prime Saturday long run", nutritionNote: "Carb-load dinner (+120g carbs) + 1000mg sodium"),
                PlannedSession(dayLabel: "SAT", title: "50K Long Trail Endurance Run", modality: "Ultra Endurance", durationMinutes: deload ? 105 : 175, targetZone: "HR Zone 2", prescription: deload ? "10 mi easy trail (auto-deload)" : "18–20 mi rolling trail; practice 50K race vest, power-hiking steep grades, and 75g carbs/hr", nutritionNote: "Gut training: 75–90g carbs/hr + 800mg sodium/hr + immediate protein/carb recovery shake")
            ]
        case .heavyHike15:
            rawSessions = [
                PlannedSession(dayLabel: "MON", title: "Posterior Chain & Core Armor", modality: "Strength", durationMinutes: 55, targetZone: "RPE 7–8", prescription: "Trap-Bar Deadlift 4x5, Bulgarian Split Squat 3x8/leg, Farmer Carries 4x50m, Weighted Plank 3x90s", nutritionNote: "+40g post-lift protein & 60g complex carbs"),
                PlannedSession(dayLabel: "TUE", title: "Zone 2 Aerobic Base Run", modality: "Endurance", durationMinutes: 45, targetZone: "HR Zone 2 (135–150 bpm)", prescription: "5 miles conversational pace; nasal breathing focus to build mitochondrial density", nutritionNote: "Standard macro baseline + 16 oz electrolytes"),
                PlannedSession(dayLabel: "WED", title: "Mid-Week Fast Ruck Conditioning", modality: "Load Carriage", durationMinutes: 65, targetZone: "HR Zone 2–3", prescription: deload ? "4 mi @ 35 lb easy cadence (auto-deload)" : "6 mi @ 45 lb targeting 14:30/mi cadence, zero shuffle-running", nutritionNote: "Pre-ruck 50g carbs + 750mg sodium", packWeightLbs: deload ? 35 : 45),
                PlannedSession(dayLabel: "FRI", title: "Upper Body Volume + Foot/Ankle Prep", modality: "Service Maintenance", durationMinutes: 40, targetZone: "Low CNS", prescription: "Service test upper-body volume sets, tibialis raises 3x20, soleus strength", nutritionNote: "Anti-inflammatory omega-3s & hydration"),
                PlannedSession(dayLabel: "SAT", title: "Long Progressive Heavy Pack Hike", modality: "Load Carriage", durationMinutes: deload ? 120 : 185, targetZone: "HR Zone 2–3", prescription: deload ? "8 mi @ 50 lb (recovery volume)" : "12 mi @ 60 lb ruck; practice sock change & foot check at mile 6", nutritionNote: "60g carbs/hr + 600mg sodium/hr; refuel immediately post-hike", packWeightLbs: deload ? 50 : 60)
            ]
        case .marathon:
            rawSessions = [
                PlannedSession(dayLabel: "MON", title: "Service Core & Single-Leg Strength", modality: "Strength", durationMinutes: 45, targetZone: "RPE 7", prescription: "Upper-body maintenance 4x8, Single-Leg RDL 3x8, Calf Eccentrics 3x15, Plank 3x2:00", nutritionNote: "High protein recovery (1.0g/lb)"),
                PlannedSession(dayLabel: "TUE", title: "Lactate Threshold Cruise Intervals", modality: "Running", durationMinutes: 55, targetZone: "HR Zone 4", prescription: deload ? "40 min Zone 2 aerobic flush" : "2 mi warm-up, 4x1 mi @ 10K–HM pace (90s jog), 1.5 mi cooldown", nutritionNote: "+50g fast carbs pre-run"),
                PlannedSession(dayLabel: "WED", title: "Marathon Pace Aerobic Volume", modality: "Running", durationMinutes: 60, targetZone: "HR Zone 3", prescription: "7–8 miles with final 4 miles locked at goal marathon pace", nutritionNote: "Practice race-day gel intake at minute 35"),
                PlannedSession(dayLabel: "FRI", title: "Easy Shakeout + Strides", modality: "Running", durationMinutes: 35, targetZone: "HR Zone 2", prescription: "3.5 mi easy + 4x100m relaxed strides", nutritionNote: "Carb-load +120g Friday dinner"),
                PlannedSession(dayLabel: "SAT", title: "Progressive Long Run", modality: "Endurance", durationMinutes: deload ? 85 : 135, targetZone: "HR Zone 2", prescription: deload ? "10 mi easy Zone 2" : "16 mi aerobic build; last 3 mi at marathon pace", nutritionNote: "60–75g carbs/hr during run + electrolytes")
            ]
        case .triathlonLong:
            rawSessions = [
                PlannedSession(dayLabel: "MON", title: "CSS Endurance Swim + Service Upper Body", modality: "Swim / Strength", durationMinutes: 60, targetZone: "HR Zone 2", prescription: "2,400m steady pull/swim intervals + 4 sets pull-up/push-up volume", nutritionNote: "Immediate post-swim carbs + whey"),
                PlannedSession(dayLabel: "TUE", title: "Sweet-Spot Bike Intervals", modality: "Cycling", durationMinutes: 70, targetZone: "88–93% FTP", prescription: deload ? "50 min Zone 1–2 spin" : "3x15 min Sweet-Spot @ 88% FTP (5 min easy)", nutritionNote: "75g carbs/hr on the bike"),
                PlannedSession(dayLabel: "WED", title: "Tempo Run + Forearm Plank", modality: "Running", durationMinutes: 55, targetZone: "HR Zone 3", prescription: "6–7 mi steady run + 3x2:30 strict forearm plank holds", nutritionNote: "Electrolyte reload (1000mg sodium)"),
                PlannedSession(dayLabel: "FRI", title: "Open-Water / Pool Threshold Swim", modality: "Swimming", durationMinutes: 45, targetZone: "HR Zone 3", prescription: "10x200m CSS pace w/ 20s rest", nutritionNote: "Pre-swim 40g carbs"),
                PlannedSession(dayLabel: "SAT", title: "Long Aero Ride + Transition Brick Run", modality: "Triathlon Brick", durationMinutes: deload ? 120 : 210, targetZone: "HR Zone 2", prescription: deload ? "2 hr Zone 2 ride" : "3 hr steady endurance ride + 30 min off-the-bike transition run", nutritionNote: "Gut training: 80g carbs/hr + 800mg sodium/hr")
            ]
        case .custom:
            let customLabel = constraints.customGoalTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Custom Mission Goal" : constraints.customGoalTitle
            rawSessions = [
                PlannedSession(dayLabel: "MON", title: "\(customLabel): Primary Strength & \(branch.shortName) Prep", modality: "Strength", durationMinutes: min(capMins, 55), targetZone: "RPE 7–8", prescription: "Compound lower/upper supersets + \(branch.primaryTestName) strength/core work tailored to \(constraints.customFocus.rawValue)", nutritionNote: "Hit 1.0g/lb protein across 4 meals"),
                PlannedSession(dayLabel: "TUE", title: "Threshold Conditioning Block", modality: "Conditioning", durationMinutes: min(capMins, 50), targetZone: "HR Zone 4", prescription: deload ? "35 min Zone 2 flush" : "Goal-specific threshold intervals (4x6m @ Zone 4, 2m easy recovery)", nutritionNote: "45g fast carbs 60m prior"),
                PlannedSession(dayLabel: "WED", title: "Aerobic Base & Core Durability", modality: "Endurance", durationMinutes: min(capMins, 50), targetZone: "HR Zone 2", prescription: "Steady conversational aerobic output + anti-rotation core & plank work", nutritionNote: "Balanced macros + electrolytes"),
                PlannedSession(dayLabel: "FRI", title: "Tactical Power & Skill Circuit", modality: "Hybrid", durationMinutes: min(capMins, 45), targetZone: "HR Zone 3–4", prescription: "Loaded carries, sled/sprint mechanics, and branch-specific movement prep", nutritionNote: "Post-PT whey + fruit"),
                PlannedSession(dayLabel: "SAT", title: "Long Goal-Specific Progression", modality: "Endurance", durationMinutes: deload ? 60 : 95, targetZone: "HR Zone 2–3", prescription: deload ? "60 min easy aerobic progression" : "Progressive long session directly targeting \(customLabel)", nutritionNote: "Fuel 60g carbs/hr if >75m")
            ]
        case .pftPeak, .cftPeak, .tacticalSelection, .bcpRecomp:
            switch branch {
            case .army:
                rawSessions = [
                    PlannedSession(dayLabel: "MON", title: "AFT 3RM Hex-Bar Deadlift & HRP Strength", modality: "Army Strength", durationMinutes: 55, targetZone: "RPE 8", prescription: "Trap-Bar Deadlift 5x3 @ 82–88% 3RM, Hand-Release Push-Up density sets (5x60% max), Weighted Plank 3x90s", nutritionNote: "1.0g/lb protein + creatine monohydrate (OPSS NSF certified)"),
                    PlannedSession(dayLabel: "TUE", title: "AFT 2-Mile Speed Intervals", modality: "Track / Speed", durationMinutes: 45, targetZone: "HR Zone 4–5", prescription: deload ? "35 min Zone 2 flush" : "6x600m @ 5–8 sec faster than goal 2-mile pace (2 min walk/jog rest)", nutritionNote: "45g pre-run carbs 60m prior"),
                    PlannedSession(dayLabel: "WED", title: "Zone 2 Aerobic Base + Forearm Plank", modality: "Endurance", durationMinutes: 45, targetZone: "HR Zone 2", prescription: "4 miles easy aerobic run + 4x1:45 strict AFT forearm planks", nutritionNote: "Balanced macros + electrolytes"),
                    PlannedSession(dayLabel: "FRI", title: "Sprint-Drag-Carry (SDC) Anaerobic Power", modality: "Anaerobic Power", durationMinutes: 45, targetZone: "HR Zone 4", prescription: "90 lb sled drag repeats (4x50m), lateral shuffles, 40 lb kettlebell carries, HRP finisher", nutritionNote: "Hydrate + post-PT protein/carbs"),
                    PlannedSession(dayLabel: "SAT", title: "Aerobic Over-Distance / Ruck", modality: "Endurance", durationMinutes: 60, targetZone: "HR Zone 2", prescription: "5–6 mi conversational run OR 35–45 lb Soldier ruck march", nutritionNote: "Full recovery meal + sleep hygiene")
                ]
            case .navy, .coastGuard:
                let testTag = branch == .navy ? "Navy PRT" : "Coast Guard PFT"
                let pushCue = branch == .navy ? "2-min paced push-up intervals (4x45s)" : "1-min crisp cadence push-ups (5x55% max)"
                rawSessions = [
                    PlannedSession(dayLabel: "MON", title: "\(testTag) Push-Up Density & Core", modality: "Service Strength", durationMinutes: 45, targetZone: "RPE 7–8", prescription: "\(pushCue), incline dumbbell press 3x10, strict forearm plank accumulation (4x60–90s)", nutritionNote: "1.0g/lb protein + steady hydration"),
                    PlannedSession(dayLabel: "TUE", title: "1.5-Mile Speed / 2K Row Threshold", modality: "Track / Erg", durationMinutes: 45, targetZone: "HR Zone 4", prescription: deload ? "35 min easy Zone 2 jog or row" : "6x400m @ goal 1.5-mile pace (75s rest) OR 5x500m rowing erg @ goal 2K split", nutritionNote: "45g fast carbs pre-session"),
                    PlannedSession(dayLabel: "WED", title: "Aerobic Base & Swim / Row Cross-Train", modality: "Endurance", durationMinutes: 45, targetZone: "HR Zone 2", prescription: "35 min easy run, 500-yd swim technique, or low-impact row + hollow-body core", nutritionNote: "Balanced lean chow meal + electrolytes"),
                    PlannedSession(dayLabel: "FRI", title: "\(testTag) Tempo + Timed Push-Up Test", modality: "Conditioning", durationMinutes: 45, targetZone: "HR Zone 3–4", prescription: "15 min tempo run/row @ goal pace + 1 timed strict push-up practice set + 1 max plank hold", nutritionNote: "Post-PT protein & complex carbs"),
                    PlannedSession(dayLabel: "SAT", title: "Aerobic Endurance Builder", modality: "Endurance", durationMinutes: 55, targetZone: "HR Zone 2", prescription: "45–55 min relaxed Zone 2 run, swim, or row to widen aerobic ceiling", nutritionNote: "Recovery meal + electrolytes")
                ]
            case .airForce, .spaceForce:
                let testTag = branch == .airForce ? "Air Force PFRA" : "Space Force HPA"
                rawSessions = [
                    PlannedSession(dayLabel: "MON", title: "\(testTag) 1-Min Push-Ups & Strength", modality: "Service Strength", durationMinutes: 45, targetZone: "RPE 7–8", prescription: "5x sub-failure 1-min push-up sets (55% max), close-grip press 3x10, strict plank 4x75s", nutritionNote: "Lean protein 1.0g/lb; control waist-to-height ratio (WHtR ≤ 0.49)"),
                    PlannedSession(dayLabel: "TUE", title: "2-Mile Run / 20m HAMR Intervals", modality: "Track / Speed", durationMinutes: 45, targetZone: "HR Zone 4", prescription: deload ? "35 min easy Zone 2 flush" : "6x800m @ goal 2-mile pace (2m jog) OR 20m HAMR shuttle turn cadence drills", nutritionNote: "45g carbs 60m prior"),
                    PlannedSession(dayLabel: "WED", title: "Zone 2 Aerobic Base + Core Endurance", modality: "Endurance", durationMinutes: 45, targetZone: "HR Zone 2", prescription: "4 mi conversational pace + forearm plank / cross-leg reverse crunch progression", nutritionNote: "High-fiber, lean protein dinner for WHtR margin"),
                    PlannedSession(dayLabel: "FRI", title: "2-Mile Tempo + Component Dress Rehearsal", modality: "Conditioning", durationMinutes: 45, targetZone: "HR Zone 3–4", prescription: "15m tempo run @ goal 2-mile pace + 1-min push-up benchmark + strict plank hold", nutritionNote: "Electrolytes + recovery whey"),
                    PlannedSession(dayLabel: "SAT", title: "Long Aerobic Base Run", modality: "Endurance", durationMinutes: 55, targetZone: "HR Zone 2", prescription: "45–55 min conversational Zone 2 run to build 2-mile mitochondrial base", nutritionNote: "Balanced post-run meal")
                ]
            case .usmc:
                rawSessions = [
                    PlannedSession(dayLabel: "MON", title: "Pull-Up Hypertrophy & Ammo Can Power", modality: "USMC Strength", durationMinutes: 50, targetZone: "RPE 8", prescription: "Armstrong/Fighter Pull-Up Ladder (5 sets), 30 lb Ammo Can Press 4x35, Push-Press 4x6, Max-Quality Plank 3x2:30", nutritionNote: "Hit 1.0–1.1g/lb protein to lock in upper-body pull strength"),
                    PlannedSession(dayLabel: "TUE", title: "3-Mile PFT Speed Intervals", modality: "Track / Speed", durationMinutes: 45, targetZone: "HR Zone 4–5", prescription: deload ? "35 min easy Zone 2 jog" : "6x800m @ 5 seconds faster than goal 3-mile pace (2 min walk/jog rest)", nutritionNote: "45g pre-workout carbs 60 min prior"),
                    PlannedSession(dayLabel: "WED", title: "Aerobic Zone 2 Base + Core", modality: "Endurance", durationMinutes: 45, targetZone: "HR Zone 2", prescription: "4.5 mi easy aerobic run + hollow-body & side-plank progression", nutritionNote: "Steady hydration + lean chow meal"),
                    PlannedSession(dayLabel: "FRI", title: "CFT Maneuver Under Fire Conditioning", modality: "Anaerobic Power", durationMinutes: 45, targetZone: "HR Zone 4", prescription: "Shuttle sprints, buddy drag sled pulls (4x40 yd), low-crawl transitions, 30 lb ammo-can carries", nutritionNote: "Hydrate + creatine monohydrate (OPSS NSF certified)"),
                    PlannedSession(dayLabel: "SAT", title: "Aerobic Over-Distance / Ruck", modality: "Endurance", durationMinutes: 60, targetZone: "HR Zone 2", prescription: "5–6 mile controlled aerobic run OR 45 lb tactical ruck if prepping Selection", nutritionNote: "Balanced post-PT chow meal + sleep recovery")
                ]
            }
        }

        // Apply individualization constraints: equipment, joint guardrails, and daily time cap
        let adaptedTraining: [PlannedSession] = rawSessions.map { s in
            let isWeekendLong = (s.dayLabel == "SAT" && constraints.allowWeekendLongSession)
            let finalMins = isWeekendLong ? s.durationMinutes : min(s.durationMinutes, capMins)
            var rx = s.prescription
            if finalMins < s.durationMinutes {
                rx = "[Time-Capped \(finalMins)m] " + rx + " — compressed via supersets & shorter rests to fit your \(capMins)m window."
            }
            if constraints.equipmentAccess == .barracksMinimal {
                rx += " (Barracks adapt: swap barbells for pull-up bar, weighted pack, and push-up/Bulgarian split squat progressions.)"
            } else if constraints.equipmentAccess == .fieldAustere {
                rx += " (Field/Austere adapt: bodyweight, ammo-can, and loaded ruck substitutions.)"
            }
            if constraints.jointGuardrail == .lowerLimbProtect && s.modality.lowercased().contains("run") {
                rx = "[Shin/Joint Guard] Swap 50% road impact for Rowing, Cycling, or Swimming at matched HR zone. " + rx
            } else if constraints.jointGuardrail == .shoulderFriendly && s.modality.lowercased().contains("strength") {
                rx = "[Shoulder-Friendly] Neutral-grip pull-ups & landmine/floor press substitutions. " + rx
            }
            return PlannedSession(
                dayLabel: s.dayLabel,
                title: s.title,
                modality: s.modality,
                durationMinutes: finalMins,
                targetZone: s.targetZone,
                prescription: rx,
                nutritionNote: s.nutritionNote,
                packWeightLbs: s.packWeightLbs
            )
        }

        // Assemble full 7-day individualized week (MON..SUN) honoring restDaysPerWeek + includeFullMobilityDay
        let daySlots = ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]
        let restDays = min(3, max(0, constraints.restDaysPerWeek))
        let restSlotLabels: Set<String> = Set(["SUN", "WED", "FRI"].prefix(restDays))
        let mobilityDayLabel: String? = constraints.includeFullMobilityDay
            ? (restSlotLabels.contains("THU") ? "TUE" : "THU")
            : nil

        var weeklySchedule: [PlannedSession] = []
        var trainingQueue = adaptedTraining

        for day in daySlots {
            if restSlotLabels.contains(day) {
                weeklySchedule.append(PlannedSession(
                    dayLabel: day,
                    title: "Full Rest & Parasympathetic Recovery",
                    modality: "Rest Day",
                    durationMinutes: 0,
                    targetZone: "Complete Recovery",
                    prescription: "Zero structured load. Prioritize 8+ hrs sleep, 10-min easy walk, and HRV rebound.",
                    nutritionNote: "Hit full protein target (1.0g/lb) for tissue repair; hydrate steady."
                ))
            } else if day == mobilityDayLabel {
                weeklySchedule.append(PlannedSession(
                    dayLabel: day,
                    title: "Full Mobility, Yoga & Tissue Care Day",
                    modality: "Yoga / Mobility",
                    durationMinutes: min(capMins, 45),
                    targetZone: "HR Zone 1 / Parasympathetic",
                    prescription: "25m hip/ankle/thoracic yoga flow, 10m foam rolling & foot/calf care, 10m tactical 4-4-4-4 box breathing.",
                    nutritionNote: "Omega-3s, collagen/electrolytes, and recovery carbs."
                ))
            } else if !trainingQueue.isEmpty {
                let next = trainingQueue.removeFirst()
                weeklySchedule.append(PlannedSession(
                    dayLabel: day,
                    title: next.title,
                    modality: next.modality,
                    durationMinutes: next.durationMinutes,
                    targetZone: next.targetZone,
                    prescription: next.prescription,
                    nutritionNote: next.nutritionNote,
                    packWeightLbs: next.packWeightLbs
                ))
            } else {
                weeklySchedule.append(PlannedSession(
                    dayLabel: day,
                    title: "Optional Zone 2 Aerobic Flush",
                    modality: "Endurance",
                    durationMinutes: min(capMins, 35),
                    targetZone: "HR Zone 2",
                    prescription: "Easy 30–35 min bike, row, swim, or walk to build aerobic base without adding fatigue.",
                    nutritionNote: "Standard daily macro baseline."
                ))
            }
        }

        let goalGapTag: String
        if branch == .usmc {
            let pftGap = currentPFT.map { max(0, constraints.targetPFTScore - $0.totalScore) } ?? 0
            let cftGap = currentCFT.map { max(0, constraints.targetCFTScore - $0.totalScore) } ?? 0
            goalGapTag = "USMC PFT Goal \(constraints.targetPFTScore)\(pftGap > 0 ? " (+\(pftGap) pts)" : " ✓") • CFT Goal \(constraints.targetCFTScore)\(cftGap > 0 ? " (+\(cftGap) pts)" : " ✓")"
        } else {
            let target = min(branch.maxCompositeScore, max(branch.minPassingScore, constraints.targetServiceScore))
            let gap = serviceScore.map { max(0, target - $0.totalScore) } ?? 0
            goalGapTag = "\(branch.primaryTestName) Goal \(target)/\(branch.maxCompositeScore)\(gap > 0 ? " (+\(gap) pts)" : " ✓")"
        }

        let constraintSummary = "Cap: \(capMins)m\(constraints.allowWeekendLongSession ? " (Sat long allowed)" : " strict") • \(restDays) Rest • \(constraints.includeFullMobilityDay ? "1 Mobility Day" : "No Mobility") • \(goalGapTag)"
        let note = deload
            ? "Auto-Regulated (Readiness \(readiness.score)): Load scaled 30%. \(constraintSummary)"
            : "MARCH \(branch.shortName) Plan (Readiness \(readiness.score)): \(constraintSummary)"

        let totalWks = goal == .custom ? constraints.customWeeks : goal.durationWeeks
        let phase = goal == .custom ? "Custom Build — \(constraints.customGoalTitle)" : "Build Phase — \(branch.shortName) \(goal.rawValue)"

        return TailoredTrainingPlan(
            id: UUID(),
            goal: goal,
            phaseTitle: phase,
            weekNumber: min(4, totalWks),
            totalWeeks: totalWks,
            readinessAdjustedNote: note,
            weeklySessions: weeklySchedule
        )
    }

    private static func linearInverseScore(seconds: Int, fast: Int, slow: Int) -> Int {
        if seconds <= fast { return 100 }
        if seconds > slow { return 0 }
        let ratio = Double(slow - seconds) / Double(slow - fast)
        return Int((40.0 + ratio * 60.0).rounded())
    }

    private static func linearScoreHigherBetter(value: Int, minVal: Int, maxVal: Int, minPts: Double, maxPts: Double) -> Double {
        if value >= maxVal { return maxPts }
        if value < minVal { return 0 }
        let ratio = Double(value - minVal) / Double(max(1, maxVal - minVal))
        return ((minPts + ratio * (maxPts - minPts)) * 2.0).rounded() / 2.0
    }

    private static func linearScoreLowerBetter(value: Int, fastVal: Int, slowVal: Int, minPts: Double, maxPts: Double) -> Double {
        if value <= fastVal { return maxPts }
        if value > slowVal { return 0 }
        let ratio = Double(slowVal - value) / Double(max(1, slowVal - fastVal))
        return ((minPts + ratio * (maxPts - minPts)) * 2.0).rounded() / 2.0
    }

    private static func fmtSec(_ s: Int) -> String {
        String(format: "%d:%02d", s / 60, s % 60)
    }
}
