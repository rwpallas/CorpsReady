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

    public static func generateWeeklyPlan(
        goal: MissionGoal,
        readiness: ReadinessAssessment,
        constraints: TrainingConstraints = TrainingConstraints(),
        currentPFT: PFTScoreBreakdown? = nil,
        currentCFT: CFTScoreBreakdown? = nil
    ) -> TailoredTrainingPlan {
        let deload = readiness.band == .recovery
        let capMins = max(25, constraints.maxSessionMinutes)

        var rawSessions: [PlannedSession]
        switch goal {
        case .ultra50K:
            rawSessions = [
                PlannedSession(dayLabel: "MON", title: "Trail Durability & Pull-Up Maintenance", modality: "Strength", durationMinutes: 50, targetZone: "RPE 7", prescription: "Weighted Pull-Ups 4x6, Step-Ups 3x10/leg, Single-Leg RDL 3x8, Eccentric Calf Raises 3x15, Plank 3x2:15", nutritionNote: "1.0g/lb protein + collagen/vitamin C for tendon resilience"),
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
                PlannedSession(dayLabel: "FRI", title: "Pull-Up Volume + Foot/Ankle Prep", modality: "PFT Maintenance", durationMinutes: 40, targetZone: "Low CNS", prescription: "5x12 strict pull-ups (2 min rest), tibialis raises 3x20, soleus strength", nutritionNote: "Anti-inflammatory omega-3s & hydration"),
                PlannedSession(dayLabel: "SAT", title: "Long Progressive Heavy Pack Hike", modality: "Load Carriage", durationMinutes: deload ? 120 : 185, targetZone: "HR Zone 2–3", prescription: deload ? "8 mi @ 50 lb (recovery volume)" : "12 mi @ 60 lb ILBE/FILBE; practice sock change & foot check at mile 6", nutritionNote: "60g carbs/hr + 600mg sodium/hr; MRE or real-food refuel immediately post-hike", packWeightLbs: deload ? 50 : 60)
            ]
        case .marathon:
            rawSessions = [
                PlannedSession(dayLabel: "MON", title: "Pull-Up / Core & Single-Leg Strength", modality: "Strength", durationMinutes: 45, targetZone: "RPE 7", prescription: "Weighted Pull-Ups 4x6, Single-Leg RDL 3x8, Calf Eccentrics 3x15, Plank 3x2:00", nutritionNote: "High protein recovery (1.0g/lb)"),
                PlannedSession(dayLabel: "TUE", title: "Lactate Threshold Cruise Intervals", modality: "Running", durationMinutes: 55, targetZone: "HR Zone 4", prescription: deload ? "40 min Zone 2 aerobic flush" : "2 mi warm-up, 4x1 mi @ 10K–HM pace (90s jog), 1.5 mi cooldown", nutritionNote: "+50g fast carbs pre-run"),
                PlannedSession(dayLabel: "WED", title: "Marathon Pace Aerobic Volume", modality: "Running", durationMinutes: 60, targetZone: "HR Zone 3", prescription: "7–8 miles with final 4 miles locked at goal marathon pace", nutritionNote: "Practice race-day gel intake at minute 35"),
                PlannedSession(dayLabel: "FRI", title: "Easy Shakeout + Strides", modality: "Running", durationMinutes: 35, targetZone: "HR Zone 2", prescription: "3.5 mi easy + 4x100m relaxed strides", nutritionNote: "Carb-load +120g Friday dinner"),
                PlannedSession(dayLabel: "SAT", title: "Progressive Long Run", modality: "Endurance", durationMinutes: deload ? 85 : 135, targetZone: "HR Zone 2", prescription: deload ? "10 mi easy Zone 2" : "16 mi aerobic build; last 3 mi at marathon pace", nutritionNote: "60–75g carbs/hr during run + electrolytes")
            ]
        case .ironman:
            rawSessions = [
                PlannedSession(dayLabel: "MON", title: "CSS Endurance Swim + USMC Pull-Ups", modality: "Swim / PFT", durationMinutes: 60, targetZone: "HR Zone 2", prescription: "2,400m steady pull/swim intervals + 4x12 strict pull-ups", nutritionNote: "Immediate post-swim carbs + whey"),
                PlannedSession(dayLabel: "TUE", title: "Sweet-Spot Bike Intervals", modality: "Cycling", durationMinutes: 70, targetZone: "88–93% FTP", prescription: deload ? "50 min Zone 1–2 spin" : "3x15 min Sweet-Spot @ 88% FTP (5 min easy)", nutritionNote: "75g carbs/hr on the bike"),
                PlannedSession(dayLabel: "WED", title: "Tempo Run + USMC Plank", modality: "Running", durationMinutes: 55, targetZone: "HR Zone 3", prescription: "6–7 mi steady run + 3x2:30 USMC plank holds", nutritionNote: "Electrolyte reload (1000mg sodium)"),
                PlannedSession(dayLabel: "FRI", title: "Open-Water / Pool Threshold Swim", modality: "Swimming", durationMinutes: 45, targetZone: "HR Zone 3", prescription: "10x200m CSS pace w/ 20s rest", nutritionNote: "Pre-swim 40g carbs"),
                PlannedSession(dayLabel: "SAT", title: "Long Aero Ride + Transition Brick Run", modality: "Triathlon Brick", durationMinutes: deload ? 120 : 210, targetZone: "HR Zone 2", prescription: deload ? "2 hr Zone 2 ride" : "3 hr steady endurance ride + 30 min off-the-bike transition run", nutritionNote: "Gut training: 80g carbs/hr + 800mg sodium/hr")
            ]
        case .custom:
            let customLabel = constraints.customGoalTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Custom Mission Goal" : constraints.customGoalTitle
            rawSessions = [
                PlannedSession(dayLabel: "MON", title: "\(customLabel): Primary Strength & PFT", modality: "Strength", durationMinutes: min(capMins, 55), targetZone: "RPE 7–8", prescription: "Compound lower/upper supersets + 5 sets USMC pull-ups & 3x2:00 plank tailored to \(constraints.customFocus.rawValue)", nutritionNote: "Hit 1.0g/lb protein across 4 meals"),
                PlannedSession(dayLabel: "TUE", title: "Threshold Conditioning Block", modality: "Conditioning", durationMinutes: min(capMins, 50), targetZone: "HR Zone 4", prescription: deload ? "35 min Zone 2 flush" : "Goal-specific threshold intervals (4x6m @ Zone 4, 2m easy recovery)", nutritionNote: "45g fast carbs 60m prior"),
                PlannedSession(dayLabel: "WED", title: "Aerobic Base & Core Durability", modality: "Endurance", durationMinutes: min(capMins, 50), targetZone: "HR Zone 2", prescription: "Steady conversational aerobic output + anti-rotation core work", nutritionNote: "Balanced macros + electrolytes"),
                PlannedSession(dayLabel: "FRI", title: "Tactical Power & Skill Circuit", modality: "Hybrid", durationMinutes: min(capMins, 45), targetZone: "HR Zone 3–4", prescription: "Loaded carries, sled/sprint mechanics, and ammo-can endurance", nutritionNote: "Post-PT whey + fruit"),
                PlannedSession(dayLabel: "SAT", title: "Long Goal-Specific Progression", modality: "Endurance", durationMinutes: deload ? 60 : 95, targetZone: "HR Zone 2–3", prescription: deload ? "60 min easy aerobic progression" : "Progressive long session directly targeting \(customLabel)", nutritionNote: "Fuel 60g carbs/hr if >75m")
            ]
        case .pftPeak, .cftPeak, .tacticalSelection, .bcpRecomp:
            rawSessions = [
                PlannedSession(dayLabel: "MON", title: "Pull-Up Hypertrophy & Ammo Can Power", modality: "USMC Strength", durationMinutes: 50, targetZone: "RPE 8", prescription: "Armstrong/Fighter Pull-Up Ladder (5 sets), 30 lb Ammo Can Press 4x35, Push-Press 4x6, Max-Quality Plank 3x2:30", nutritionNote: "Hit 1.0–1.1g/lb protein to lock in upper-body pull strength"),
                PlannedSession(dayLabel: "TUE", title: "3-Mile PFT Speed Intervals", modality: "Track / Speed", durationMinutes: 45, targetZone: "HR Zone 4–5", prescription: deload ? "35 min easy Zone 2 jog" : "6x800m @ 5 seconds faster than goal 3-mile pace (2 min walk/jog rest)", nutritionNote: "45g pre-workout carbs 60 min prior"),
                PlannedSession(dayLabel: "WED", title: "Aerobic Zone 2 Base + Core", modality: "Endurance", durationMinutes: 45, targetZone: "HR Zone 2", prescription: "4.5 mi easy aerobic run + hollow-body & side-plank progression", nutritionNote: "Steady hydration + lean chow meal"),
                PlannedSession(dayLabel: "FRI", title: "CFT Maneuver Under Fire Conditioning", modality: "Anaerobic Power", durationMinutes: 45, targetZone: "HR Zone 4", prescription: "Shuttle sprints, buddy drag sled pulls (4x40 yd), low-crawl transitions, 30 lb ammo-can carries", nutritionNote: "Hydrate + creatine monohydrate (OPSS NSF certified)"),
                PlannedSession(dayLabel: "SAT", title: "Aerobic Over-Distance / Ruck", modality: "Endurance", durationMinutes: 60, targetZone: "HR Zone 2", prescription: "5–6 mile controlled aerobic run OR 45 lb tactical ruck if prepping Selection", nutritionNote: "Balanced post-PT chow meal + sleep recovery")
            ]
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

        let pftGap = currentPFT.map { max(0, constraints.targetPFTScore - $0.totalScore) } ?? 0
        let cftGap = currentCFT.map { max(0, constraints.targetCFTScore - $0.totalScore) } ?? 0
        let goalGapTag = "PFT Goal \(constraints.targetPFTScore)\(pftGap > 0 ? " (+\(pftGap) pts)" : " ✓") • CFT Goal \(constraints.targetCFTScore)\(cftGap > 0 ? " (+\(cftGap) pts)" : " ✓")"

        let constraintSummary = "Cap: \(capMins)m\(constraints.allowWeekendLongSession ? " (Sat long allowed)" : " strict") • \(restDays) Rest • \(constraints.includeFullMobilityDay ? "1 Mobility Day" : "No Mobility") • \(goalGapTag)"
        let note = deload
            ? "Auto-Regulated (Readiness \(readiness.score)): Load scaled 30%. \(constraintSummary)"
            : "ATHENA Plan (Readiness \(readiness.score)): \(constraintSummary)"

        let totalWks = goal == .custom ? constraints.customWeeks : goal.durationWeeks
        let phase = goal == .custom ? "Custom Build — \(constraints.customGoalTitle)" : "Build Phase — Individualized \(goal.rawValue)"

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
}
