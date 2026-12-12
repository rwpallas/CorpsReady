import SwiftUI

public struct ProfileBCPView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    public init() {}

    public var body: some View {
        NavigationStack {
            Form {
                Section("Marine Anthropometrics (OPSEC-Safe)") {
                    TextField("Callsign / Alias", text: $coordinator.profile.callsign)

                    Picker("Biological Sex (USMC Tables)", selection: Binding(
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

                    Picker("Operational Tempo", selection: Binding(
                        get: { coordinator.profile.tempo },
                        set: { coordinator.profile.tempo = $0 }
                    )) {
                        ForEach(OperationalTempo.allCases) { tempo in
                            Text(tempo.rawValue).tag(tempo)
                        }
                    }
                }

                Section("USMC Body Composition (MCO 6110.3A)") {
                    LabeledContent("BCP Status", value: coordinator.profile.bcpStatus.rawValue)
                    LabeledContent("Max Weight for Height", value: "\(Int(coordinator.profile.bcpMaxWeightLbs)) lbs")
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
                    Text("ATHENA is an independent advisory fitness, nutrition, and wellness tool—NOT official medical advice and NOT affiliated with or endorsed by the USMC or DoD. Consult a Medical Officer, Corpsman, or physician for medical guidance. Official PFT/CFT/BCP scores come from command/MCTIMS. Crisis support: dial 988, Press 1.")
                        .font(.caption)
                        .foregroundStyle(TacticalTheme.textSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(TacticalTheme.background)
            .navigationTitle("Profile & BCP")
        }
    }
}
