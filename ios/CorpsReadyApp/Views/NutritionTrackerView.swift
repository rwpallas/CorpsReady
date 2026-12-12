import SwiftUI

public struct NutritionTrackerView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @State private var customName = ""
    @State private var customProtein = "40"
    @State private var customCarbs = "55"
    @State private var customFat = "12"
    @State private var showingScanner = false

    public init() {}

    public var body: some View {
        let targets = coordinator.macroTargets
        let loggedCalories = coordinator.mealsToday.reduce(0) { $0 + $1.calories }
        let loggedProtein = coordinator.mealsToday.reduce(0) { $0 + $1.proteinGrams }
        let loggedCarbs = coordinator.mealsToday.reduce(0) { $0 + $1.carbsGrams }
        let loggedFat = coordinator.mealsToday.reduce(0) { $0 + $1.fatGrams }

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Calorie & Macro Summary Card
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("DAILY FUEL BUDGET")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(TacticalTheme.gold)
                                Text("\(loggedCalories) / \(targets.calories) kcal")
                                    .font(.title2.bold().monospacedDigit())
                                    .foregroundStyle(TacticalTheme.textPrimary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("SODIUM TARGET")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(TacticalTheme.textMuted)
                                Text("\(targets.sodiumMg) mg")
                                    .font(.subheadline.bold().monospacedDigit())
                                    .foregroundStyle(TacticalTheme.olive)
                            }
                        }

                        MacroProgressBar(label: "Protein", current: loggedProtein, target: targets.proteinGrams, unit: "g", color: TacticalTheme.scarlet)
                        MacroProgressBar(label: "Carbohydrates", current: loggedCarbs, target: targets.carbsGrams, unit: "g", color: TacticalTheme.gold)
                        MacroProgressBar(label: "Fats", current: loggedFat, target: targets.fatGrams, unit: "g", color: TacticalTheme.olive)

                        Text(targets.rationale)
                            .font(.caption)
                            .foregroundStyle(TacticalTheme.textSecondary)
                    }
                    .tacticalCard()

                    // Hydration & Electrolytes
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("HYDRATION")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(TacticalTheme.textMuted)
                            Text("\(coordinator.hydrationOuncesLogged) / \(targets.hydrationOunces) oz")
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(TacticalTheme.textPrimary)
                        }
                        Spacer()
                        Button("+16 oz") {
                            coordinator.hydrationOuncesLogged += 16
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(TacticalTheme.olive)
                    }
                    .tacticalCard()

                    // Quick Chow Hall & MRE Presets
                    VStack(alignment: .leading, spacing: 10) {
                        Text("QUICK LOG: CHOW HALL / MRE / FIELD FUEL")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(TacticalTheme.gold)

                        ForEach(MealEntry.militaryPresets) { preset in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(TacticalTheme.textPrimary)
                                    Text("\(preset.calories) kcal • P \(preset.proteinGrams)g • C \(preset.carbsGrams)g • F \(preset.fatGrams)g")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(TacticalTheme.textSecondary)
                                }
                                Spacer()
                                Button {
                                    coordinator.addMeal(MealEntry(
                                        name: preset.name,
                                        category: preset.category,
                                        calories: preset.calories,
                                        proteinGrams: preset.proteinGrams,
                                        carbsGrams: preset.carbsGrams,
                                        fatGrams: preset.fatGrams
                                    ))
                                } label: {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(TacticalTheme.gold)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .tacticalCard()

                    // Custom Macro Quick Entry
                    VStack(alignment: .leading, spacing: 10) {
                        Text("CUSTOM MACRO ENTRY")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(TacticalTheme.textMuted)
                        TextField("Meal name (e.g., Barracks Turkey Wrap)", text: $customName)
                            .textFieldStyle(.roundedBorder)
                        HStack {
                            TextField("P (g)", text: $customProtein).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                            TextField("C (g)", text: $customCarbs).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                            TextField("F (g)", text: $customFat).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                        }
                        Button("Log Meal & Sync to Apple Health") {
                            let p = Int(customProtein) ?? 0
                            let c = Int(customCarbs) ?? 0
                            let f = Int(customFat) ?? 0
                            let kcal = (p * 4) + (c * 4) + (f * 9)
                            let title = customName.trimmingCharacters(in: .whitespaces).isEmpty ? "Custom Fuel" : customName
                            coordinator.addMeal(MealEntry(name: title, category: .lunch, calories: kcal, proteinGrams: p, carbsGrams: c, fatGrams: f))
                            customName = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(TacticalTheme.scarlet)
                    }
                    .tacticalCard()

                    // Automated Macro & Readiness Export Scheduler
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("AUTOMATED MACRO EXPORT", systemImage: "arrow.up.doc.on.clipboard")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(TacticalTheme.gold)
                            Spacer()
                            Toggle("", isOn: $coordinator.macroExporter.schedule.enabled)
                                .labelsHidden()
                                .tint(TacticalTheme.olive)
                        }

                        Picker("Frequency", selection: $coordinator.macroExporter.schedule.frequency) {
                            ForEach(MacroExportFrequency.allCases) { freq in
                                Text(freq.label).tag(freq)
                            }
                        }
                        .pickerStyle(.menu)

                        Picker("Format", selection: $coordinator.macroExporter.schedule.format) {
                            ForEach(MacroExportFormat.allCases) { fmt in
                                Text(fmt.label).tag(fmt)
                            }
                        }
                        .pickerStyle(.segmented)

                        if coordinator.macroExporter.schedule.frequency == .daily
                            || coordinator.macroExporter.schedule.frequency == .weekly
                            || coordinator.macroExporter.schedule.frequency == .rolling7d {
                            Stepper(
                                String(format: "Scheduled Hour: %02d:00 LCL", coordinator.macroExporter.schedule.scheduledHourLocal),
                                value: $coordinator.macroExporter.schedule.scheduledHourLocal,
                                in: 0...23
                            )
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(TacticalTheme.textPrimary)
                        }

                        TextField("Optional HTTPS Webhook (Zapier / Make / Sheets)", text: $coordinator.macroExporter.schedule.webhookURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .textFieldStyle(.roundedBorder)

                        Text(coordinator.macroExporter.nextExportDescription())
                            .font(.caption2.monospaced())
                            .foregroundStyle(TacticalTheme.olive)

                        Text(coordinator.macroExporter.statusMessage)
                            .font(.caption2)
                            .foregroundStyle(TacticalTheme.textSecondary)

                        HStack(spacing: 10) {
                            if let exportURL = coordinator.macroExporter.writeTemporaryExportFile(
                                profile: coordinator.profile,
                                meals: coordinator.mealsToday,
                                targets: targets,
                                hydrationOunces: coordinator.hydrationOuncesLogged,
                                readiness: coordinator.readiness
                            ) {
                                ShareLink(item: exportURL) {
                                    Label("Export \(coordinator.macroExporter.schedule.format.rawValue.uppercased())", systemImage: "square.and.arrow.up")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(TacticalTheme.olive)
                            }

                            Button(coordinator.macroExporter.isDispatching ? "Sending..." : "Send Webhook") {
                                Task {
                                    await coordinator.macroExporter.dispatchWebhook(
                                        profile: coordinator.profile,
                                        meals: coordinator.mealsToday,
                                        targets: targets,
                                        hydrationOunces: coordinator.hydrationOuncesLogged,
                                        readiness: coordinator.readiness,
                                        offlineOnly: coordinator.profile.offlineOnlyMode
                                    )
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(TacticalTheme.scarlet)
                            .disabled(coordinator.macroExporter.isDispatching)
                        }
                    }
                    .tacticalCard(borderColor: TacticalTheme.gold.opacity(0.4))
                }
                .padding()
            }
            .background(TacticalTheme.background)
            .navigationTitle("Nutrition & Macros")
            .onAppear {
                coordinator.dispatchScheduledExportIfNeeded()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingScanner = true
                    } label: {
                        Label("Scan Meal", systemImage: "camera.viewfinder")
                            .foregroundStyle(TacticalTheme.gold)
                    }
                }
            }
            .sheet(isPresented: $showingScanner) {
                MealScannerSheetView()
                    .environmentObject(coordinator)
            }
        }
    }
}

private struct MacroProgressBar: View {
    let label: String
    let current: Int
    let target: Int
    let unit: String
    let color: Color

    var body: some View {
        let ratio = min(1.0, Double(current) / Double(max(1, target)))
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TacticalTheme.textPrimary)
                Spacer()
                Text("\(current) / \(target)\(unit)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(TacticalTheme.textSecondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(TacticalTheme.surfaceElevated)
                    Capsule().fill(color).frame(width: geo.size.width * ratio)
                }
            }
            .frame(height: 8)
        }
    }
}
