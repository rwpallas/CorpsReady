import SwiftUI

#if os(watchOS)
import HealthKit

@main
struct CorpsReadyWatchApp: App {
    var body: some Scene {
        WindowGroup {
            WatchTacticalDashboardView()
        }
    }
}

/// Apple Watch companion UI built for field/austere training:
/// - Offline Ruck / Heavy Pack tracker (no GPS logging for OPSEC)
/// - Live Readiness glance & Heart Rate Zone alerts
struct WatchTacticalDashboardView: View {
    @State private var packWeightLbs: Int = 45
    @State private var isRuckActive: Bool = false
    @State private var elapsedMinutes: Int = 0
    @State private var readinessScore: Int = 84

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                HStack {
                    Text("CORPSREADY")
                        .font(.caption2.bold())
                        .foregroundStyle(Color(red: 0.79, green: 0.64, blue: 0.15))
                    Spacer()
                    Text("\(readinessScore)%")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(.green)
                }

                VStack(spacing: 4) {
                    Text("RUCK LOAD: \(packWeightLbs) LB")
                        .font(.caption.bold())
                    Stepper("Pack", value: $packWeightLbs, in: 20...85, step: 5)
                        .labelsHidden()
                }
                .padding(8)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 10))

                Button(isRuckActive ? "END RUCK (\(elapsedMinutes)m)" : "START OFFLINE RUCK") {
                    isRuckActive.toggle()
                }
                .tint(isRuckActive ? .red : Color(red: 0.42, green: 0.50, blue: 0.28))

                Text("OPSEC: GPS Disabled")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 6)
        }
    }
}
#endif
