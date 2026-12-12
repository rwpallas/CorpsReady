import SwiftUI

public struct ReadinessDashboardView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    public init() {}

    public var body: some View {
        let assessment = coordinator.readiness
        let snap = coordinator.todaySnapshot

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // OPSEC + Live Telemetry Source Strip
                    let connectedNames = coordinator.wearables.connections.filter { $0.isConnected }.map { $0.provider.rawValue }
                    let activeSourceText = connectedNames.isEmpty ? snap.source.rawValue : connectedNames.joined(separator: " • ")
                    HStack {
                        Label(coordinator.profile.stripGPSMetadata ? "OPSEC: GPS STRIPPED" : "GPS ACTIVE", systemImage: "lock.shield.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(TacticalTheme.olive)
                        Spacer()
                        Text("\(activeSourceText.uppercased()) • \(snap.date.formatted(date: .omitted, time: .shortened))")
                            .font(.caption2.monospaced())
                            .foregroundStyle(TacticalTheme.gold)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 4)

                    // Readiness Score Hero Card
                    VStack(spacing: 14) {
                        HStack(alignment: .center, spacing: 18) {
                            ZStack {
                                Circle()
                                    .stroke(TacticalTheme.surfaceElevated, lineWidth: 10)
                                    .frame(width: 92, height: 92)
                                Circle()
                                    .trim(from: 0, to: CGFloat(assessment.score) / 100.0)
                                    .stroke(
                                        TacticalTheme.readinessColor(for: assessment.score),
                                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                                    )
                                    .rotationEffect(.degrees(-90))
                                    .frame(width: 92, height: 92)
                                VStack(spacing: 2) {
                                    Text("\(assessment.score)")
                                        .font(.title.bold().monospacedDigit())
                                        .foregroundStyle(TacticalTheme.textPrimary)
                                    Text("READY")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(TacticalTheme.textMuted)
                                }
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text(assessment.band.rawValue)
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(TacticalTheme.readinessColor(for: assessment.score).opacity(0.18))
                                    .foregroundStyle(TacticalTheme.readinessColor(for: assessment.score))
                                    .clipShape(Capsule())

                                Text(assessment.coachingDirective)
                                    .font(.subheadline)
                                    .foregroundStyle(TacticalTheme.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        Divider().overlay(TacticalTheme.border)

                        HStack {
                            Label("ACWR \(String(format: "%.2f", assessment.acwr))", systemImage: "chart.line.uptrend.xyaxis")
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(TacticalTheme.gold)
                            Spacer()
                            Text(assessment.acwrStatus)
                                .font(.caption)
                                .foregroundStyle(TacticalTheme.textSecondary)
                        }
                    }
                    .tacticalCard(borderColor: TacticalTheme.readinessColor(for: assessment.score).opacity(0.45))

                    // Real-Time Biometric Telemetry Grid
                    let sleepMinsTotal = Int((snap.sleepHours * 60.0).rounded())
                    let sleepStatusLabel = snap.sleepHours >= 7.5 ? "OPTIMAL" : (snap.sleepHours >= 6.5 ? "ADEQUATE" : "SLEEP DEBT")
                    let sleepAccent: Color = snap.sleepHours >= 7.5 ? TacticalTheme.readyGreen : (snap.sleepHours >= 6.5 ? TacticalTheme.gold : TacticalTheme.scarlet)
                    let resolvedSleepSource = coordinator.wearables.isProviderConnected(snap.sleepSource)
                        ? snap.sleepSource
                        : (coordinator.wearables.preferredConnectedSleepProvider() ?? snap.sleepSource)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        TelemetryTile(
                            title: "HRV (SDNN)",
                            value: "\(Int(snap.hrvMs)) ms",
                            delta: String(format: "%+.1f%% vs 14d", assessment.hrvDeltaPercent),
                            accent: TacticalTheme.readyGreen
                        )
                        TelemetryTile(
                            title: "RESTING HR",
                            value: "\(Int(snap.restingHeartRateBpm)) bpm",
                            delta: String(format: "%+.1f bpm", assessment.rhrDeltaBpm),
                            accent: TacticalTheme.gold
                        )
                        TelemetryTile(
                            title: "SLEEP • \(sleepStatusLabel)",
                            value: String(format: "%.1f hr (%dh %02dm)", snap.sleepHours, sleepMinsTotal / 60, sleepMinsTotal % 60),
                            delta: "\(Int(snap.restorativeSleepPercent))% REM+Deep • \(resolvedSleepSource.rawValue)",
                            accent: sleepAccent
                        )
                        TelemetryTile(
                            title: "VO2 MAX / STRAIN",
                            value: String(format: "%.1f", snap.vo2Max),
                            delta: String(format: "Strain %.1f / 21", snap.dailyStrain),
                            accent: TacticalTheme.scarlet
                        )
                    }

                    // Rolling 7-Day Physical Activity & Modality Breakdown
                    let weekly = coordinator.rolling7DayActivity
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("ROLLING 7-DAY PHYSICAL ACTIVITY")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(TacticalTheme.gold)
                            Spacer()
                            Text("\(weekly.activeDaysCount)/7 ACTIVE DAYS")
                                .font(.caption2.monospaced())
                                .foregroundStyle(TacticalTheme.olive)
                        }

                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(weekly.totalMinutes / 60)h \(weekly.totalMinutes % 60)m")
                                    .font(.title3.bold().monospacedDigit())
                                    .foregroundStyle(TacticalTheme.textPrimary)
                                Text("Total Volume")
                                    .font(.caption2)
                                    .foregroundStyle(TacticalTheme.textMuted)
                            }
                            Divider().frame(height: 28).overlay(TacticalTheme.border)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(weekly.totalSessions)")
                                    .font(.title3.bold().monospacedDigit())
                                    .foregroundStyle(TacticalTheme.textPrimary)
                                Text("Sessions")
                                    .font(.caption2)
                                    .foregroundStyle(TacticalTheme.textMuted)
                            }
                            Divider().frame(height: 28).overlay(TacticalTheme.border)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(weekly.totalActiveCalories)")
                                    .font(.title3.bold().monospacedDigit())
                                    .foregroundStyle(TacticalTheme.textPrimary)
                                Text("Active kcal")
                                    .font(.caption2)
                                    .foregroundStyle(TacticalTheme.textMuted)
                            }
                        }

                        Divider().overlay(TacticalTheme.border)

                        ForEach(weekly.modalityBreakdowns) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Label(item.modality.rawValue, systemImage: item.modality.sfSymbol)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(TacticalTheme.textPrimary)
                                    Spacer()
                                    Text("\(item.totalMinutes)m • \(item.sessionCount)x • \(Int(item.sharePercent.rounded()))%")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(TacticalTheme.textSecondary)
                                }
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(TacticalTheme.surfaceElevated)
                                        Capsule()
                                            .fill(TacticalTheme.olive)
                                            .frame(width: geo.size.width * CGFloat(min(1.0, item.sharePercent / 100.0)))
                                    }
                                }
                                .frame(height: 6)
                            }
                        }
                    }
                    .tacticalCard()

                    // Active Mission Snapshot
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("ACTIVE MISSION PROFILE • \(coordinator.profile.serviceBranch.shortName)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(TacticalTheme.gold)
                            Spacer()
                            Text(coordinator.profile.bcpStatus.rawValue)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(TacticalTheme.readyGreen)
                        }
                        Text(coordinator.selectedGoal.rawValue)
                            .font(.headline)
                            .foregroundStyle(TacticalTheme.textPrimary)
                        if coordinator.profile.serviceBranch == .usmc {
                            Text("PFT: \(coordinator.pftScore.totalScore) → \(coordinator.trainingConstraints.targetPFTScore)  •  CFT: \(coordinator.cftScore.totalScore) → \(coordinator.trainingConstraints.targetCFTScore)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(TacticalTheme.textSecondary)
                        } else {
                            let svc = coordinator.serviceFitnessScore
                            Text("\(svc.testName): \(svc.totalScore)/\(svc.maxScore) (\(svc.classification)) → Goal \(coordinator.trainingConstraints.targetServiceScore)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(TacticalTheme.textSecondary)
                        }
                    }
                    .tacticalCard()
                }
                .padding()
            }
            .background(TacticalTheme.background)
            .navigationTitle("SENTINEL")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await coordinator.healthKit.refreshLatestBiometrics() }
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .foregroundStyle(TacticalTheme.gold)
                    }
                }
            }
        }
    }
}

private struct TelemetryTile: View {
    let title: String
    let value: String
    let delta: String
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption2.weight(.bold))
                .foregroundStyle(TacticalTheme.textMuted)
            Text(value)
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(TacticalTheme.textPrimary)
            Text(delta)
                .font(.caption.monospacedDigit())
                .foregroundStyle(accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .tacticalCard()
    }
}
