import SwiftUI

public struct WellnessResourcesView: View {
    @State private var selectedDomain: WellnessDomain = .physical
    @State private var breathingActive = false
    @State private var breathPhase = "Ready — 4s Box Breathing"

    public init() {}

    public var body: some View {
        let filtered = WellnessResource.offlineLibrary.filter { $0.domain == selectedDomain }

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Domain Picker (Physical, Mental, Social, Spiritual)
                    Picker("Wellness Domain", selection: $selectedDomain) {
                        ForEach(WellnessDomain.allCases) { domain in
                            Text(domain.rawValue).tag(domain)
                        }
                    }
                    .pickerStyle(.segmented)

                    // Tactical Box Breathing Utility (Offline-ready)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("TACTICAL DOWN-REGULATION", systemImage: "wind")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(TacticalTheme.gold)
                            Spacer()
                            Text("OFFLINE READY")
                                .font(.caption2.monospaced())
                                .foregroundStyle(TacticalTheme.olive)
                        }
                        Text(breathPhase)
                            .font(.headline)
                            .foregroundStyle(TacticalTheme.textPrimary)
                        Button(breathingActive ? "Stop Drill" : "Start 4-4-4-4 Box Breathing") {
                            breathingActive.toggle()
                            breathPhase = breathingActive ? "Inhale 4s • Hold 4s • Exhale 4s • Hold 4s" : "Ready — 4s Box Breathing"
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(TacticalTheme.olive)
                    }
                    .tacticalCard()

                    // Offline Curated Total Force Wellness Guides
                    ForEach(filtered) { resource in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label(resource.authorityTag, systemImage: resource.domain.sfSymbol)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(TacticalTheme.gold)
                                Spacer()
                                Text("\(resource.readMinutes) min read")
                                    .font(.caption2)
                                    .foregroundStyle(TacticalTheme.textMuted)
                            }

                            Text(resource.title)
                                .font(.headline)
                                .foregroundStyle(TacticalTheme.textPrimary)

                            Text(resource.summary)
                                .font(.subheadline)
                                .foregroundStyle(TacticalTheme.textSecondary)

                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(resource.actionableProtocol, id: \.self) { step in
                                    Text("• \(step)")
                                        .font(.caption)
                                        .foregroundStyle(TacticalTheme.textPrimary)
                                }
                            }
                            .padding(.top, 4)
                        }
                        .tacticalCard()
                    }
                }
                .padding()
            }
            .background(TacticalTheme.background)
            .navigationTitle("Total Force Wellness")
        }
    }
}
