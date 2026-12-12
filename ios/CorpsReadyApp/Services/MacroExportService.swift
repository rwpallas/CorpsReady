import Foundation

public enum MacroExportFrequency: String, Codable, CaseIterable, Identifiable {
    case manual = "manual"
    case onMeal = "onMeal"
    case daily = "daily"
    case weekly = "weekly"
    case rolling7d = "rolling7d"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .manual: return "Manual Only"
        case .onMeal: return "After Every Meal"
        case .daily: return "Daily Scheduled"
        case .weekly: return "Weekly Scheduled"
        case .rolling7d: return "Rolling 7-Day Rollup"
        }
    }
}

public enum MacroExportFormat: String, Codable, CaseIterable, Identifiable {
    case csv = "csv"
    case json = "json"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .csv: return "CSV Spreadsheet"
        case .json: return "JSON Payload"
        }
    }
}

public struct MacroExportSchedule: Codable {
    public var enabled: Bool
    public var frequency: MacroExportFrequency
    public var scheduledHourLocal: Int
    public var format: MacroExportFormat
    public var webhookURL: String
    public var lastExportedAt: Date?

    public init(
        enabled: Bool = false,
        frequency: MacroExportFrequency = .daily,
        scheduledHourLocal: Int = 21,
        format: MacroExportFormat = .csv,
        webhookURL: String = "",
        lastExportedAt: Date? = nil
    ) {
        self.enabled = enabled
        self.frequency = frequency
        self.scheduledHourLocal = scheduledHourLocal
        self.format = format
        self.webhookURL = webhookURL
        self.lastExportedAt = lastExportedAt
    }
}

/// Generates OPSEC-sanitized CSV/JSON macronutrient exports and dispatches scheduled
/// automated exports to user-configured HTTPS webhooks (Zapier, Make, n8n, Google Sheets).
@MainActor
public final class MacroExportService: ObservableObject {
    @Published public var schedule: MacroExportSchedule {
        didSet { persist() }
    }
    @Published public var statusMessage: String = "Configure an automated schedule or export macros anytime."
    @Published public var isDispatching: Bool = false

    private let storageKey = "march_macro_export_schedule_v1"

    public init() {
        let data = UserDefaults.standard.data(forKey: "march_macro_export_schedule_v1")
            ?? UserDefaults.standard.data(forKey: "sentinel_macro_export_schedule_v1")
        if let data,
           let decoded = try? JSONDecoder().decode(MacroExportSchedule.self, from: data) {
            self.schedule = decoded
        } else {
            self.schedule = MacroExportSchedule()
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(schedule) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    public func isExportDue(now: Date = Date()) -> Bool {
        guard schedule.enabled, schedule.frequency != .manual, schedule.frequency != .onMeal else {
            return false
        }
        guard let last = schedule.lastExportedAt else {
            return true
        }
        let elapsed = now.timeIntervalSince(last)
        switch schedule.frequency {
        case .daily:
            return elapsed >= 23.5 * 3600
        case .weekly, .rolling7d:
            return elapsed >= 6.9 * 86400
        case .manual, .onMeal:
            return false
        }
    }

    public func nextExportDescription(from now: Date = Date()) -> String {
        guard schedule.enabled else { return "Automation Paused" }
        switch schedule.frequency {
        case .manual:
            return "On Demand Only"
        case .onMeal:
            return "Triggers automatically on each logged meal"
        case .daily:
            return String(format: "Daily at %02d:00 LCL", max(0, min(23, schedule.scheduledHourLocal)))
        case .weekly:
            return String(format: "Every 7 days at %02d:00 LCL", max(0, min(23, schedule.scheduledHourLocal)))
        case .rolling7d:
            return String(format: "Rolling 7-Day window at %02d:00 LCL", max(0, min(23, schedule.scheduledHourLocal)))
        }
    }

    private func escapeCSV(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }

    /// Generates an RFC-4180 CSV spreadsheet of daily meals, totals, targets, hydration, and readiness.
    public func generateCSV(
        profile: MarineProfile,
        meals: [MealEntry],
        targets: MacroTargets,
        hydrationOunces: Int,
        readiness: ReadinessAssessment
    ) -> String {
        let iso = ISO8601DateFormatter().string(from: Date())
        let header = [
            "date_iso", "service_branch", "meal_name", "category",
            "calories_kcal", "protein_g", "carbs_g", "fat_g",
            "target_kcal", "target_protein_g", "target_carbs_g", "target_fat_g",
            "hydration_oz", "hydration_target_oz", "readiness_score", "readiness_band", "advisory_notice"
        ].joined(separator: ",")

        let notice = "Advisory only - not medical advice - OPSEC GPS stripped"
        var rows: [String] = [header]

        for meal in meals {
            let fields = [
                iso,
                profile.serviceBranch.shortName,
                meal.name,
                meal.category.rawValue,
                "\(meal.calories)",
                "\(meal.proteinGrams)",
                "\(meal.carbsGrams)",
                "\(meal.fatGrams)",
                "\(targets.calories)",
                "\(targets.proteinGrams)",
                "\(targets.carbsGrams)",
                "\(targets.fatGrams)",
                "\(hydrationOunces)",
                "\(targets.hydrationOunces)",
                "\(readiness.score)",
                readiness.band.rawValue,
                notice
            ].map(escapeCSV)
            rows.append(fields.joined(separator: ","))
        }

        let totalKcal = meals.reduce(0) { $0 + $1.calories }
        let totalP = meals.reduce(0) { $0 + $1.proteinGrams }
        let totalC = meals.reduce(0) { $0 + $1.carbsGrams }
        let totalF = meals.reduce(0) { $0 + $1.fatGrams }

        let summaryRow = [
            iso,
            profile.serviceBranch.shortName,
            "DAILY TOTAL",
            "Summary",
            "\(totalKcal)",
            "\(totalP)",
            "\(totalC)",
            "\(totalF)",
            "\(targets.calories)",
            "\(targets.proteinGrams)",
            "\(targets.carbsGrams)",
            "\(targets.fatGrams)",
            "\(hydrationOunces)",
            "\(targets.hydrationOunces)",
            "\(readiness.score)",
            readiness.band.rawValue,
            notice
        ].map(escapeCSV)
        rows.append(summaryRow.joined(separator: ","))

        return rows.joined(separator: "\n")
    }

    /// Generates an OPSEC-sanitized JSON string for webhooks, Shortcuts, or local archival.
    public func generateJSON(
        profile: MarineProfile,
        meals: [MealEntry],
        targets: MacroTargets,
        hydrationOunces: Int,
        readiness: ReadinessAssessment
    ) -> String {
        let totalKcal = meals.reduce(0) { $0 + $1.calories }
        let totalP = meals.reduce(0) { $0 + $1.proteinGrams }
        let totalC = meals.reduce(0) { $0 + $1.carbsGrams }
        let totalF = meals.reduce(0) { $0 + $1.fatGrams }

        let rawPayload: [String: Any] = [
            "app": "MARCH",
            "generatedAt": ISO8601DateFormatter().string(from: Date()),
            "advisoryOnly": true,
            "notMedicalAdvice": true,
            "opsec": [
                "gpsStripped": true,
                "containsLocationData": false
            ],
            "serviceBranch": profile.serviceBranch.shortName,
            "frequency": schedule.frequency.rawValue,
            "totals": [
                "calories": totalKcal,
                "proteinGrams": totalP,
                "carbsGrams": totalC,
                "fatGrams": totalF
            ],
            "targets": [
                "calories": targets.calories,
                "proteinGrams": targets.proteinGrams,
                "carbsGrams": targets.carbsGrams,
                "fatGrams": targets.fatGrams,
                "hydrationOunces": targets.hydrationOunces,
                "sodiumMg": targets.sodiumMg
            ],
            "hydrationOunces": hydrationOunces,
            "readiness": [
                "score": readiness.score,
                "band": readiness.band.rawValue,
                "acwr": readiness.acwr
            ],
            "meals": meals.map { meal in
                [
                    "name": meal.name,
                    "category": meal.category.rawValue,
                    "calories": meal.calories,
                    "proteinGrams": meal.proteinGrams,
                    "carbsGrams": meal.carbsGrams,
                    "fatGrams": meal.fatGrams
                ]
            }
        ]

        let sanitized = OPSECSanitizer.stripSensitiveFields(from: rawPayload)
        if let data = try? JSONSerialization.data(withJSONObject: sanitized, options: [.prettyPrinted, .sortedKeys]),
           let json = String(data: data, encoding: .utf8) {
            return json
        }
        return "{}"
    }

    /// Writes a temporary `.csv` or `.json` file for SwiftUI `ShareLink` export to Files, Mail, AirDrop, or Sheets.
    public func writeTemporaryExportFile(
        profile: MarineProfile,
        meals: [MealEntry],
        targets: MacroTargets,
        hydrationOunces: Int,
        readiness: ReadinessAssessment
    ) -> URL? {
        let content = schedule.format == .csv
            ? generateCSV(profile: profile, meals: meals, targets: targets, hydrationOunces: hydrationOunces, readiness: readiness)
            : generateJSON(profile: profile, meals: meals, targets: targets, hydrationOunces: hydrationOunces, readiness: readiness)
        let ext = schedule.format == .csv ? "csv" : "json"
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let filename = "MARCH-macros-\(formatter.string(from: Date())).\(ext)"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    /// Sends the OPSEC-sanitized export payload to the user's configured HTTPS webhook URL.
    public func dispatchWebhook(
        profile: MarineProfile,
        meals: [MealEntry],
        targets: MacroTargets,
        hydrationOunces: Int,
        readiness: ReadinessAssessment,
        offlineOnly: Bool
    ) async {
        let trimmedURL = schedule.webhookURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty else {
            schedule.lastExportedAt = Date()
            statusMessage = "Local \(schedule.format.rawValue.uppercased()) snapshot prepared. Add an HTTPS webhook URL for automated cloud delivery."
            return
        }

        if offlineOnly {
            statusMessage = "Offline-Only Field Mode active — webhook paused. Use Share / Export File locally."
            return
        }

        guard trimmedURL.lowercased().hasPrefix("https://"), let url = URL(string: trimmedURL) else {
            statusMessage = "OPSEC Blocked: Automated webhook URL must use HTTPS."
            return
        }

        isDispatching = true
        defer { isDispatching = false }

        let bodyString = schedule.format == .csv
            ? generateCSV(profile: profile, meals: meals, targets: targets, hydrationOunces: hydrationOunces, readiness: readiness)
            : generateJSON(profile: profile, meals: meals, targets: targets, hydrationOunces: hydrationOunces, readiness: readiness)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(schedule.format == .csv ? "text/csv; charset=utf-8" : "application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("MARCH-iOS-AutoExport", forHTTPHeaderField: "X-MARCH-Source")
        request.setValue("true", forHTTPHeaderField: "X-OPSEC-GPS-Stripped")
        request.timeoutInterval = 8.0
        request.httpBody = bodyString.data(using: .utf8)

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 200
            if (200...299).contains(code) {
                schedule.lastExportedAt = Date()
                statusMessage = "Automated \(schedule.format.rawValue.uppercased()) export delivered (HTTP \(code)). GPS stripped."
            } else {
                statusMessage = "Webhook responded HTTP \(code). Verify endpoint accepts \(schedule.format.rawValue.uppercased())."
            }
        } catch {
            statusMessage = "Webhook unreachable (\(error.localizedDescription)). Export saved locally via Share."
        }
    }
}
