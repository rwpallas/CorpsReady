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
///   1) Live API / OAuth2 token fetching (direct Strava v3 or via MARCH OAuth2 Connector backend),
///   2) Offline-capable CSV / JSON / TCX / GPX export file import (GPS coordinates stripped on-device),
///   3) Guided manual biometric telemetry entry.
@MainActor
public final class WearableConnectorService: NSObject, ObservableObject {
    @Published public var connections: [WearableConnectionState] = [
        WearableConnectionState(provider: .whoop, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 1),
        WearableConnectionState(provider: .garmin, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 2),
        WearableConnectionState(provider: .oura, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 3),
        WearableConnectionState(provider: .strava, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 4),
        WearableConnectionState(provider: .coros, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 5),
        WearableConnectionState(provider: .appleHealth, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 6),
        WearableConnectionState(provider: .strength, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 7),
        WearableConnectionState(provider: .withings, isConnected: false, lastSyncedAt: nil, opsecGPSStripped: true, priorityRank: 8)
    ]

    @Published public var backendBaseURLString: String {
        didSet {
            UserDefaults.standard.set(backendBaseURLString, forKey: "march_backend_url")
        }
    }
    @Published public var syncStatusBanner: String = "OPSEC Active: Connect via API token, import CSV/TCX/GPX/JSON, or log guided biometrics. GPS stripped on-device."
    @Published public var isSyncing: Bool = false

    private var sessionTokens: [WearableProvider: String] = [:]

    public init(backendBaseURL: URL = URL(string: "http://localhost:8787")!) {
        let saved = UserDefaults.standard.string(forKey: "march_backend_url")
            ?? UserDefaults.standard.string(forKey: "sentinel_backend_url")
        self.backendBaseURLString = (saved?.isEmpty == false ? saved! : backendBaseURL.absoluteString)
        super.init()
    }

    /// Returns the highest-priority currently connected recovery/sleep provider (WHOOP -> Oura -> Garmin -> COROS -> Apple Health -> Strava).
    public func preferredConnectedSleepProvider() -> WearableProvider? {
        let order: [WearableProvider] = [.whoop, .oura, .garmin, .coros, .appleHealth, .strava]
        for candidate in order {
            if connections.contains(where: { $0.provider == candidate && $0.isConnected }) {
                return candidate
            }
        }
        return nil
    }

    public func isProviderConnected(_ provider: WearableProvider) -> Bool {
        connections.contains(where: { $0.provider == provider && $0.isConnected })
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

    /// Fetches live telemetry from Oura v2, Strava v3, or WHOOP v1 via the MARCH Connector API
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

        // Prefer configured MARCH backend proxy (/api/v1/wearables/<slug>/live-fetch) for full OAuth2 + CORS + OPSEC filtering.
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
            let hasSleep = telemetry["sleepHours"] != nil
            let snapshot = BiometricSnapshot(
                date: Date(),
                source: provider,
                sleepSource: hasSleep ? provider : (isProviderConnected(currentSnapshot.sleepSource) ? currentSnapshot.sleepSource : provider),
                hrvMs: (telemetry["hrvMs"] as? Double) ?? currentSnapshot.hrvMs,
                restingHeartRateBpm: (telemetry["restingHeartRateBpm"] as? Double) ?? currentSnapshot.restingHeartRateBpm,
                sleepHours: (telemetry["sleepHours"] as? Double) ?? currentSnapshot.sleepHours,
                restorativeSleepPercent: (telemetry["restorativeSleepPercent"] as? Double) ?? currentSnapshot.restorativeSleepPercent,
                vo2Max: (telemetry["vo2Max"] as? Double) ?? currentSnapshot.vo2Max,
                activeCalories: (telemetry["activeCalories"] as? Double) ?? currentSnapshot.activeCalories,
                dailyStrain: (telemetry["dailyStrain"] as? Double) ?? currentSnapshot.dailyStrain
            )
            let msg = "Live \(provider.rawValue) telemetry synced via MARCH API (GPS stripped)."
            markConnected(provider, message: msg)
            return ParsedWearableImportResult(snapshot: snapshot, workouts: [], summary: msg, strippedGpsCount: 0)
        } catch {
            syncStatusBanner = "Could not reach MARCH backend (\(backendBaseURLString)). Verify server URL or use File Import / Guided Entry."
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
        let fallbackSleepSource = isProviderConnected(currentSnapshot.sleepSource) ? currentSnapshot.sleepSource : provider

        // 1. TCX / GPX XML (activity-only: preserves existing linked sleepSource)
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
                sleepSource: fallbackSleepSource,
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
                let hrv = numberValue(sanitized, keys: ["hrv", "hrvMs", "hrv_ms", "average_hrv"]) ?? currentSnapshot.hrvMs
                let rhr = numberValue(sanitized, keys: ["rhr", "restingHeartRate", "restingHeartRateBpm", "resting_hr", "lowest_heart_rate"]) ?? currentSnapshot.restingHeartRateBpm
                let parsedSleep = parseSleepHours(from: sanitized["sleepHours"] ?? sanitized["sleep_hours"] ?? sanitized["sleep"] ?? sanitized["total_sleep_duration"] ?? sanitized["asleep_duration_min"], headerHint: sanitized["total_sleep_duration"] != nil ? "sec" : sanitized["asleep_duration_min"] != nil ? "min" : "")
                let sleep = parsedSleep ?? currentSnapshot.sleepHours
                var restorative = numberValue(sanitized, keys: ["restorativeSleepPercent", "restorativePct", "rem_deep_pct"]) ?? currentSnapshot.restorativeSleepPercent
                if sanitized["restorativeSleepPercent"] == nil && sanitized["restorativePct"] == nil && sleep > 0 {
                    let deepH = parseSleepHours(from: sanitized["deep_sleep_duration"] ?? sanitized["deepSleepMinutes"], headerHint: sanitized["deep_sleep_duration"] != nil ? "sec" : "min") ?? 0
                    let remH = parseSleepHours(from: sanitized["rem_sleep_duration"] ?? sanitized["remSleepMinutes"], headerHint: sanitized["rem_sleep_duration"] != nil ? "sec" : "min") ?? 0
                    if deepH + remH > 0 {
                        restorative = min(80, max(5, ((deepH + remH) / sleep) * 100.0))
                    }
                }
                let vo2 = numberValue(sanitized, keys: ["vo2Max", "vo2_max"]) ?? currentSnapshot.vo2Max
                let active = numberValue(sanitized, keys: ["activeCalories", "activeKcal", "kcal", "calories"]) ?? currentSnapshot.activeCalories
                let strain = numberValue(sanitized, keys: ["dailyStrain", "strain"]) ?? currentSnapshot.dailyStrain

                let snap = BiometricSnapshot(
                    date: Date(),
                    source: provider,
                    sleepSource: parsedSleep != nil ? provider : fallbackSleepSource,
                    hrvMs: hrv,
                    restingHeartRateBpm: rhr,
                    sleepHours: sleep,
                    restorativeSleepPercent: restorative,
                    vo2Max: vo2,
                    activeCalories: active,
                    dailyStrain: strain
                )
                let msg = "Imported JSON from \(filename) (HRV \(Int(hrv))ms, RHR \(Int(rhr))bpm, Sleep \(String(format: "%.1f", sleep))h / \(Int(restorative))% REM+Deep). GPS fields stripped."
                markConnected(provider, message: msg)
                return ParsedWearableImportResult(snapshot: snap, workouts: [], summary: msg, strippedGpsCount: raw.count - sanitized.count)
            }
        }

        // 3. CSV (Garmin Connect / WHOOP Cycles & Sleeps / Oura / Strava)
        let lines = content.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard lines.count >= 2 else {
            syncStatusBanner = "Unable to parse \(filename). Expected CSV, JSON, TCX, or GPX export."
            return ParsedWearableImportResult(snapshot: nil, workouts: [], summary: syncStatusBanner, strippedGpsCount: 0)
        }

        let headers = lines[0].lowercased().split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\"", with: "") }
        let values = lines[1].split(separator: ",", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\"", with: "") }

        func columnIndex(_ candidates: [String], excluding: [String] = []) -> Int? {
            for candidate in candidates {
                if let idx = headers.firstIndex(where: { h in
                    h.contains(candidate) && !excluding.contains(where: { h.contains($0) })
                }), idx < values.count {
                    return idx
                }
            }
            return nil
        }

        func csvDouble(_ candidates: [String], excluding: [String] = []) -> Double? {
            guard let idx = columnIndex(candidates, excluding: excluding) else { return nil }
            let cleaned = values[idx].replacingOccurrences(of: "[^0-9.\\-]", with: "", options: .regularExpression)
            return Double(cleaned)
        }

        let hrv = csvDouble(["hrv", "heart rate variability", "rmssd"]) ?? currentSnapshot.hrvMs
        let rhr = csvDouble(["resting heart", "rhr"]) ?? currentSnapshot.restingHeartRateBpm
        let sleepExcludes = [
            "score", "performance", "efficiency", "need", "debt", "onset", "start", "end",
            "bedtime", "wake", "consistency", "deep", "rem", "light", "awake", "stage",
            "disturbance", "cycle", "quality", "nap", "deficit", "goal", "target",
            "respiratory", "spo2", "temp", "hrv", "heart", "date", "zone", "in bed"
        ]
        let isSleepFile = lower.contains("sleep")
            || headers.contains(where: { $0.contains("bedtime") || $0.contains("sleep score") || $0.contains("asleep duration") })
        var sleepIdx = columnIndex(
            ["asleep duration", "total sleep", "sleep duration", "sleep hours", "time asleep", "duration asleep", "sleep time", "sleep"],
            excluding: sleepExcludes
        )
        if sleepIdx == nil && isSleepFile {
            sleepIdx = columnIndex(["duration"], excluding: sleepExcludes)
        }
        let parsedSleep = sleepIdx.flatMap { parseSleepHours(from: values[$0], headerHint: headers[$0]) }
        let sleep = parsedSleep ?? currentSnapshot.sleepHours

        var restorative = csvDouble(["restorative", "rem+deep", "rem + deep"]) ?? currentSnapshot.restorativeSleepPercent
        if columnIndex(["restorative", "rem+deep", "rem + deep"]) == nil && sleep > 0 {
            let deepIdx = columnIndex(["deep (sws)", "deep sleep", "deep duration", "sws", "deep"])
            let remIdx = columnIndex(["rem duration", "rem sleep", "rem"])
            let deepH = deepIdx.flatMap { parseSleepHours(from: values[$0], headerHint: headers[$0]) } ?? 0
            let remH = remIdx.flatMap { parseSleepHours(from: values[$0], headerHint: headers[$0]) } ?? 0
            if deepH + remH > 0 {
                restorative = min(80, max(5, ((deepH + remH) / sleep) * 100.0))
            }
        }

        let strain = csvDouble(["day strain", "strain", "training load"]) ?? currentSnapshot.dailyStrain
        let kcal = csvDouble(["active calories", "calories", "energy burned"]) ?? currentSnapshot.activeCalories
        let vo2 = csvDouble(["vo2"]) ?? currentSnapshot.vo2Max

        var importedWorkouts: [WorkoutLogEntry] = []
        if !isSleepFile,
           let mins = csvDouble(["moving time", "elapsed time", "duration", "time"], excluding: ["sleep", "asleep", "deep", "rem", "light", "awake", "start", "end", "bedtime", "wake", "onset"]) {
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
            sleepSource: parsedSleep != nil ? provider : fallbackSleepSource,
            hrvMs: hrv,
            restingHeartRateBpm: rhr,
            sleepHours: sleep,
            restorativeSleepPercent: restorative,
            vo2Max: vo2,
            activeCalories: kcal,
            dailyStrain: min(21.0, strain)
        )
        let msg = "Imported \(filename) (\(provider.rawValue)) — HRV \(Int(hrv))ms, RHR \(Int(rhr))bpm, Sleep \(String(format: "%.1f", sleep))h (\(Int(restorative))% REM+Deep). GPS discarded."
        markConnected(provider, message: msg)
        return ParsedWearableImportResult(snapshot: snap, workouts: importedWorkouts, summary: msg, strippedGpsCount: 0)
    }

    private func parseSleepHours(from raw: Any?, headerHint: String) -> Double? {
        guard let raw else { return nil }
        let str = "\(raw)".trimmingCharacters(in: .whitespacesAndNewlines)
        guard !str.isEmpty else { return nil }
        let lowerStr = str.lowercased()
        let hLower = headerHint.lowercased()

        // Reject dates, timestamps, AM/PM clock strings, and percentage values
        if str.contains("%") || lowerStr.contains(" am") || lowerStr.contains(" pm") || str.range(of: #"\d{4}[-/]\d{1,2}[-/]\d{1,2}"#, options: .regularExpression) != nil || str.range(of: #"\d{1,2}/\d{1,2}/\d{2,4}"#, options: .regularExpression) != nil {
            return nil
        }

        // HH:MM or HH:MM:SS
        let colonParts = str.split(separator: ":").compactMap { Double($0) }
        if str.contains(":") && colonParts.count >= 2 && str.range(of: #"^\d{1,2}:\d{2}(?::\d{2})?$"#, options: .regularExpression) != nil {
            let total = colonParts[0] + colonParts[1] / 60.0 + (colonParts.count > 2 ? colonParts[2] / 3600.0 : 0)
            return (total >= 0.5 && total <= 16) ? total : nil
        }

        // "7h 45m" format
        if let rx = try? NSRegularExpression(pattern: #"^(\d+(?:\.\d+)?)\s*h(?:r|rs|our|ours)?(?:\s*(\d+(?:\.\d+)?)\s*m(?:in|ins)?)?$"#, options: .caseInsensitive),
           let m = rx.firstMatch(in: str, range: NSRange(str.startIndex..., in: str)),
           let r1 = Range(m.range(at: 1), in: str),
           let h = Double(str[r1]) {
            let mins: Double
            if let r2 = Range(m.range(at: 2), in: str), let parsedM = Double(str[r2]) {
                mins = parsedM
            } else {
                mins = 0
            }
            let total = h + mins / 60.0
            return (total >= 0.5 && total <= 16) ? total : nil
        }

        let cleaned = str.replacingOccurrences(of: "[^0-9.\\-]", with: "", options: .regularExpression)
        guard let num = Double(cleaned), num > 0 else { return nil }
        let hours: Double
        if hLower.contains("milli") || hLower.contains("(ms)") || num >= 600000 { hours = num / 3600000.0 }
        else if hLower.contains("sec") || hLower.contains("(s)") || num >= 1800 { hours = num / 3600.0 }
        else if hLower.contains("min") || num > 18 { hours = num / 60.0 }
        else { hours = num }
        return (hours >= 0.5 && hours <= 16) ? hours : nil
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
