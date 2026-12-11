import SwiftUI

public struct WearablesHubView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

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

                    // Connected & Available COTS Wearables
                    ForEach(coordinator.wearables.connections) { item in
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text(item.provider.rawValue)
                                        .font(.headline)
                                        .foregroundStyle(TacticalTheme.textPrimary)
                                    if item.isConnected {
                                        Text("CONNECTED")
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

                            Button(item.isConnected ? "Disconnect" : "Connect") {
                                Task {
                                    if item.provider == .appleHealth {
                                        await coordinator.healthKit.requestAuthorization()
                                    }
                                    await coordinator.wearables.toggleConnection(
                                        for: item.provider,
                                        offlineOnly: coordinator.profile.offlineOnlyMode
                                    )
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(item.isConnected ? TacticalTheme.surfaceElevated : TacticalTheme.scarlet)
                        }
                        .tacticalCard()
                    }
                }
                .padding()
            }
            .background(TacticalTheme.background)
            .navigationTitle("COTS Wearables")
        }
    }
}
