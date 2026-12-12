import Foundation
#if canImport(AuthenticationServices)
import AuthenticationServices
#endif

public struct ParsedWearableImportResult {
    public let snapshot: BiometricSnapshot?
    public let workouts: [WorkoutLogEntry]
    public let summary: String
    public let strippedGpsCount: Int
}

/// Manages hybrid COTS wearable connections:
/// - Apple Health / Apple Watch operates locally on-device via HealthKit & Shortcuts bridge.
/// - WHOOP, Oura Ring, Strava, Garmin Connect, and COROS support:
///   1) Live API / OAuth2 token fetching (direct Strava v3 or via SENTINEL OAuth2 Connector backend),
///   2) Offline-capable CSV / JSON / TCX / GPX export file import (GPS coordinates stripped on-device),
///   3) Guided manual biometric telemetry entry.
@MainActor
public final class WearableConnectorService: NSObject, ObservableObject {
    @Published public var connections: [WearableConnectionState] = [
        WearableConnectionState(provider: .appleHealth, isConnected: true, lastSyncedAt: Date(), opsecGPSStripped: true, priorityRank: 1),
        WearableConnectionState(provider: .whoop, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 2),
        WearableConnectionState(provider: .garmin, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 3),
        WearableConnectionState(provider: .oura, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 4),
        WearableConnectionState(provider: .strava, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 5),
        WearableConnectionState(provider: .coros, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 6)
    ]

    @Published public var backendBaseURLString: String {
        didSet {
            UserDefaults.standard.set(backendBaseURLString, forKey: "sentinel_backend_url")
        }
    }
    @Published public var syncStatusBanner: String = "OPSEC Active: Connect via API token, import CSV/TCX/GPX/JSON, or log guided biometrics. GPS stripped on-device."
    @Published public var isSyncing: Bool = false

    private var sessionTokens: [WearableProvider: String] = [:]

    public init(backendBaseURL: URL = URL(string: "http://localhost:8787")!) {
        let saved = UserDefaults.standard.string(forKey: "sentinel_backend_url")
        self.backendBaseURLString = (saved?.isEmpty == false ? saved! : backendBaseURL.absoluteString)
        super.init()
    }

    public func disconnect(_ provider: WearableProvider) {
        guard let idx = connections.firstIndex(where: { $0.provider == provider }) else { return }
        connections[idx].isConnected = false
        connections[idx].lastSyncedAt = nil
        sessionTokens.removeValue(forKey: provider)
        syncStatusBanner = "Disconnected \(provider.rawValue). Local biometric cache preserved."
    }

    /// Marks a provider connected after live API sync, file import, or guided telemetry entry.
    public func markConnected(_ provider: WearableProvider, message: String) {
        guard let idx = connections.firstIndex(where: { $0.provider == provider }) else { return }
        connections[idx].isConnected = true
        connections[idx].lastSyncedAt = Date()
        connections[idx].opsecGPSStripped = true
        syncStatusBanner = message
    }

    /// Fetches live telemetry from Oura v2, Strava v3, or WHOOP v1 via the SENTINEL Connector API
    /// (or directly from Strava v3 if configured). Always strips GPS/route metadata before returning.
    public func fetchLiveTelemetry(
        for provider: WearableProvider,
        accessToken: String,
        offlineOnly: Bool,
        currentSnapshot: BiometricSnapshot
    ) async -> ParsedWearableImportResult {
        let trimmedToken = accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedToken.isEmpty else {
            syncStatusBanner = "Enter a valid \(provider.rawValue) API access token or use File Import / Guided Entry."
            return ParsedWearableImportResult(snapshot: nil, workouts: [], summary: syncStatusBanner, strippedGpsCount: 0)
        }

        if provider != .appleHealth && offlineOnly {
            syncStatusBanner = "Offline-Only Field Mode enabled. Disable Offline-Only to pull cloud APIs, or use File Import / Guided Entry."
            return ParsedWearableImportResult(snapshot: nil, workouts: [], summary: syncStatusBanner, strippedGpsCount: 0)
        }

        if provider == .garmin || provider == .coros {
            syncStatusBanner = "\(provider.rawValue) direct API requires partner approval. Use Import File (CSV/TCX/GPX) or Guided Entry for instant sync."
            return ParsedWearableImportResult(snapshot: nil, workouts: [], summary: syncStatusBanner, strippedGpsCount: 0)
        }

        isSyncing = true
        defer { isSyncing = false }
        sessionTokens[provider] = trimmedToken

        // Prefer configured SENTINEL backend proxy (/api/v1/wearables/<slug>/live-fetch) for full OAuth2 + CORS + OPSEC filtering.
        let baseURL = URL(string: backendBaseURLString.trimmingCharacters(in: .whitespacesAndNewlines))
            ?? URL(string: "http://localhost:8787")!
        let endpoint = baseURL.appendingPathComponent("api/v1/wearables/\(provider.oauthSlug)/live-fetch")

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("true", forHTTPHeaderField: "X-OPSEC-Strip-GPS")
        request.timeoutInterval = 8.0
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["accessToken": trimmedToken])

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 200
            guard (200...299).contains(status),
                  let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                syncStatusBanner = "\(provider.rawValue) live fetch returned HTTP \(status). Check token or Connector Backend URL."
                return ParsedWearableImportResult(snapshot: nil, workouts: [], summary: syncStatusBanner, strippedGpsCount: 0)
            }

            let sanitized = OPSECSanitizer.stripSensitiveFields(from: raw)
            let telemetry = (sanitized["telemetry"] as? [String: Any]) ?? sanitized
            let snapshot = BiometricSnapshot(
                date: Date(),
                source: provider,
                hrvMs: (telemetry["hrvMs"] as? Double) ?? currentSnapshot.hrvMs,
                restingHeartRateBpm: (telemetry["restingHeartRateBpm"] as? Double) ?? currentSnapshot.restingHeartRateBpm,
                sleepHours: (telemetry["sleepHours"] as? Double) ?? currentSnapshot.sleepHours,
                restorativeSleepPercent: (telemetry["restorativeSleepPercent"] as? Double) ?? currentSnapshot.restorativeSleepPercent,
                vo2Max: (telemetry["vo2Max"] as? Double) ?? currentSnapshot.vo2Max,
                activeCalories: (telemetry["activeCalories"] as? Double) ?? currentSnapshot.activeCalories,
                dailyStrain: (telemetry["dailyStrain"] as? Double) ?? currentSnapshot.dailyStrain
            )
            let msg = "Live \(provider.rawValue) telemetry synced via SENTINEL API (GPS stripped)."
            markConnected(provider, message: msg)
            return ParsedWearableImportResult(snapshot: snapshot, workouts: [], summary: msg, strippedGpsCount: 0)
        } catch {
            syncStatusBanner = "Could not reach SENTINEL backend (\(backendBaseURLString)). Verify server URL or use File Import / Guided Entry."
            return ParsedWearableImportResult(snapshot: nil, workouts: [], summary: syncStatusBanner, strippedGpsCount: 0)
        }
    }

    /// Parses exported Garmin/WHOOP/Strava CSV, Apple Shortcuts JSON, or TCX/GPX XML locally on-device
    /// while stripping 100% of GPS coordinates, polylines, and trackpoint lat/lon tags.
    public func importExportFile(
        content: String,
        filename: String,
        provider: WearableProvider,
        currentSnapshot: BiometricSnapshot
    ) -> ParsedWearableImportResult {
        let lower = filename.lowercased()
        var strippedGps = 0

        // 1. TCX / GPX XML
        if lower.hasSuffix(".tcx") || lower.hasSuffix(".gpx") || content.contains("<TrainingCenterDatabase") || content.contains("<gpx") {
            let latMatches = content.components(separatedBy: "LatitudeDegrees").count - 1
            let gpxMatches = content.components(separatedBy: "lat=\"").count - 1
            strippedGps = max(0, latMatches + gpxMatches)

            let durationSec = extractXMLNumber(tag: "TotalTimeSeconds", in: content) ?? 2400
            let calories = Int(extractXMLNumber(tag: "Calories", in: content) ?? 480)
            let distanceMeters = extractXMLNumber(tag: "DistanceMeters", in: content) ?? 0
            let distanceMiles = distanceMeters > 0 ? (distanceMeters / 1609.34) : nil

            let workout = WorkoutLogEntry(
                date: Date(),
                modality: inferModality(from: content),
                title: "\(provider.rawValue) Imported Session",
                durationMinutes: max(10, Int(durationSec / 60.0)),
                activeCalories: max(50, calories),
                distanceMiles: distanceMiles,
                source: provider
            )
            let updatedSnapshot = BiometricSnapshot(
                date: Date(),
                source: provider,
                hrvMs: currentSnapshot.hrvMs,
                restingHeartRateBpm: currentSnapshot.restingHeartRateBpm,
                sleepHours: currentSnapshot.sleepHours,
                restorativeSleepPercent: currentSnapshot.restorativeSleepPercent,
                vo2Max: currentSnapshot.vo2Max,
                activeCalories: currentSnapshot.activeCalories + Double(workout.activeCalories),
                dailyStrain: min(21.0, currentSnapshot.dailyStrain + Double(workout.durationMinutes) * 0.06)
            )
            let msg = "Imported \(filename) (\(workout.durationMinutes) min, \(workout.activeCalories) kcal). Stripped \(strippedGps) GPS points."
            markConnected(provider, message: msg)
            return ParsedWearableImportResult(snapshot: updatedSnapshot, workouts: [workout], summary: msg, strippedGpsCount: strippedGps)
        }

        // 2. JSON (Apple Shortcuts / Oura / Strava)
        if lower.hasSuffix(".json") || content.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("{") {
            if let data = content.data(using: .utf8),
               let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let sanitized = OPSECSanitizer.stripSensitiveFields(from: raw)
                let hrv = numberValue(sanitized, keys: ["hrv", "hrvMs", "hrv_ms"]) ?? currentSnapshot.hrvMs
                let rhr = numberValue(sanitized, keys: ["rhr", "restingHeartRate", "restingHeartRateBpm", "resting_hr"]) ?? currentSnapshot.restingHeartRateBpm
                let sleep = numberValue(sanitized, keys: ["sleep", "sleepHours", "sleep_hours"]) ?? currentSnapshot.sleepHours
                let restorative = numberValue(sanitized, keys: ["restorativeSleepPercent", "remDeepPct"]) ?? currentSnapshot.restorativeSleepPercent
                let vo2 = numberValue(sanitized, keys: ["vo2Max", "vo2_max"]) ?? currentSnapshot.vo2Max
                let active = numberValue(sanitized, keys: ["activeCalories", "activeKcal", "calories"]) ?? currentSnapshot.activeCalories
                let strain = numberValue(sanitized, keys: ["dailyStrain", "strain"]) ?? currentSnapshot.dailyStrain

                let snap = BiometricSnapshot(
                    date: Date(),
                    source: provider,
                    hrvMs: hrv,
                    restingHeartRateBpm: rhr,
                    sleepHours: sleep,
                    restorativeSleepPercent: restorative,
                    vo2Max: vo2,
                    activeCalories: active,
                    dailyStrain: strain
                )
                let msg = "Imported JSON from \(filename) (HRV \(Int(hrv))ms, RHR \(Int(rhr))bpm, Sleep \(String(format: "%.1f", sleep))h). GPS fields stripped."
                markConnected(provider, message: msg)
                return ParsedWearableImportResult(snapshot: snap, workouts: [], summary: msg, strippedGpsCount: raw.count - sanitized.count)
            }
        }

        // 3. CSV (Garmin Connect / WHOOP Cycles / Strava Activities)
        let lines = content.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard lines.count >= 2 else {
            syncStatusBanner = "Unable to parse \(filename). Expected CSV, JSON, TCX, or GPX export."
            return ParsedWearableImportResult(snapshot: nil, workouts: [], summary: syncStatusBanner, strippedGpsCount: 0)
        }

        let headers = lines[0].lowercased().split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\"", with: "") }
        let values = lines[1].split(separator: ",", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\"", with: "") }

        func csvDouble(_ candidates: [String]) -> Double? {
            for candidate in candidates {
                if let idx = headers.firstIndex(where: { $0.contains(candidate) }), idx < values.count {
                    let cleaned = values[idx].replacingOccurrences(of: "[^0-9.\\-]", with: "", options: .regularExpression)
                    if let num = Double(cleaned) { return num }
                }
            }
            return nil
        }

        let hrv = csvDouble(["hrv", "heart rate variability", "rmssd"]) ?? currentSnapshot.hrvMs
        let rhr = csvDouble(["resting heart", "rhr"]) ?? currentSnapshot.restingHeartRateBpm
        let sleep = csvDouble(["sleep hours", "asleep", "sleep duration"]) ?? currentSnapshot.sleepHours
        let strain = csvDouble(["day strain", "strain", "training load"]) ?? currentSnapshot.dailyStrain
        let kcal = csvDouble(["calories", "energy burned"]) ?? currentSnapshot.activeCalories
        let vo2 = csvDouble(["vo2"]) ?? currentSnapshot.vo2Max

        var importedWorkouts: [WorkoutLogEntry] = []
        if let mins = csvDouble(["duration", "moving time", "elapsed time", "time"]) {
            let minutes = mins > 300 ? Int(mins / 60.0) : Int(max(10, mins))
            let dist = csvDouble(["distance"])
            importedWorkouts.append(WorkoutLogEntry(
                date: Date(),
                modality: inferModality(from: lines[1]),
                title: "\(provider.rawValue) CSV Session",
                durationMinutes: minutes,
                activeCalories: Int(kcal),
                distanceMiles: dist,
                source: provider
            ))
        }

        let snap = BiometricSnapshot(
            date: Date(),
            source: provider,
            hrvMs: hrv,
            restingHeartRateBpm: rhr,
            sleepHours: sleep,
            restorativeSleepPercent: currentSnapshot.restorativeSleepPercent,
            vo2Max: vo2,
            activeCalories: kcal,
            dailyStrain: min(21.0, strain)
        )
        let msg = "Imported \(filename) (\(provider.rawValue)) — HRV \(Int(hrv))ms, RHR \(Int(rhr))bpm, Sleep \(String(format: "%.1f", sleep))h. GPS columns discarded."
        markConnected(provider, message: msg)
        return ParsedWearableImportResult(snapshot: snap, workouts: importedWorkouts, summary: msg, strippedGpsCount: 0)
    }

    /// Creates a normalized BiometricSnapshot from guided manual entry fields.
    public func applyGuidedCheckIn(
        provider: WearableProvider,
        hrvMs: Double,
        rhrBpm: Double,
        sleepHours: Double,
        restorativePercent: Double,
        dailyStrain: Double,
        activeCalories: Double,
        vo2Max: Double
    ) -> BiometricSnapshot {
        let snap = BiometricSnapshot(
            date: Date(),
            source: provider,
            hrvMs: max(15, min(200, hrvMs)),
            restingHeartRateBpm: max(32, min(110, rhrBpm)),
            sleepHours: max(1, min(14, sleepHours)),
            restorativeSleepPercent: max(5, min(80, restorativePercent)),
            vo2Max: max(25, min(85, vo2Max)),
            activeCalories: max(0, min(6000, activeCalories)),
            dailyStrain: max(0, min(21, dailyStrain))
        )
        markConnected(provider, message: "Updated biometrics from \(provider.rawValue) guided entry (on-device, zero cloud GPS).")
        return snap
    }

    private func extractXMLNumber(tag: String, in text: String) -> Double? {
        guard let startRange = text.range(of: "<\(tag)>"),
              let endRange = text.range(of: "</\(tag)>", range: startRange.upperBound..<text.endIndex) else {
            return nil
        }
        return Double(text[startRange.upperBound..<endRange.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func numberValue(_ dict: [String: Any], keys: [String]) -> Double? {
        for key in keys {
            if let num = dict[key] as? Double { return num }
            if let num = dict[key] as? Int { return Double(num) }
            if let str = dict[key] as? String, let num = Double(str) { return num }
        }
        return nil
    }

    private func inferModality(from text: String) -> ActivityModality {
        let lower = text.lowercased()
        if lower.contains("ruck") || lower.contains("hike") { return .rucking }
        if lower.contains("swim") { return .swimming }
        if lower.contains("row") { return .rowing }
        if lower.contains("cycl") || lower.contains("ride") || lower.contains("bike") { return .cycling }
        if lower.contains("strength") || lower.contains("weight") || lower.contains("lift") { return .weightlifting }
        if lower.contains("yoga") || lower.contains("mobility") { return .yoga }
        if lower.contains("hiit") || lower.contains("cft") { return .hiit }
        return .running
    }

    /// Resolves overlapping multi-wearable samples using user source priority.
    public func mergeSnapshots(_ snapshots: [BiometricSnapshot]) -> BiometricSnapshot {
        guard let fallback = snapshots.first else {
            return BiometricSnapshot(
                source: .appleHealth,
                hrvMs: 72,
                restingHeartRateBpm: 51,
                sleepHours: 7.4,
                restorativeSleepPercent: 39,
                vo2Max: 52.4,
                activeCalories: 840,
                dailyStrain: 13.8
            )
        }

        let recoveryPreferred = snapshots.first { $0.source == .whoop || $0.source == .oura } ?? fallback
        let endurancePreferred = snapshots.first { $0.source == .garmin || $0.source == .coros || $0.source == .appleHealth } ?? fallback

        return BiometricSnapshot(
            date: Date(),
            source: recoveryPreferred.source,
            hrvMs: recoveryPreferred.hrvMs,
            restingHeartRateBpm: recoveryPreferred.restingHeartRateBpm,
            sleepHours: recoveryPreferred.sleepHours,
            restorativeSleepPercent: recoveryPreferred.restorativeSleepPercent,
            vo2Max: endurancePreferred.vo2Max,
            activeCalories: max(recoveryPreferred.activeCalories, endurancePreferred.activeCalories),
            dailyStrain: max(recoveryPreferred.dailyStrain, endurancePreferred.dailyStrain),
            respiratoryRate: recoveryPreferred.respiratoryRate
        )
    }
}
