import SwiftUI

public struct ProfileBCPView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    public init() {}

    public var body: some View {
        let branch = coordinator.profile.serviceBranch
        NavigationStack {
            Form {
                Section("Service Branch & Anthropometrics (OPSEC-Safe)") {
                    Picker("Military Service", selection: Binding(
                        get: { coordinator.profile.serviceBranch },
                        set: { newBranch in
                            coordinator.profile.serviceBranch = newBranch
                            coordinator.trainingConstraints.targetServiceScore = newBranch.defaultGoalScore
                        }
                    )) {
                        ForEach(ServiceBranch.allCases) { b in
                            Text(b.rawValue).tag(b)
                        }
                    }

                    TextField("Callsign / Alias", text: $coordinator.profile.callsign)

                    Picker("Biological Sex (\(branch.shortName) Tables)", selection: Binding(
                        get: { coordinator.profile.biologicalSex },
                        set: { coordinator.profile.biologicalSex = $0 }
                    )) {
                        ForEach(BiologicalSex.allCases) { sex in
                            Text(sex.rawValue).tag(sex)
                        }
                    }

                    Stepper("Age: \(coordinator.profile.age) yrs", value: $coordinator.profile.age, in: 17...65)
                    Stepper("Height: \(Int(coordinator.profile.heightInches)) in (\(Int(coordinator.profile.heightInches)/12)'\(Int(coordinator.profile.heightInches)%12)\")", value: $coordinator.profile.heightInches, in: 58...80, step: 1)
                    Stepper("Weight: \(Int(coordinator.profile.weightLbs)) lbs", value: $coordinator.profile.weightLbs, in: 95...290, step: 1)
                    Stepper(String(format: "Waist: %.1f in (WHtR %.2f)", coordinator.profile.waistInches, coordinator.profile.waistToHeightRatio), value: $coordinator.profile.waistInches, in: 24...52, step: 0.5)

                    Picker("Operational Tempo", selection: Binding(
                        get: { coordinator.profile.tempo },
                        set: { coordinator.profile.tempo = $0 }
                    )) {
                        ForEach(OperationalTempo.allCases) { tempo in
                            Text(tempo.rawValue).tag(tempo)
                        }
                    }
                }

                Section(branch.bodyCompPolicyName) {
                    LabeledContent("Fitness Test", value: branch.primaryTestName)
                    LabeledContent("Status", value: coordinator.profile.bcpStatus.rawValue)
                    LabeledContent("Waist-to-Height Ratio", value: String(format: "%.2f", coordinator.profile.waistToHeightRatio))
                    LabeledContent("Screening Max Weight", value: "\(Int(coordinator.profile.bcpMaxWeightLbs)) lbs")
                    LabeledContent("Weight Margin", value: String(format: "%+.0f lbs", coordinator.profile.weightMarginLbs))
                    LabeledContent("Max Allowable BF%", value: String(format: "%.0f%%", coordinator.profile.bcpMaxBodyFatPercent))
                    LabeledContent("Estimated BMR / TDEE", value: "\(Int(coordinator.profile.bmrCalories)) / \(Int(coordinator.profile.baselineTDEE)) kcal")
                }

                Section("OPSEC & Field Privacy Controls") {
                    Toggle("Strip GPS & Route Coordinates", isOn: $coordinator.profile.stripGPSMetadata)
                    Toggle("Offline-Only Field Mode (HealthKit Only)", isOn: $coordinator.profile.offlineOnlyMode)
                    Toggle("Require Face ID on Launch", isOn: $coordinator.profile.requireFaceIDLock)
                }

                Section("Advisory & Legal Notice") {
                    Text("MARCH (Mobility, Agility, Resilience, Cognition, and Habits) is an independent advisory tool only—NOT official medical advice and NOT affiliated with or endorsed by the DoD, DHS, or any U.S. military service branch. Consult a Medical Officer, Corpsman, Medic, or physician for medical guidance. Official fitness and body composition scores come from your command. Crisis support: dial 988, Press 1.")
                        .font(.caption)
                        .foregroundStyle(TacticalTheme.textSecondary)
                    Text("Third-Party Trademarks Notice: Apple Watch, HealthKit, Garmin, WHOOP, Oura, Strava, COROS, Withings, and all other third-party product or service names are trademarks of their respective owners and are referenced solely to identify data compatibility; no affiliation or endorsement is implied.")
                        .font(.caption2)
                        .foregroundStyle(TacticalTheme.textMuted)
                }
            }
            .scrollContentBackground(.hidden)
            .background(TacticalTheme.background)
            .navigationTitle("Profile & Standards")
        }
    }
}
