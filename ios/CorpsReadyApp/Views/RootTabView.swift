import SwiftUI

public struct RootTabView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    public init() {}

    public var body: some View {
        TabView {
            ReadinessDashboardView()
                .tabItem {
                    Label("Readiness", systemImage: "waveform.path.ecg")
                }

            NutritionTrackerView()
                .tabItem {
                    Label("Fuel", systemImage: "flame.fill")
                }

            TrainingPlansView()
                .tabItem {
                    Label("Plans", systemImage: "figure.run")
                }

            WearablesHubView()
                .tabItem {
                    Label("Wearables", systemImage: "applewatch.radiowaves.left.and.right")
                }

            WellnessResourcesView()
                .tabItem {
                    Label("Wellness", systemImage: "shield.lefthalf.filled")
                }

            ProfileBCPView()
                .tabItem {
                    Label("Profile", systemImage: "person.text.rectangle")
                }
        }
        .tint(TacticalTheme.gold)
    }
}
