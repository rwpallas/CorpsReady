import Foundation

// MARK: - Option 1: Voice & Text Quick Check-In (100% On-Device / OPSEC-Safe)

public struct QuickCheckInResult: Codable {
    public let sanitizedText: String
    public let opsecRedactedCount: Int
    public let detectedWorkout: WorkoutLogEntry?
    public let detectedMeal: MealEntry?
    public let hydrationOz: Int?
    public let sleepHours: Double?
    public let rpe: Int?
    public let sorenessRegions: [String]
    public let recommendedGuardrail: JointGuardrail
    public let tags: [String]
    public let coachReply: String
}

public enum QuickCheckInService {
    public static func sanitize(_ rawText: String) -> (text: String, redacted: Int) {
        var text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        var count = 0
        let patterns: [(String, String)] = [
            (#"\b-?\d{1,2}\.\d{3,8}\s*,\s*-?\d{1,3}\.\d{3,8}\b"#, "[GPS_REDACTED]"),
            (#"\b\d{1,2}[C-HJ-NP-X]\s*[A-HJ-NP-Z]{2}\s*\d{4,10}(?:\s*\d{2,5})?\b"#, "[GRID_REDACTED]"),
            (#"\b(?:uic|dodid)\s*[:#-]?\s*[a-z0-9]{5,10}\b"#, "[UNIT_ID_REDACTED]")
        ]
        for (pattern, replacement) in patterns {
            if let rx = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(text.startIndex..., in: text)
                let matches = rx.numberOfMatches(in: text, options: [], range: range)
                if matches > 0 {
                    count += matches
                    text = rx.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: replacement)
                }
            }
        }
        return (text, count)
    }

    public static func parse(
        rawText: String,
        readinessScore: Int,
        recentSorenessRegions: [String]
    ) -> QuickCheckInResult {
        let (sanitized, redacted) = sanitize(rawText)
        let lower = sanitized.lowercased()
        var tags = Set<String>()

        // RPE extraction
        var rpe: Int? = nil
        if let m = firstCapture(#"\brpe\s*[:=]?\s*(\d{1,2})\b"#, in: lower), let v = Int(m), (1...10).contains(v) {
            rpe = v
        } else if lower.contains("hard") || lower.contains("heavy") || lower.contains("threshold") {
            rpe = 8
        } else if lower.contains("easy") || lower.contains("recovery") || lower.contains("zone 2") {
            rpe = 4
        }

        // Soreness regions
        var soreness: [String] = []
        if lower.contains("shin") { soreness.append("shins") }
        if lower.contains("knee") { soreness.append("knees") }
        if lower.contains("calf") || lower.contains("achilles") || lower.contains("ankle") { soreness.append("achilles/calves") }
        if lower.contains("shoulder") { soreness.append("shoulders") }
        if lower.contains("heavy legs") || lower.contains("sore legs") { soreness.append("legs (general)") }
        if !soreness.isEmpty { tags.insert("soreness") }

        // Modality detection
        let modality: ActivityModality?
        if lower.contains("ruck") || lower.contains("pack hike") { modality = .rucking }
        else if lower.contains("run") || lower.contains("tempo") || lower.contains("intervals") { modality = .running }
        else if lower.contains("lift") || lower.contains("deadlift") || lower.contains("squat") || lower.contains("pull-up") { modality = .weightlifting }
        else if lower.contains("swim") { modality = .swimming }
        else if lower.contains("row") || lower.contains("erg") { modality = .rowing }
        else if lower.contains("bike") || lower.contains("zwift") || lower.contains("cycle") { modality = .cycling }
        else if lower.contains("yoga") || lower.contains("mobility") { modality = .yoga }
        else if lower.contains("hiit") || lower.contains("cft") { modality = .hiit }
        else { modality = nil }

        var workout: WorkoutLogEntry? = nil
        if let mod = modality {
            let mins = Int(firstCapture(#"\b(\d{1,3})\s*(?:min|mins|minutes|m)\b"#, in: lower) ?? "") ?? (mod == .rucking ? 60 : 45)
            let dist = Double(firstCapture(#"\b(\d+(?:\.\d+)?)\s*(?:mi|mile|miles)\b"#, in: lower) ?? "") ?? 0
            let kcal = Double(mins) * (mod == .running ? 12.0 : mod == .rucking ? 11.0 : 8.5)
            workout = WorkoutLogEntry(
                date: Date(),
                modality: mod,
                title: "Quick-Logged \(mod.rawValue)",
                durationMinutes: max(10, mins),
                activeCalories: kcal,
                distanceMiles: dist > 0 ? dist : nil,
                source: .appleHealth
            )
            tags.insert(mod.rawValue.lowercased())
        }

        // Hydration & Meal
        let hydrationOz: Int? = (lower.contains("water") || lower.contains("drank") || lower.contains("hydrat"))
            ? Int(firstCapture(#"\b(\d{1,3})\s*(?:oz|ounces?)\b"#, in: lower) ?? "")
            : nil
        if hydrationOz != nil { tags.insert("hydration") }

        var meal: MealEntry? = nil
        if lower.contains("ate") || lower.contains("chicken") || lower.contains("mre") || lower.contains("cal") || lower.contains("protein") {
            let kcal = Int(firstCapture(#"\b(\d{2,4})\s*(?:cal|kcal)\b"#, in: lower) ?? "") ?? 620
            let prot = Int(firstCapture(#"\b(\d{1,3})\s*g?\s*protein\b"#, in: lower) ?? "") ?? 46
            meal = MealEntry(
                name: lower.contains("mre") ? "Field MRE Ration" : "Voice-Logged Chow Meal",
                category: .lunch,
                calories: kcal,
                proteinGrams: prot,
                carbsGrams: max(20, (kcal - prot * 4) / 6),
                fatGrams: 16
            )
            tags.insert("nutrition")
        }

        let currentLower = soreness.contains { ["shins", "knees", "achilles/calves"].contains($0) }
        let priorLower = recentSorenessRegions.contains { ["shins", "knees", "achilles/calves"].contains($0) }
        let guardrail: JointGuardrail = currentLower ? .lowerLimbProtect : (soreness.contains("shoulders") ? .shoulderFriendly : .none)

        var replyParts: [String] = []
        if let w = workout { replyParts.append("Logged \(w.title) (\(w.durationMinutes)m).") }
        if let m = meal { replyParts.append("Logged \(m.name) (\(m.calories) kcal, \(m.proteinGrams)g P).") }
        if let h = hydrationOz { replyParts.append("Added +\(h) oz hydration.") }
        if currentLower && priorLower {
            replyParts.append("Brain Pattern Alert: recurring lower-limb soreness detected. Recommend Lower-Limb Guardrail.")
        } else if readinessScore < 55 {
            replyParts.append("Readiness \(readinessScore): auto-deload scaling recommended.")
        } else {
            replyParts.append("Trailing load on track — tomorrow stays as planned.")
        }
        if redacted > 0 { replyParts.append("OPSEC: redacted \(redacted) GPS/grid token(s).") }

        return QuickCheckInResult(
            sanitizedText: sanitized,
            opsecRedactedCount: redacted,
            detectedWorkout: workout,
            detectedMeal: meal,
            hydrationOz: hydrationOz,
            sleepHours: nil,
            rpe: rpe,
            sorenessRegions: soreness,
            recommendedGuardrail: guardrail,
            tags: Array(tags),
            coachReply: replyParts.joined(separator: " ")
        )
    }

    private static func firstCapture(_ pattern: String, in text: String) -> String? {
        guard let rx = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = rx.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }
}

// MARK: - Option 2: Longitudinal Brain Memory Engine

public enum MemoryEntryType: String, Codable {
    case checkin, workout, injury, milestone, weighin, strength, deload
}

public struct BrainMemoryEntry: Identifiable, Codable {
    public let id: UUID
    public let date: Date
    public let type: MemoryEntryType
    public let summary: String
    public let tags: [String]
    public let rpe: Int?
    public let readinessScore: Int?
    public let sleepHours: Double?
    public let bodyRegion: String?

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        type: MemoryEntryType,
        summary: String,
        tags: [String],
        rpe: Int? = nil,
        readinessScore: Int? = nil,
        sleepHours: Double? = nil,
        bodyRegion: String? = nil
    ) {
        self.id = id
        self.date = date
        self.type = type
        self.summary = summary
        self.tags = tags
        self.rpe = rpe
        self.readinessScore = readinessScore
        self.sleepHours = sleepHours
        self.bodyRegion = bodyRegion
    }
}

public struct LongitudinalMemorySynthesis: Codable {
    public let totalMemories: Int
    public let totalConnections: Int
    public let avgReadiness30d: Double?
    public let recurringSorenessRegions: [String]
    public let coachBrief: String
}

public enum LongitudinalMemoryEngine {
    public static func synthesize(entries: [BrainMemoryEntry], referenceDate: Date = Date()) -> LongitudinalMemorySynthesis {
        let daySec: TimeInterval = 86400
        let last21 = entries.filter { referenceDate.timeIntervalSince($0.date) <= 21 * daySec }
        let last30 = entries.filter { referenceDate.timeIntervalSince($0.date) <= 30 * daySec }

        var connections = 0
        for e in entries {
            let n = Set(e.tags).count
            connections += n + (n >= 2 ? (n * (n - 1)) / 2 : 0)
        }

        let r30 = last30.compactMap { $0.readinessScore }.map(Double.init)
        let avgR = r30.isEmpty ? nil : (r30.reduce(0, +) / Double(r30.count))

        var regionCounts: [String: Int] = [:]
        for e in last21 {
            if let reg = e.bodyRegion?.lowercased(), !reg.isEmpty {
                regionCounts[reg, default: 0] += 1
            }
        }
        let recurring = regionCounts.filter { $0.value >= 2 }.map { $0.key }
        let brief = recurring.isEmpty
            ? "30-day Brain readout: \(last30.count) local memories; adaptation pattern nominal."
            : "Recurring soreness flagged (\(recurring.joined(separator: ", "))) — consider enabling joint guardrails."

        return LongitudinalMemorySynthesis(
            totalMemories: entries.count,
            totalConnections: connections,
            avgReadiness30d: avgR,
            recurringSorenessRegions: recurring,
            coachBrief: brief
        )
    }
}

// MARK: - Option 3: Multi-Week Periodized Block Builder

public enum PeriodizedBlockGenerator {
    public static func build(
        goal: MissionGoal,
        targetDate: Date? = nil,
        activeWeek: Int = 1,
        referenceDate: Date = Date()
    ) -> PeriodizedTrainingBlock {
        let cal = Calendar.current
        let resolvedTarget = targetDate ?? cal.date(byAdding: .weekOfYear, value: goal.durationWeeks, to: referenceDate) ?? referenceDate
        let days = max(0, cal.dateComponents([.day], from: referenceDate, to: resolvedTarget).day ?? (goal.durationWeeks * 7))
        let totalWeeks = min(28, max(4, Int(ceil(Double(max(7, days)) / 7.0))))

        let taperWeeks = totalWeeks >= 12 ? 2 : 1
        let peakWeeks = totalWeeks >= 10 ? max(2, Int((Double(totalWeeks) * 0.18).rounded())) : 1
        let remaining = max(2, totalWeeks - taperWeeks - peakWeeks)
        let baseWeeks = max(1, Int((Double(remaining) * 0.48).rounded()))
        let buildWeeks = max(1, remaining - baseWeeks)

        var weeks: [PeriodizedWeekSummary] = []
        for w in 1...totalWeeks {
            let phase: TrainingPhase
            if w > baseWeeks + buildWeeks + peakWeeks { phase = .taper }
            else if w > baseWeeks + buildWeeks { phase = .peak }
            else if w > baseWeeks { phase = .build }
            else { phase = .base }

            let isDeload = (phase == .base || phase == .build) && (w % 4 == 0) && (w < totalWeeks - taperWeeks)
            let mult: Double
            switch phase {
            case .base: mult = isDeload ? 0.72 : 0.85
            case .build: mult = isDeload ? 0.75 : 0.98
            case .peak: mult = 1.05
            case .taper: mult = w == totalWeeks ? 0.58 : 0.72
            }

            let wkStart = cal.date(byAdding: .day, value: (w - 1) * 7, to: referenceDate) ?? referenceDate
            weeks.append(
                PeriodizedWeekSummary(
                    weekNumber: w,
                    phase: phase,
                    isDeloadWeek: isDeload,
                    volumeMultiplier: mult,
                    focusTitle: isDeload ? "\(phase.rawValue) Deload Microcycle" : "\(phase.rawValue) Progression Block",
                    keyWorkout: phase == .taper ? "Short Strides, Mobility & Target Event Execution" : "Event-Specific Key Session",
                    startDate: wkStart
                )
            )
        }

        return PeriodizedTrainingBlock(
            goal: goal,
            targetDate: resolvedTarget,
            daysUntilEvent: days,
            totalWeeks: totalWeeks,
            activeWeek: min(totalWeeks, max(1, activeWeek)),
            weeks: weeks
        )
    }
}
