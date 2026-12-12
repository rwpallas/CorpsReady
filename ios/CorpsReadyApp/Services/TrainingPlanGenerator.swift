import Foundation

/// USMC PFT/CFT scoring calculator (MCO 6100.13A reference curves) and
/// Readiness-adjusted tailored training plan generator.
public enum TrainingPlanGenerator {
    public static func scorePFT(_ input: PFTInput) -> PFTScoreBreakdown {
        // Pull-ups: Male 21–25 max 23 reps = 100 pts; Female max 11 reps = 100 pts (age-adjusted approximation)
        let maxPullUps = input.sex == .male ? (input.age >= 36 ? 21 : 23) : (input.age >= 36 ? 10 : 11)
        let minPullUps = input.sex == .male ? 5 : 2
        let pullUpPts: Int
        if input.pullUps >= maxPullUps {
            pullUpPts = 100
        } else if input.pullUps < minPullUps {
            pullUpPts = max(0, input.pullUps * 8)
        } else {
            let ratio = Double(input.pullUps - minPullUps) / Double(max(1, maxPullUps - minPullUps))
            pullUpPts = Int((40.0 + ratio * 60.0).rounded())
        }

        // Plank: Universal standard — 3:45 (225s) = 100 pts, 1:03 (63s) = 40 pts
        let plankPts: Int
        if input.plankSeconds >= 225 {
            plankPts = 100
        } else if input.plankSeconds < 63 {
            plankPts = 0
        } else {
            let ratio = Double(input.plankSeconds - 63) / Double(225 - 63)
            plankPts = Int((40.0 + ratio * 60.0).rounded())
        }

        // 3-Mile Run: Male 18:00 (1080s) = 100, 27:40 (1660s) = 40; Female 21:00 (1260s) = 100, 30:50 (1850s) = 40
        let fastSec = input.sex == .male ? 1080 : 1260
        let slowSec = input.sex == .male ? 1660 : 1850
        let runPts: Int
        if input.threeMileRunSeconds <= fastSec {
            runPts = 100
        } else if input.threeMileRunSeconds > slowSec {
            runPts = 0
        } else {
            let ratio = Double(slowSec - input.threeMileRunSeconds) / Double(slowSec - fastSec)
            runPts = Int((40.0 + ratio * 60.0).rounded())
        }

        let total = pullUpPts + plankPts + runPts
        let classification: String
        switch total {
        case 235...300: classification = "1st Class"
        case 200...234: classification = "2nd Class"
        case 150...199: classification = "3rd Class"
        default: classification = "Below Minimum"
        }

        return PFTScoreBreakdown(
            pullUpPoints: pullUpPts,
            plankPoints: plankPts,
            runPoints: runPts,
            totalScore: total,
            classification: classification,
            bcpExemptEligible: total >= 285
        )
    }

    public static func scoreCFT(_ input: CFTInput) -> CFTScoreBreakdown {
        // Movement to Contact (880 yd): Male 2:38 (158s) = 100; Female 3:10 (190s) = 100
        let mtcFast = input.sex == .male ? 158 : 190
        let mtcSlow = input.sex == .male ? 225 : 265
        let mtcPts = linearInverseScore(seconds: input.mtcSeconds, fast: mtcFast, slow: mtcSlow)

        // Ammo Can Lifts (30 lb, 2 min): Male 115 = 100; Female 75 = 100
        let ammoMax = input.sex == .male ? 115 : 75
        let ammoMin = input.sex == .male ? 45 : 25
        let ammoPts: Int
        if input.ammoCanLifts >= ammoMax {
            ammoPts = 100
        } else if input.ammoCanLifts < ammoMin {
            ammoPts = max(0, input.ammoCanLifts)
        } else {
            let ratio = Double(input.ammoCanLifts - ammoMin) / Double(ammoMax - ammoMin)
            ammoPts = Int((40.0 + ratio * 60.0).rounded())
        }

        // Maneuver Under Fire (MUF): Male 2:06 (126s) = 100; Female 2:50 (170s) = 100
        let mufFast = input.sex == .male ? 126 : 170
        let mufSlow = input.sex == .male ? 215 : 270
        let mufPts = linearInverseScore(seconds: input.mufSeconds, fast: mufFast, slow: mufSlow)

        let total = mtcPts + ammoPts + mufPts
        let classification = total >= 235 ? "1st Class" : (total >= 200 ? "2nd Class" : (total >= 150 ? "3rd Class" : "Below Minimum"))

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
