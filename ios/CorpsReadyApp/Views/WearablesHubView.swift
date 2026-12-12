import SwiftUI
import UniformTypeIdentifiers

public struct WearablesHubView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @State private var activeProvider: WearableProvider?

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // OPSEC Data Pipeline Callout
                    VStack(alignment: .leading, spacing: 6) {
                        Label("HYBRID OPSEC TELEMETRY PIPELINE", systemImage: "shield.checkered")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(TacticalTheme.olive)
                        Text(coordinator.wearables.syncStatusBanner)
                            .font(.caption)
                            .foregroundStyle(TacticalTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .tacticalCard(borderColor: TacticalTheme.olive.opacity(0.5))

                    // Optional SENTINEL Backend Connector URL
                    VStack(alignment: .leading, spacing: 8) {
                        Text("SENTINEL OAUTH2 / API PROXY URL (OPTIONAL)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(TacticalTheme.gold)
                        TextField("https://your-sentinel-api.example.com", text: $coordinator.wearables.backendBaseURLString)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .textFieldStyle(.roundedBorder)
                        Text("Used for Oura v2, WHOOP v1, and Strava v3 live OAuth2 / token fetches. Leave default or use File Import / Guided Entry offline.")
                            .font(.caption2)
                            .foregroundStyle(TacticalTheme.textMuted)
                    }
                    .tacticalCard()

                    // Connected & Available COTS Wearables
                    ForEach(coordinator.wearables.connections) { item in
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text(item.provider.rawValue)
                                        .font(.headline)
                                        .foregroundStyle(TacticalTheme.textPrimary)
                                    if item.isConnected {
                                        Text("LINKED")
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(TacticalTheme.readyGreen.opacity(0.2))
                                            .foregroundStyle(TacticalTheme.readyGreen)
                                            .clipShape(Capsule())
                                    }
                                }

                                Text(item.provider.syncTransport)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(TacticalTheme.gold)

                                Text(item.provider.primaryMetrics.joined(separator: " • "))
                                    .font(.caption)
                                    .foregroundStyle(TacticalTheme.textSecondary)
                            }

                            Spacer()

                            VStack(spacing: 6) {
                                Button(item.isConnected ? "Configure" : "Link") {
                                    activeProvider = item.provider
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(TacticalTheme.scarlet)

                                if item.isConnected {
                                    Button("Disconnect") {
                                        coordinator.wearables.disconnect(item.provider)
                                    }
                                    .font(.caption2)
                                    .foregroundStyle(TacticalTheme.textMuted)
                                }
                            }
                        }
                        .tacticalCard()
                    }
                }
                .padding()
            }
            .background(TacticalTheme.background)
            .navigationTitle("COTS Wearables")
            .sheet(item: $activeProvider) { provider in
                WearableSetupSheetView(provider: provider)
                    .environmentObject(coordinator)
            }
        }
    }
}

private enum WearableLinkMode: String, CaseIterable, Identifiable {
    case apiToken = "API / Token"
    case fileImport = "Import File"
    case guidedInput = "Guided Input"
    var id: String { rawValue }
}

private struct WearableSetupSheetView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss
    let provider: WearableProvider

    @State private var mode: WearableLinkMode = .apiToken
    @State private var accessToken: String = ""
    @State private var showingFilePicker = false
    @State private var feedbackMessage: String = ""

    // Guided Biometric Entry fields
    @State private var hrvInput: String = "74"
    @State private var rhrInput: String = "50"
    @State private var sleepInput: String = "7.5"
    @State private var restorativeInput: String = "40"
    @State private var strainInput: String = "14.0"
    @State private var activeKcalInput: String = "900"
    @State private var vo2Input: String = "53.0"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("Connection Mode", selection: $mode) {
                        ForEach(WearableLinkMode.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    if mode == .apiToken {
                        apiSection
                    } else if mode == .fileImport {
                        fileImportSection
                    } else {
                        guidedInputSection
                    }

                    if !feedbackMessage.isEmpty {
                        Text(feedbackMessage)
                            .font(.caption)
                            .foregroundStyle(TacticalTheme.gold)
                            .tacticalCard(borderColor: TacticalTheme.gold.opacity(0.4))
                    }
                }
                .padding()
            }
            .background(TacticalTheme.background)
            .navigationTitle("Link \(provider.rawValue)")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                let s = coordinator.todaySnapshot
                hrvInput = String(format: "%.0f", s.hrvMs)
                rhrInput = String(format: "%.0f", s.restingHeartRateBpm)
                sleepInput = String(format: "%.1f", s.sleepHours)
                restorativeInput = String(format: "%.0f", s.restorativeSleepPercent)
                strainInput = String(format: "%.1f", s.dailyStrain)
                activeKcalInput = String(format: "%.0f", s.activeCalories)
                vo2Input = String(format: "%.1f", s.vo2Max)
                if provider == .garmin || provider == .coros {
                    mode = .fileImport
                }
            }
            .fileImporter(
                isPresented: $showingFilePicker,
                allowedContentTypes: [.commaSeparatedText, .json, .xml, .plainText],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    let secured = url.startAccessingSecurityScopedResource()
                    defer { if secured { url.stopAccessingSecurityScopedResource() } }
                    if let content = try? String(contentsOf: url, encoding: .utf8) {
                        let parsed = coordinator.wearables.importExportFile(
                            content: content,
                            filename: url.lastPathComponent,
                            provider: provider,
                            currentSnapshot: coordinator.todaySnapshot
                        )
                        coordinator.applyWearableImport(parsed)
                        feedbackMessage = parsed.summary
                    } else {
                        feedbackMessage = "Could not read selected file."
                    }
                case .failure(let error):
                    feedbackMessage = "File selection failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private var apiSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if provider == .appleHealth {
                Text("Apple Health / Watch runs natively on-device via HealthKit with zero external servers.")
                    .font(.subheadline)
                    .foregroundStyle(TacticalTheme.textSecondary)
                Button("Authorize & Sync Apple HealthKit") {
                    Task {
                        await coordinator.healthKit.requestAuthorization()
                        coordinator.wearables.markConnected(.appleHealth, message: "Apple HealthKit authorized on-device (GPS routes excluded).")
                        feedbackMessage = "Apple HealthKit synced on-device."
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(TacticalTheme.olive)
            } else if provider == .garmin || provider == .coros {
                Text("\(provider.rawValue) restricts direct OAuth API keys to approved enterprise partners. Use the Import File tab (CSV / TCX / GPX exported from \(provider.rawValue)) or Guided Input for instant OPSEC-safe telemetry sync.")
                    .font(.caption)
                    .foregroundStyle(TacticalTheme.textSecondary)
            } else {
                Text("Paste a Personal Access Token (Oura v2) or OAuth2 Bearer Access Token (WHOOP v1 / Strava v3) to pull live telemetry through your SENTINEL Connector API. All GPS & route polylines are stripped automatically.")
                    .font(.caption)
                    .foregroundStyle(TacticalTheme.textSecondary)
                SecureField("\(provider.rawValue) Access Token", text: $accessToken)
                    .textFieldStyle(.roundedBorder)
                Button(coordinator.wearables.isSyncing ? "Fetching Live Telemetry..." : "Fetch Live \(provider.rawValue) Telemetry") {
                    Task {
                        let res = await coordinator.wearables.fetchLiveTelemetry(
                            for: provider,
                            accessToken: accessToken,
                            offlineOnly: coordinator.profile.offlineOnlyMode,
                            currentSnapshot: coordinator.todaySnapshot
                        )
                        coordinator.applyWearableImport(res)
                        feedbackMessage = res.summary
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(TacticalTheme.scarlet)
                .disabled(coordinator.wearables.isSyncing)
            }
        }
        .tacticalCard()
    }

    private var fileImportSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Import an exported CSV (Garmin Connect, WHOOP Cycles, Strava), Apple Shortcuts JSON, or TCX/GPX workout file. 100% of GPS coordinates and trackpoints are stripped on-device before ingestion.")
                .font(.caption)
                .foregroundStyle(TacticalTheme.textSecondary)

            Button {
                showingFilePicker = true
            } label: {
                Label("Choose CSV / JSON / TCX / GPX File", systemImage: "doc.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(TacticalTheme.olive)
        }
        .tacticalCard()
    }

    private var guidedInputSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Enter your latest \(provider.rawValue) morning readiness & strain readings to immediately recalculate SENTINEL readiness, macro targets, and training load.")
                .font(.caption)
                .foregroundStyle(TacticalTheme.textSecondary)

            HStack {
                labeledField("HRV (ms)", text: $hrvInput)
                labeledField("RHR (bpm)", text: $rhrInput)
            }
            HStack {
                labeledField("Sleep (hrs)", text: $sleepInput)
                labeledField("REM+Deep (%)", text: $restorativeInput)
            }
            HStack {
                labeledField("Strain (0-21)", text: $strainInput)
                labeledField("Active kcal", text: $activeKcalInput)
            }
            labeledField("VO2 Max (mL/kg/min)", text: $vo2Input)

            Button("Save Guided Telemetry") {
                let snap = coordinator.wearables.applyGuidedCheckIn(
                    provider: provider,
                    hrvMs: Double(hrvInput) ?? coordinator.todaySnapshot.hrvMs,
                    rhrBpm: Double(rhrInput) ?? coordinator.todaySnapshot.restingHeartRateBpm,
                    sleepHours: Double(sleepInput) ?? coordinator.todaySnapshot.sleepHours,
                    restorativePercent: Double(restorativeInput) ?? coordinator.todaySnapshot.restorativeSleepPercent,
                    dailyStrain: Double(strainInput) ?? coordinator.todaySnapshot.dailyStrain,
                    activeCalories: Double(activeKcalInput) ?? coordinator.todaySnapshot.activeCalories,
                    vo2Max: Double(vo2Input) ?? coordinator.todaySnapshot.vo2Max
                )
                coordinator.todaySnapshot = snap
                feedbackMessage = "Biometrics updated from \(provider.rawValue). Readiness & macro targets recalculated."
            }
            .buttonStyle(.borderedProminent)
            .tint(TacticalTheme.scarlet)
        }
        .tacticalCard()
    }

    private func labeledField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(TacticalTheme.textMuted)
            TextField(label, text: text)
                .keyboardType(.decimalPad)
                .textFieldStyle(.roundedBorder)
        }
    }
}
