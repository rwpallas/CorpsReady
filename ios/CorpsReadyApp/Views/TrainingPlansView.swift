import SwiftUI

public struct TrainingPlansView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    public init() {}

    public var body: some View {
        let plan = coordinator.trainingPlan
        let pft = coordinator.pftScore
        let cft = coordinator.cftScore

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Mission Goal Selector
                    VStack(alignment: .leading, spacing: 10) {
                        Text("SELECT MISSION & PERFORMANCE GOAL")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(TacticalTheme.gold)

                        Picker("Mission Goal", selection: $coordinator.selectedGoal) {
                            ForEach(MissionGoal.allCases) { goal in
                                Text(goal.rawValue).tag(goal)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(TacticalTheme.textPrimary)

                        Text(coordinator.selectedGoal.nutritionFocus)
                            .font(.caption)
                            .foregroundStyle(TacticalTheme.textSecondary)

                        if coordinator.selectedGoal == .custom {
                            TextField("Manual Goal (e.g., Sub-20 3-Mi + 25 Pull-Ups)", text: $coordinator.trainingConstraints.customGoalTitle)
                                .textFieldStyle(.roundedBorder)
                            Picker("Primary Focus", selection: $coordinator.trainingConstraints.customFocus) {
                                ForEach(CustomGoalFocus.allCases) { f in
                                    Text(f.rawValue).tag(f)
                                }
                            }
                            .pickerStyle(.menu)
                            Stepper("Timeline: \(coordinator.trainingConstraints.customWeeks) weeks", value: $coordinator.trainingConstraints.customWeeks, in: 4...24)
                        }

                        Text(plan.readinessAdjustedNote)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(TacticalTheme.readinessColor(for: coordinator.readiness.score))
                    }
                    .tacticalCard()

                    // Individualized Training Constraints Card
                    VStack(alignment: .leading, spacing: 10) {
                        Text("INDIVIDUALIZED CONSTRAINTS & SCHEDULE")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(TacticalTheme.olive)

                        Stepper("Daily Time Cap: \(coordinator.trainingConstraints.maxSessionMinutes) min", value: $coordinator.trainingConstraints.maxSessionMinutes, in: 30...120, step: 15)
                        Toggle("Allow Longer Saturday Endurance / Ruck", isOn: $coordinator.trainingConstraints.allowWeekendLongSession)
                        Stepper("Full Rest Days / Week: \(coordinator.trainingConstraints.restDaysPerWeek)", value: $coordinator.trainingConstraints.restDaysPerWeek, in: 0...3)
                        Toggle("Include 1 Full Mobility / Yoga Day", isOn: $coordinator.trainingConstraints.includeFullMobilityDay)

                        Picker("Equipment Access", selection: $coordinator.trainingConstraints.equipmentAccess) {
                            ForEach(EquipmentAccess.allCases) { eq in
                                Text(eq.rawValue).tag(eq)
                            }
                        }
                        .pickerStyle(.menu)

                        Picker("Joint / Injury Guardrail", selection: $coordinator.trainingConstraints.jointGuardrail) {
                            ForEach(JointGuardrail.allCases) { g in
                                Text(g.rawValue).tag(g)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                    .font(.subheadline)
                    .tacticalCard()

                    // Service-Specific Fitness Benchmark Card (Auto-Capped by Official Age & Sex Tables)
                    let branch = coordinator.profile.serviceBranch
                    if branch == .usmc {
                        let std = TrainingPlanGenerator.standards(age: coordinator.profile.age, sex: coordinator.profile.biologicalSex)
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("USMC MCO 6100.13A • \(coordinator.profile.biologicalSex.rawValue.uppercased()) \(std.bracketLabel)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(TacticalTheme.gold)
                                Spacer()
                                if pft.totalScore >= 285 && cft.totalScore >= 285 {
                                    Text("BCP EXEMPT")
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(TacticalTheme.readyGreen.opacity(0.2))
                                        .foregroundStyle(TacticalTheme.readyGreen)
                                        .clipShape(Capsule())
                                }
                            }

                            Stepper("Pull-Ups: \(min(coordinator.pftInput.pullUps, std.pullUpsMax)) / \(std.pullUpsMax) max", value: $coordinator.pftInput.pullUps, in: 0...std.pullUpsMax)
                            Stepper("Plank: \(formatTime(min(coordinator.pftInput.plankSeconds, std.plankMaxSeconds))) / \(formatTime(std.plankMaxSeconds)) max", value: $coordinator.pftInput.plankSeconds, in: std.plankMinSeconds...std.plankMaxSeconds, step: 5)
                            Stepper("3-Mile Run: \(formatTime(max(coordinator.pftInput.threeMileRunSeconds, std.runMaxSeconds))) (\(formatTime(std.runMaxSeconds)) max)", value: $coordinator.pftInput.threeMileRunSeconds, in: std.runMaxSeconds...std.runMinSeconds, step: 10)
                            Stepper("880 yd MTC: \(formatTime(max(coordinator.cftInput.mtcSeconds, std.mtcMaxSeconds))) (\(formatTime(std.mtcMaxSeconds)) max)", value: $coordinator.cftInput.mtcSeconds, in: std.mtcMaxSeconds...std.mtcMinSeconds, step: 2)
                            Stepper("Ammo Cans: \(min(coordinator.cftInput.ammoCanLifts, std.ammoMaxReps)) / \(std.ammoMaxReps) max", value: $coordinator.cftInput.ammoCanLifts, in: 0...std.ammoMaxReps)
                            Stepper("MUF: \(formatTime(max(coordinator.cftInput.mufSeconds, std.mufMaxSeconds))) (\(formatTime(std.mufMaxSeconds)) max)", value: $coordinator.cftInput.mufSeconds, in: std.mufMaxSeconds...std.mufMinSeconds, step: 2)

                            Divider().overlay(TacticalTheme.border)

                            Stepper("Target PFT Goal: \(coordinator.trainingConstraints.targetPFTScore)/300", value: $coordinator.trainingConstraints.targetPFTScore, in: 150...300, step: 5)
                            Stepper("Target CFT Goal: \(coordinator.trainingConstraints.targetCFTScore)/300", value: $coordinator.trainingConstraints.targetCFTScore, in: 150...300, step: 5)

                            let pftGap = max(0, coordinator.trainingConstraints.targetPFTScore - pft.totalScore)
                            let cftGap = max(0, coordinator.trainingConstraints.targetCFTScore - cft.totalScore)

                            HStack {
                                Text("PFT: \(pft.totalScore) → \(coordinator.trainingConstraints.targetPFTScore) (\(pftGap == 0 ? "Goal Met" : "+\(pftGap) pts"))")
                                    .font(.caption.bold().monospacedDigit())
                                    .foregroundStyle(pftGap == 0 ? TacticalTheme.readyGreen : TacticalTheme.gold)
                                Spacer()
                                Text("CFT: \(cft.totalScore) → \(coordinator.trainingConstraints.targetCFTScore) (\(cftGap == 0 ? "Goal Met" : "+\(cftGap) pts"))")
                                    .font(.caption.bold().monospacedDigit())
                                    .foregroundStyle(cftGap == 0 ? TacticalTheme.readyGreen : TacticalTheme.olive)
                            }
                        }
                        .tacticalCard()
                    } else {
                        let svc = coordinator.serviceFitnessScore
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("\(svc.testName.uppercased()) • \(coordinator.profile.biologicalSex.rawValue.uppercased()) \(svc.bracketLabel)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(TacticalTheme.gold)
                                Spacer()
                                Text(svc.classification.uppercased())
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background((svc.passedAllMinimums ? TacticalTheme.readyGreen : TacticalTheme.scarlet).opacity(0.2))
                                    .foregroundStyle(svc.passedAllMinimums ? TacticalTheme.readyGreen : TacticalTheme.scarlet)
                                    .clipShape(Capsule())
                            }

                            if branch == .army {
                                let std = TrainingPlanGenerator.armyAFTStandards(age: coordinator.profile.age, sex: coordinator.profile.biologicalSex)
                                Stepper("3RM Deadlift: \(min(coordinator.multiServiceInput.aftDeadliftLbs, std.deadliftMaxLbs)) / \(std.deadliftMaxLbs) lb max", value: $coordinator.multiServiceInput.aftDeadliftLbs, in: std.deadliftMinLbs...std.deadliftMaxLbs, step: 10)
                                Stepper("HR Push-Ups: \(min(coordinator.multiServiceInput.aftPushUps, std.hrpMaxReps)) / \(std.hrpMaxReps) max", value: $coordinator.multiServiceInput.aftPushUps, in: 0...std.hrpMaxReps)
                                Stepper("Sprint-Drag-Carry: \(formatTime(max(coordinator.multiServiceInput.aftSdcSeconds, std.sdcMaxSec))) (\(formatTime(std.sdcMaxSec)) max)", value: $coordinator.multiServiceInput.aftSdcSeconds, in: std.sdcMaxSec...std.sdcMinSec, step: 2)
                                Stepper("Forearm Plank: \(formatTime(min(coordinator.multiServiceInput.aftPlankSeconds, std.plankMaxSec))) / \(formatTime(std.plankMaxSec)) max", value: $coordinator.multiServiceInput.aftPlankSeconds, in: std.plankMinSec...std.plankMaxSec, step: 5)
                                Stepper("2-Mile Run: \(formatTime(max(coordinator.multiServiceInput.aftTwoMileSeconds, std.run2MiMaxSec))) (\(formatTime(std.run2MiMaxSec)) max)", value: $coordinator.multiServiceInput.aftTwoMileSeconds, in: std.run2MiMaxSec...std.run2MiMinSec, step: 10)
                            } else if branch == .navy {
                                let std = TrainingPlanGenerator.navyPRTStandards(age: coordinator.profile.age, sex: coordinator.profile.biologicalSex)
                                Stepper("2-Min Push-Ups: \(min(coordinator.multiServiceInput.navyPushUps2Min, std.pushUpsMax)) / \(std.pushUpsMax) max", value: $coordinator.multiServiceInput.navyPushUps2Min, in: 0...std.pushUpsMax)
                                Stepper("Forearm Plank: \(formatTime(min(coordinator.multiServiceInput.navyPlankSeconds, std.plankMaxSec))) / \(formatTime(std.plankMaxSec)) max", value: $coordinator.multiServiceInput.navyPlankSeconds, in: std.plankMinSec...std.plankMaxSec, step: 5)
                                Stepper("1.5-Mile Run: \(formatTime(max(coordinator.multiServiceInput.navyRun15MiSeconds, std.run15MiMaxSec))) (\(formatTime(std.run15MiMaxSec)) max)", value: $coordinator.multiServiceInput.navyRun15MiSeconds, in: std.run15MiMaxSec...std.run15MiMinSec, step: 5)
                            } else if branch == .coastGuard {
                                let std = TrainingPlanGenerator.coastGuardPFTStandards(age: coordinator.profile.age, sex: coordinator.profile.biologicalSex)
                                Stepper("1-Min Push-Ups: \(min(coordinator.multiServiceInput.uscgPushUps1Min, std.pushUpsMax)) / \(std.pushUpsMax) max", value: $coordinator.multiServiceInput.uscgPushUps1Min, in: 0...std.pushUpsMax)
                                Stepper("Forearm Plank: \(formatTime(min(coordinator.multiServiceInput.uscgPlankSeconds, std.plankMaxSec))) / \(formatTime(std.plankMaxSec)) max", value: $coordinator.multiServiceInput.uscgPlankSeconds, in: std.plankMinSec...std.plankMaxSec, step: 5)
                                Stepper("1.5-Mile Run: \(formatTime(max(coordinator.multiServiceInput.uscgRun15MiSeconds, std.run15MiMaxSec))) (\(formatTime(std.run15MiMaxSec)) max)", value: $coordinator.multiServiceInput.uscgRun15MiSeconds, in: std.run15MiMaxSec...std.run15MiMinSec, step: 5)
                            } else {
                                let std = TrainingPlanGenerator.dafStandards(age: coordinator.profile.age, sex: coordinator.profile.biologicalSex)
                                Stepper("1-Min Push-Ups: \(min(coordinator.multiServiceInput.dafPushUps1Min, std.pushUpsMax)) / \(std.pushUpsMax) max", value: $coordinator.multiServiceInput.dafPushUps1Min, in: 0...std.pushUpsMax)
                                Stepper("Forearm Plank: \(formatTime(min(coordinator.multiServiceInput.dafPlankSeconds, std.plankMaxSec))) / \(formatTime(std.plankMaxSec)) max", value: $coordinator.multiServiceInput.dafPlankSeconds, in: std.plankMinSec...std.plankMaxSec, step: 5)
                                Stepper("2-Mile Run: \(formatTime(max(coordinator.multiServiceInput.dafTwoMileSeconds, std.run2MiMaxSec))) (\(formatTime(std.run2MiMaxSec)) max)", value: $coordinator.multiServiceInput.dafTwoMileSeconds, in: std.run2MiMaxSec...std.run2MiMinSec, step: 10)
                            }

                            Divider().overlay(TacticalTheme.border)

                            Stepper("Target \(branch.shortName) Goal: \(coordinator.trainingConstraints.targetServiceScore)/\(branch.maxCompositeScore)", value: $coordinator.trainingConstraints.targetServiceScore, in: branch.minPassingScore...branch.maxCompositeScore, step: branch == .army ? 10 : 5)

                            let gap = max(0, coordinator.trainingConstraints.targetServiceScore - svc.totalScore)
                            Text("Score: \(svc.totalScore)/\(svc.maxScore) → Goal \(coordinator.trainingConstraints.targetServiceScore) (\(gap == 0 ? "Goal Met" : "+\(gap) pts"))")
                                .font(.caption.bold().monospacedDigit())
                                .foregroundStyle(gap == 0 ? TacticalTheme.readyGreen : TacticalTheme.gold)
                        }
                        .tacticalCard()
                    }

                    // Tailored Weekly Schedule
                    VStack(alignment: .leading, spacing: 12) {
                        Text("WEEK \(plan.weekNumber)/\(plan.totalWeeks) — \(plan.phaseTitle.uppercased())")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(TacticalTheme.gold)

                        ForEach(plan.weeklySessions) { session in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(session.dayLabel)
                                        .font(.caption.bold().monospaced())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(TacticalTheme.scarlet.opacity(0.25))
                                        .foregroundStyle(TacticalTheme.scarlet)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))

                                    Text(session.title)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(TacticalTheme.textPrimary)

                                    Spacer()

                                    Text("\(session.durationMinutes)m")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(TacticalTheme.textSecondary)
                                }

                                Text(session.prescription)
                                    .font(.caption)
                                    .foregroundStyle(TacticalTheme.textPrimary)

                                HStack {
                                    Label(session.targetZone, systemImage: "heart.fill")
                                    if let pack = session.packWeightLbs {
                                        Label("\(pack) lb Pack", systemImage: "backpack.fill")
                                    }
                                }
                                .font(.caption2)
                                .foregroundStyle(TacticalTheme.olive)

                                Text("Fuel: \(session.nutritionNote)")
                                    .font(.caption2)
                                    .foregroundStyle(TacticalTheme.gold)
                            }
                            .padding(.vertical, 6)
                            Divider().overlay(TacticalTheme.border)
                        }
                    }
                    .tacticalCard()
                }
                .padding()
            }
            .background(TacticalTheme.background)
            .navigationTitle("Training Plans")
        }
    }

    private func formatTime(_ totalSeconds: Int) -> String {
        let mins = totalSeconds / 60
        let secs = totalSeconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
