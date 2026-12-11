import Foundation
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

/// Synchronizes live readiness summaries, ruck pack weight presets, and offline Apple Watch workouts
/// between iPhone and Apple Watch without requiring cellular or Wi-Fi connectivity.
@MainActor
public final class WatchSyncManager: NSObject, ObservableObject {
    @Published public var isWatchReachable: Bool = false
    @Published public var lastWatchSync: Date?

    public override init() {
        super.init()
        #if canImport(WatchConnectivity)
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
        #endif
    }

    public func pushReadinessToWatch(score: Int, band: ReadinessBand, calorieTarget: Int) {
        #if canImport(WatchConnectivity)
        guard WCSession.default.activationState == .activated else { return }
        let context: [String: Any] = [
            "readinessScore": score,
            "readinessBand": band.rawValue,
            "calorieTarget": calorieTarget,
            "updatedAt": Date().timeIntervalSince1970
        ]
        try? WCSession.default.updateApplicationContext(context)
        lastWatchSync = Date()
        #endif
    }
}

#if canImport(WatchConnectivity)
extension WatchSyncManager: WCSessionDelegate {
    nonisolated public func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor in
            self.isWatchReachable = session.isReachable
        }
    }

    #if os(iOS)
    nonisolated public func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated public func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif
}
#endif
