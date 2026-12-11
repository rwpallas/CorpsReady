import Foundation

/// Real-time physiological readiness engine combining multi-wearable HRV, Resting HR,
/// sleep quality, and Acute:Chronic Workload Ratio (ACWR) to prevent non-battle musculoskeletal injury.
public enum ReadinessAnalyticsEngine {
    /// Evaluates real-time combat & athletic readiness (0–100) against a 14-day rolling baseline.
    public static func evaluate(
        today: BiometricSnapshot,
        history14Day: [BiometricSnapshot]
    ) -> ReadinessAssessment {
        let baselineHRV = history14Day.isEmpty
            ? 68.0
            : history14Day.map(\.hrvMs).reduce(0, +) / Double(history14Day.count)

        let baselineRHR = history14Day.isEmpty
            ? 52.0
            : history14Day.map(\.restingHeartRateBpm).reduce(0, +) / Double(history14Day.count)

        let hrvDeltaPct = baselineHRV > 0 ? ((today.hrvMs - baselineHRV) / baselineHRV) * 100.0 : 0.0
        let rhrDeltaBpm = today.restingHeartRateBpm - baselineRHR

        // Sub-scores (0...100)
        // 1. HRV score (35% weight): +10% above baseline = 100, -25% below = 25
        let hrvScore = clamp(75.0 + (hrvDeltaPct * 2.2), min: 15.0, max: 100.0)

        // 2. RHR score (20% weight): lower RHR than baseline = better parasympathetic recovery
        let rhrScore = clamp(82.0 - (rhrDeltaBpm * 5.0), min: 20.0, max: 100.0)

        // 3. Sleep score (25% weight): 7.5–8.5h + 35%+ restorative sleep
        let durationRatio = clamp(today.sleepHours / 8.0, min: 0.35, max: 1.05)
        let restorativeBonus = clamp((today.restorativeSleepPercent - 30.0) * 0.8, min: -12.0, max: 15.0)
        let sleepScore = clamp((durationRatio * 88.0) + restorativeBonus, min: 15.0, max: 100.0)

        // 4. Acute:Chronic Workload Ratio (20% weight)
        let acuteSlice = Array(history14Day.suffix(3)) + [today]
        let acuteLoad = acuteSlice.map(\.dailyStrain).reduce(0, +) / Double(max(1, acuteSlice.count))
        let chronicLoad = history14Day.isEmpty
            ? 12.0
            : max(6.0, history14Day.map(\.dailyStrain).reduce(0, +) / Double(history14Day.count))
        let acwr = acuteLoad / chronicLoad

        let acwrScore: Double
        let acwrStatus: String
        if acwr >= 0.8 && acwr <= 1.3 {
            acwrScore = 92.0
            acwrStatus = "Optimal Conditioning Zone (0.8–1.3)"
        } else if acwr > 1.3 && acwr <= 1.5 {
            acwrScore = 65.0
            acwrStatus = "Elevated Load — Monitor Joints & Fueling"
        } else if acwr > 1.5 {
            acwrScore = 35.0
            acwrStatus = "Overreaching Alert — High Stress-Fracture Risk"
        } else {
            acwrScore = 78.0
            acwrStatus = "Detraining / Taper Zone (<0.8)"
        }

        let weighted = (hrvScore * 0.35) + (rhrScore * 0.20) + (sleepScore * 0.25) + (acwrScore * 0.20)
        let finalScore = Int(clamp(weighted, min: 10.0, max: 99.0).rounded())

        let band: ReadinessBand
        let directive: String
        let intensityAdj: Double

        switch finalScore {
        case 80...100:
            band = .peak
            directive = "Green Light: Nervous system recovered. Cleared for PFT/CFT benchmarks, threshold intervals, or heavy load carriage."
            intensityAdj = 1.0
        case 55...79:
            band = .operational
            directive = "Operational: Execute planned session with disciplined pacing. Prioritize +30g post-PT carbs and 8h sleep tonight."
            intensityAdj = 0.9
        default:
            band = .recovery
            directive = "Auto-Deload Triggered: Elevated fatigue or sleep debt detected. Swap high-impact intervals for Zone 2 mobility, hydration, and box breathing."
            intensityAdj = 0.7
        }

        return ReadinessAssessment(
            score: finalScore,
            band: band,
            hrvDeltaPercent: hrvDeltaPct,
            rhrDeltaBpm: rhrDeltaBpm,
            acwr: acwr,
            acwrStatus: acwrStatus,
            coachingDirective: directive,
            recommendedIntensityAdjustment: intensityAdj
        )
    }

    /// Aggregates all workouts strictly within the trailing 7-day rolling window ([now - 7d, now]),
    /// broken down by modality (running, rucking, swimming, rowing, weightlifting, cycling, yoga, HIIT).
    public static func summarizeRolling7DayActivity(
        workouts: [WorkoutLogEntry],
        referenceDate: Date = Date()
    ) -> Rolling7DayActivitySummary {
        let calendar = Calendar.current
        let windowStart = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: referenceDate)) ?? referenceDate.addingTimeInterval(-7 * 86_400)
        let inWindow = workouts.filter { $0.date >= windowStart && $0.date <= referenceDate }

        let totalMinutes = inWindow.reduce(0) { $0 + $1.durationMinutes }
        let totalCalories = inWindow.reduce(0) { $0 + $1.activeCalories }
        let distinctDays = Set(inWindow.map { calendar.startOfDay(for: $0.date) }).count

        let grouped = Dictionary(grouping: inWindow, by: \.modality)
        let breakdowns: [ModalityWeeklyBreakdown] = grouped.map { modality, entries in
            let mins = entries.reduce(0) { $0 + $1.durationMinutes }
            let cals = entries.reduce(0) { $0 + $1.activeCalories }
            let dist = entries.compactMap(\.distanceMiles).reduce(0, +)
            let share = totalMinutes > 0 ? (Double(mins) / Double(totalMinutes)) * 100.0 : 0.0
            return ModalityWeeklyBreakdown(
                modality: modality,
                totalMinutes: mins,
                sessionCount: entries.count,
                activeCalories: cals,
                totalDistanceMiles: dist,
                sharePercent: share
            )
        }
        .sorted { $0.totalMinutes > $1.totalMinutes }

        return Rolling7DayActivitySummary(
            windowStart: windowStart,
            windowEnd: referenceDate,
            totalMinutes: totalMinutes,
            totalSessions: inWindow.count,
            totalActiveCalories: totalCalories,
            activeDaysCount: distinctDays,
            modalityBreakdowns: breakdowns
        )
    }

    private static func clamp(_ value: Double, min lo: Double, max hi: Double) -> Double {
        Swift.min(hi, Swift.max(lo, value))
    }
}
