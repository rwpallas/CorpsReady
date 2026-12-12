import SwiftUI
import SwiftData
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif

@MainActor
public final class AppCoordinator: ObservableObject {
    @Published public var profile: MarineProfile
    @Published public var selectedGoal: MissionGoal = .heavyHike15
    @Published public var trainingConstraints = TrainingConstraints()
    @Published public var todaySnapshot: BiometricSnapshot
    @Published public var history14Day: [BiometricSnapshot]
    @Published public var mealsToday: [MealEntry]
    @Published public var workoutLog: [WorkoutLogEntry]
    @Published public var hydrationOuncesLogged: Int = 64
    @Published public var pftInput: PFTInput
    @Published public var cftInput: CFTInput
    @Published public var multiServiceInput = MultiServiceTestInput()
    @Published public var targetEventDate: Date = Calendar.current.date(byAdding: .weekOfYear, value: 12, to: Date()) ?? Date()
    @Published public var activePlanWeek: Int = 1
    @Published public var memoryLog: [BrainMemoryEntry] = []
    @Published public var strengthStats: StrengthSessionSummary? = nil
    @Published public var bodyCompHistory: [SmartScaleWeighIn] = []
    @Published public var lastCheckIn: QuickCheckInResult? = nil
    @Published public var isUnlocked: Bool = true

    public let healthKit = HealthKitManager()
    public let wearables = WearableConnectorService()
    public let watchSync = WatchSyncManager()
    public let macroExporter = MacroExportService()

    public init() {
        let defaultProfile = MarineProfile()
        self.profile = defaultProfile
        self.pftInput = PFTInput(pullUps: 20, plankSeconds: 225, threeMileRunSeconds: 1170, age: defaultProfile.age, sex: defaultProfile.biologicalSex)
        self.cftInput = CFTInput(mtcSeconds: 168, ammoCanLifts: 108, mufSeconds: 138, age: defaultProfile.age, sex: defaultProfile.biologicalSex)

        self.todaySnapshot = BiometricSnapshot(
            date: Date(),
            source: .whoop,
            hrvMs: 74,
            restingHeartRateBpm: 50,
            sleepHours: 7.6,
            restorativeSleepPercent: 41,
            vo2Max: 53.2,
            activeCalories: 920,
            dailyStrain: 14.2,
            respiratoryRate: 14.1
        )

        // Realistic 14-day baseline telemetry
        self.history14Day = (1...14).reversed().map { daysAgo in
            let offset = Double((daysAgo % 4) - 2)
            return BiometricSnapshot(
                date: Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date(),
                source: daysAgo % 2 == 0 ? .whoop : .garmin,
                hrvMs: 68.0 + offset * 3.5,
                restingHeartRateBpm: 52.0 - offset * 0.8,
                sleepHours: 7.2 + (daysAgo % 3 == 0 ? -0.6 : 0.4),
                restorativeSleepPercent: 36.0 + offset * 2.0,
                vo2Max: 52.8,
                activeCalories: 780.0 + Double(daysAgo % 5) * 110.0,
                dailyStrain: 11.5 + Double(daysAgo % 4) * 1.4
            )
        }

        self.mealsToday = [
            MealEntry.militaryPresets[1],
            MealEntry.militaryPresets[0]
        ]

        let cal = Calendar.current
        let now = Date()
        self.workoutLog = [
            WorkoutLogEntry(date: cal.date(byAdding: .day, value: -6, to: now)!, modality: .weightlifting, title: "Trap-Bar Deadlift & Upper Body Ladder", durationMinutes: 55, activeCalories: 410, source: .whoop),
            WorkoutLogEntry(date: cal.date(byAdding: .day, value: -5, to: now)!, modality: .running, title: "Threshold Run Intervals", durationMinutes: 42, activeCalories: 520, distanceMiles: 5.0, source: .garmin),
            WorkoutLogEntry(date: cal.date(byAdding: .day, value: -4, to: now)!, modality: .swimming, title: "Endurance CSS Swim", durationMinutes: 45, activeCalories: 460, distanceMiles: 1.2, source: .appleHealth),
            WorkoutLogEntry(date: cal.date(byAdding: .day, value: -3, to: now)!, modality: .rowing, title: "5K Aerobic Erg Row", durationMinutes: 30, activeCalories: 350, distanceMiles: 3.1, source: .whoop),
            WorkoutLogEntry(date: cal.date(byAdding: .day, value: -2, to: now)!, modality: .rucking, title: "8-Mile Heavy Pack Ruck (55 lb)", durationMinutes: 118, activeCalories: 1140, distanceMiles: 8.0, source: .garmin),
            WorkoutLogEntry(date: cal.date(byAdding: .day, value: -1, to: now)!, modality: .yoga, title: "Hip & Thoracic Mobility Flow", durationMinutes: 35, activeCalories: 140, source: .appleHealth),
            WorkoutLogEntry(date: now, modality: .running, title: "Zone 2 Base Run", durationMinutes: 38, activeCalories: 455, distanceMiles: 4.5, source: .garmin)
        ]
    }

    public var readiness: ReadinessAssessment {
        ReadinessAnalyticsEngine.evaluate(today: todaySnapshot, history14Day: history14Day)
    }

    public var rolling7DayActivity: Rolling7DayActivitySummary {
        ReadinessAnalyticsEngine.summarizeRolling7DayActivity(workouts: workoutLog)
    }

    public var macroTargets: MacroTargets {
        NutritionEngine.calculateTargets(profile: profile, goal: selectedGoal, biometrics: todaySnapshot, constraints: trainingConstraints)
    }

    public var serviceFitnessScore: ServiceFitnessScoreBreakdown {
        TrainingPlanGenerator.scoreServiceTest(
            branch: profile.serviceBranch,
            age: profile.age,
            sex: profile.biologicalSex,
            waistToHeightRatio: profile.waistToHeightRatio,
            pftInput: pftInput,
            multiInput: multiServiceInput
        )
    }

    public var trainingPlan: TailoredTrainingPlan {
        TrainingPlanGenerator.generateWeeklyPlan(
            goal: selectedGoal,
            readiness: readiness,
            constraints: trainingConstraints,
            branch: profile.serviceBranch,
            currentPFT: pftScore,
            currentCFT: cftScore,
            serviceScore: serviceFitnessScore
        )
    }

    public var pftScore: PFTScoreBreakdown {
        var input = pftInput
        input.age = profile.age
        input.sex = profile.biologicalSex
        return TrainingPlanGenerator.scorePFT(input)
    }

    public var cftScore: CFTScoreBreakdown {
        var input = cftInput
        input.age = profile.age
        input.sex = profile.biologicalSex
        return TrainingPlanGenerator.scoreCFT(input)
    }

    public func addMeal(_ meal: MealEntry) {
        mealsToday.append(meal)
        Task {
            await healthKit.logMealToHealthKit(meal)
            if macroExporter.schedule.enabled && macroExporter.schedule.frequency == .onMeal {
                await macroExporter.dispatchWebhook(
                    profile: profile,
                    meals: mealsToday,
                    targets: macroTargets,
                    hydrationOunces: hydrationOuncesLogged,
                    readiness: readiness,
                    offlineOnly: profile.offlineOnlyMode
                )
            }
        }
    }

    public func applyWearableImport(_ result: ParsedWearableImportResult) {
        if let snap = result.snapshot {
            todaySnapshot = snap
        }
        if !result.workouts.isEmpty {
            workoutLog.append(contentsOf: result.workouts)
        }
    }

    public func dispatchScheduledExportIfNeeded() {
        guard macroExporter.isExportDue() else { return }
        Task {
            await macroExporter.dispatchWebhook(
                profile: profile,
                meals: mealsToday,
                targets: macroTargets,
                hydrationOunces: hydrationOuncesLogged,
                readiness: readiness,
                offlineOnly: profile.offlineOnlyMode
            )
        }
    }

    public var brainSynthesis: LongitudinalMemorySynthesis {
        LongitudinalMemoryEngine.synthesize(entries: memoryLog)
    }

    public var periodizedBlock: PeriodizedTrainingBlock {
        PeriodizedBlockGenerator.build(goal: selectedGoal, targetDate: targetEventDate, activeWeek: activePlanWeek)
    }

    public func submitQuickCheckIn(_ rawText: String) {
        let parsed = QuickCheckInService.parse(
            rawText: rawText,
            readinessScore: readiness.score,
            recentSorenessRegions: brainSynthesis.recurringSorenessRegions
        )
        if let w = parsed.detectedWorkout { workoutLog.append(w) }
        if let m = parsed.detectedMeal { addMeal(m) }
        if let oz = parsed.hydrationOz { hydrationOuncesLogged += oz }
        memoryLog.insert(
            BrainMemoryEntry(
                type: parsed.sorenessRegions.isEmpty ? .checkin : .injury,
                summary: parsed.sanitizedText,
                tags: parsed.tags,
                rpe: parsed.rpe,
                readinessScore: readiness.score,
                sleepHours: todaySnapshot.sleepHours,
                bodyRegion: parsed.sorenessRegions.first
            ),
            at: 0
        )
        lastCheckIn = parsed
    }

    public func recordSmartScaleWeighIn(_ weighIn: SmartScaleWeighIn) {
        profile.weightLbs = weighIn.weightLbs
        if let bf = weighIn.bodyFatPercent { profile.bodyFatPercent = bf }
        if let waist = weighIn.waistInches { profile.waistInches = waist }
        bodyCompHistory.append(weighIn)
        memoryLog.insert(
            BrainMemoryEntry(
                type: .weighin,
                summary: "Smart-Scale weigh-in: \(String(format: "%.1f", weighIn.weightLbs)) lb",
                tags: ["weighin", "withings", "bcp"],
                readinessScore: readiness.score
            ),
            at: 0
        )
    }

    public func logWorkout(_ workout: WorkoutLogEntry) {
        workoutLog.append(workout)
    }

    public func authenticateBiometricsIfNeeded() {
        guard profile.requireFaceIDLock else {
            isUnlocked = true
            return
        }
        #if canImport(LocalAuthentication)
        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            isUnlocked = false
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock MARCH biometric and readiness data") { success, _ in
                Task { @MainActor in
                    self.isUnlocked = success
                }
            }
        }
        #endif
    }
}

@main
public struct CorpsReadyApp: App {
    @StateObject private var coordinator = AppCoordinator()
    @AppStorage("march_disclaimer_accepted") private var disclaimerAccepted: Bool = false

    public init() {}

    public var body: some Scene {
        WindowGroup {
            Group {
                if !disclaimerAccepted {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 10) {
                                Image(systemName: "shield.lefthalf.filled")
                                    .font(.title2)
                                    .foregroundStyle(TacticalTheme.gold)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("MARCH — ADVISORY NOTICE")
                                        .font(.headline.bold())
                                        .foregroundStyle(TacticalTheme.textPrimary)
                                    Text("Mobility, Agility, Resilience, Cognition, and Habits")
                                        .font(.caption)
                                        .foregroundStyle(TacticalTheme.textSecondary)
                                }
                            }

                            VStack(alignment: .leading, spacing: 10) {
                                Text("• Advisory Only — Not Official Medical Advice: MARCH is an informational and advisory fitness, sleep, nutrition, and longevity tool only. It does NOT provide medical advice and does not diagnose, treat, cure, or prevent any medical condition. Always consult a qualified physician, Military Medical Officer, Corpsman, or Medic before making major training or dietary changes—especially after injury or illness.")
                                Text("• Independent & Unofficial Tool: MARCH is an independent application and is NOT affiliated with, endorsed by, or sponsored by the Department of Defense (DoD), Department of Homeland Security (DHS), U.S. Marine Corps, U.S. Army, U.S. Navy, U.S. Air Force, U.S. Space Force, or U.S. Coast Guard. Official fitness and body composition scores of record always come from your command.")
                                Text("• OPSEC Reminder: Do not enter classified, unit-identifying, or deployment-sensitive information, and avoid photographing sensitive workspaces or screens when using camera meal scanning.")
                                Text("• Emergency / Crisis Support: If you are experiencing a medical emergency, call 911. For 24/7 confidential military crisis support, dial 988 then Press 1 (or text 838255).")
                                Text("• Third-Party Trademarks Notice: Apple Watch, HealthKit, Garmin, WHOOP, Oura, Strava, COROS, Withings, and all other third-party product or service names are trademarks of their respective owners and are referenced solely to identify data compatibility; no affiliation or endorsement is implied.")
                            }
                            .font(.subheadline)
                            .foregroundStyle(TacticalTheme.textSecondary)
                            .tacticalCard(borderColor: TacticalTheme.gold.opacity(0.45))

                            Button {
                                disclaimerAccepted = true
                            } label: {
                                Text("I Understand — Continue to MARCH")
                                    .font(.subheadline.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(TacticalTheme.scarlet)
                        }
                        .padding(20)
                    }
                    .background(TacticalTheme.background)
                } else if coordinator.isUnlocked {
                    RootTabView()
                        .environmentObject(coordinator)
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 52))
                            .foregroundStyle(TacticalTheme.gold)
                        Text("MARCH LOCKED")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(TacticalTheme.textPrimary)
                        Button("Authenticate with Face ID") {
                            coordinator.authenticateBiometricsIfNeeded()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(TacticalTheme.scarlet)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(TacticalTheme.background)
                }
            }
            .preferredColorScheme(.dark)
            .modelContainer(for: [MarineProfile.self])
        }
    }
}
